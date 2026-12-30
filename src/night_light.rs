//! Ночной свет один на весь сеанс. Расписание считается по местному времени,
//! в том числе после сна. Промежуточные температуры не пишутся в настройки.
mod biri;
mod gamma;
mod umbriel;

use crate::{compositor, config::Result, preferences::Preferences};
use serde::{Deserialize, Serialize};
use std::{
    ffi::{c_char, c_int, c_long},
    time::{Duration, SystemTime, UNIX_EPOCH},
};

#[derive(Clone, Copy, Debug, Default, Serialize, Deserialize, PartialEq)]
#[serde(rename_all = "lowercase")]
pub enum Mode {
    #[default]
    Off,
    On,
    Schedule,
}

#[derive(Clone, Copy, Debug, Default, Serialize, Deserialize, PartialEq)]
#[serde(rename_all = "lowercase")]
pub enum Filter {
    #[default]
    Warm,
    Mono,
}

#[derive(Clone, Copy, Deserialize, PartialEq)]
#[serde(rename_all = "lowercase")]
pub enum Action {
    Toggle,
    Resume,
}

#[derive(Clone, Copy, Debug, Default, PartialEq)]
pub enum Target {
    #[default]
    Native,
    Warm(u16),
    Mono,
}

#[derive(Clone, Debug, Default, Serialize, PartialEq)]
pub struct Status {
    active: bool,
    applied: bool,
    backend: &'static str,
    #[serde(rename = "override")]
    temporary: bool,
    kelvin: u16,
    error: String,
}

#[derive(Default)]
pub struct Session {
    // Начало текущего интервала (день или ночь) вместе с датой.
    override_slot: Option<i64>,
    pub target: Target,
    pub status: Status,
}

const DAY: i64 = 86400;
const WHITE: u16 = 6500;

fn local_seconds() -> i64 {
    // Linux struct tm. Нужен только сдвиг для текущей даты, с учётом летнего времени.
    #[repr(C)]
    struct LocalTime {
        fields: [c_int; 9],
        offset: c_long,
        zone: *const c_char,
    }
    unsafe extern "C" {
        fn localtime_r(time: *const c_long, result: *mut LocalTime) -> *mut LocalTime;
    }
    let now = SystemTime::now()
        .duration_since(UNIX_EPOCH)
        .unwrap_or_default()
        .as_secs() as c_long;
    let mut local = LocalTime {
        fields: [0; 9],
        offset: 0,
        zone: std::ptr::null(),
    };
    // SAFETY: time_t и struct tm соответствуют Linux ABI, указатели живут до возврата.
    if unsafe { localtime_r(&now, &mut local) }.is_null() {
        return now as i64;
    }
    (now + local.offset) as i64
}

impl Session {
    pub fn configure(&mut self, prefs: &Preferences, previous: &Preferences) -> bool {
        let schedule_changed = prefs.night_mode != previous.night_mode
            || prefs.night_start != previous.night_start
            || prefs.night_end != previous.night_end;
        if !schedule_changed
            && prefs.night_kelvin == previous.night_kelvin
            && prefs.night_filter == previous.night_filter
            && prefs.night_transition == previous.night_transition
        {
            return false;
        }
        self.refresh(prefs, schedule_changed.then_some(Action::Resume));
        true
    }

    pub fn refresh(&mut self, prefs: &Preferences, action: Option<Action>) {
        let now = if prefs.night_mode == Mode::Schedule {
            local_seconds()
        } else {
            0
        };
        self.at(prefs, action, now);
    }

    fn at(&mut self, p: &Preferences, action: Option<Action>, now: i64) {
        let start = i64::from(p.night_start) * 60;
        let duration = (i64::from(p.night_end) * 60 - start).rem_euclid(DAY);
        let elapsed = (now - start).rem_euclid(DAY);
        let inside = elapsed < duration;
        let slot = now - elapsed + if inside { 0 } else { duration };
        // Повторное нажатие возвращает расписание. Изменение цвета его не сбрасывает.
        if p.night_mode != Mode::Schedule || action == Some(Action::Resume) {
            self.override_slot = None;
        } else {
            let keep = self.override_slot == Some(slot);
            self.override_slot = (keep ^ (action == Some(Action::Toggle))).then_some(slot);
        }
        let temporary = self.override_slot.is_some();
        let active = match p.night_mode {
            Mode::Off => false,
            Mode::On => true,
            Mode::Schedule => inside ^ temporary,
        };
        let mut kelvin = WHITE;
        let target = if !active {
            Target::Native
        } else if p.night_filter == Filter::Mono {
            Target::Mono
        } else {
            kelvin = p.night_kelvin;
            let fade = (i64::from(p.night_transition) * 60).min(duration / 2);
            if p.night_mode == Mode::Schedule && !temporary && fade > 0 {
                let progress = elapsed.min(duration - elapsed).min(fade);
                let change = (i64::from(WHITE - kelvin) * progress + fade / 2) / fade;
                // Резервный эффект требует перекомпиляции, гамма обновляется плавно.
                let step = if self.status.backend == "shader" {
                    100
                } else {
                    1
                };
                kelvin = (WHITE - ((change as u16 + step / 2) / step) * step).max(p.night_kelvin);
            }
            Target::Warm(kelvin)
        };
        if target != self.target {
            self.status.applied = false;
            self.status.backend = "";
            self.status.error.clear();
        }
        self.target = target;
        self.status.active = active;
        self.status.temporary = temporary;
        self.status.kelvin = kelvin;
    }

    pub fn complete(&mut self, result: Result<&'static str>) {
        self.status.backend = result.as_ref().copied().unwrap_or_default();
        self.status.applied = self.status.active && result.is_ok();
        self.status.error = result.err().map(|e| e.message).unwrap_or_default();
    }

    pub fn interval(&self, mode: Mode) -> Option<Duration> {
        let seconds = match self.target {
            _ if !self.status.error.is_empty() => 30,
            Target::Warm(_) if self.status.backend == "shader" => 15,
            Target::Warm(_) => 1,
            Target::Mono => 15,
            Target::Native if mode == Mode::Schedule => 10,
            Target::Native => return None,
        };
        Some(Duration::from_secs(seconds))
    }
}

// Та же точка белого, что у статического фильтра Biri (2500–6500 К).
pub fn white_point(kelvin: u16) -> [f64; 3] {
    let t = kelvin as f64 / 100.;
    let green = (99.4708025861 * t.ln() - 161.1195681661) / 254.11;
    let blue = (138.5177312231 * (t - 10.).ln() - 305.0447927307) / 250.04;
    [1., green.min(1.), blue.min(1.)]
}

#[derive(Default)]
pub struct Driver {
    gamma: Option<gamma::Gamma>,
    screen: Option<umbriel::ScreenLight>,
    last: Option<Target>,
}

impl Driver {
    pub fn apply(&mut self, target: Target) -> Result<&'static str> {
        let is_umbriel = compositor::umbriel();
        if !matches!(target, Target::Warm(_)) {
            self.gamma = None;
        }
        if is_umbriel {
            if self.last.is_none() {
                umbriel::cleanup()?;
            }
            if (target == Target::Native
                || (self.last == Some(Target::Mono) && matches!(target, Target::Warm(_))))
                && let Some(screen) = &mut self.screen
            {
                screen.clear()?;
                self.screen = None;
            }
        } else if self.last.is_none() || self.last == Some(Target::Mono) || target == Target::Mono {
            biri::set_mono(target == Target::Mono)?;
        }
        self.last = Some(target);
        match target {
            Target::Native => Ok(""),
            Target::Mono if !is_umbriel => Ok("ctm"),
            Target::Mono => self.shader(None),
            Target::Warm(kelvin) => {
                if self.screen.is_none() {
                    match self.warm(kelvin) {
                        Ok(()) => return Ok("gamma"),
                        Err(e) if is_umbriel && e.code == "night_light_unavailable" => (),
                        Err(e) => return Err(e),
                    }
                }
                self.shader(Some(kelvin))
            }
        }
    }

    fn warm(&mut self, kelvin: u16) -> Result<()> {
        let mut gamma = match self.gamma.take() {
            Some(gamma) => gamma,
            None => gamma::Gamma::new()?,
        };
        gamma.apply(white_point(kelvin))?;
        self.gamma = Some(gamma);
        Ok(())
    }

    fn shader(&mut self, warmth: Option<u16>) -> Result<&'static str> {
        let mut screen = match self.screen.take() {
            Some(screen) => screen,
            None => umbriel::ScreenLight::new()?,
        };
        if let Err(e) = screen.apply(warmth) {
            // Если связь прервалась во время установки, следующая команда
            // должна проверить временный пресет, даже при выключении.
            self.last = None;
            return Err(e);
        }
        self.screen = Some(screen);
        Ok("shader")
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn schedule() -> Preferences {
        Preferences {
            night_mode: Mode::Schedule,
            ..Default::default()
        }
    }

    #[test]
    fn fade_follows_local_time_even_after_sleep() {
        let p = schedule();
        let mut night = Session::default();
        for (minute, target) in [
            (1199, Target::Native),
            (1200, Target::Warm(6500)),
            (1215, Target::Warm(5500)),
            (1230, Target::Warm(4500)),
            (1440, Target::Warm(4500)),
            (1845, Target::Warm(5500)),
            (1860, Target::Native),
        ] {
            night.at(&p, None, minute * 60);
            assert_eq!(night.target, target);
        }
        let mut short = Preferences {
            night_start: 60,
            night_end: 70,
            ..p
        };
        night.at(&short, None, 65 * 60);
        assert_eq!(night.target, Target::Warm(4500));
        short.night_transition = 0;
        night.at(&short, None, 60 * 60);
        assert_eq!(night.target, Target::Warm(4500));
        short.night_filter = Filter::Mono;
        night.at(&short, None, 60 * 60);
        assert_eq!(night.target, Target::Mono);
    }

    #[test]
    fn shader_steps_do_not_affect_gamma_or_manual_temperature() {
        let mut p = schedule();
        let mut night = Session::default();
        night.at(&p, None, 1200 * 60);
        night.complete(Ok("shader"));
        night.at(&p, None, 1200 * 60 + 30);
        assert_eq!(night.target, Target::Warm(6500));
        night.at(&p, None, 1200 * 60 + 60);
        assert_eq!(night.target, Target::Warm(6400));
        night.complete(Ok("gamma"));
        night.at(&p, None, 1200 * 60 + 60);
        assert_eq!(night.target, Target::Warm(6433));
        p.night_mode = Mode::On;
        p.night_kelvin = 4321;
        night.complete(Ok("shader"));
        night.at(&p, None, 1200 * 60 + 60);
        assert_eq!(night.target, Target::Warm(4321));
    }

    #[test]
    fn override_only_lasts_until_the_next_boundary() {
        let mut p = schedule();
        let mut night = Session::default();
        night.at(&p, Some(Action::Toggle), 19 * 3600);
        assert_eq!(night.target, Target::Warm(4500));
        assert!(night.status.temporary);
        night.at(&p, None, 20 * 3600);
        assert_eq!(night.target, Target::Warm(6500));
        assert!(!night.status.temporary);
        night.at(&p, Some(Action::Toggle), 23 * 3600);
        assert_eq!(night.target, Target::Native);
        p.night_kelvin = 5600;
        night.at(&p, None, DAY + 3600);
        assert!(night.status.temporary);
        assert_eq!(night.target, Target::Native);
        night.at(&p, Some(Action::Resume), DAY + 3600);
        assert_eq!(night.target, Target::Warm(5600));
        night.at(&p, Some(Action::Toggle), DAY + 3600);
        night.at(&p, None, 2 * DAY + 3600);
        assert_eq!(night.target, Target::Warm(5600));
        assert!(!night.status.temporary);
    }

    #[test]
    fn warmer_presets_reduce_blue_and_keep_neutral_white() {
        assert_eq!(white_point(6500), [1.; 3]);
        let mut previous = [1.; 3];
        for k in [5600, 4500, 3000, 2500] {
            let rgb = white_point(k);
            assert_eq!(rgb[0], 1.);
            assert!(rgb[1] < previous[1] && rgb[2] < previous[2]);
            assert!(rgb[2] > 0. && rgb[2] < rgb[1]);
            previous = rgb;
        }
    }
}
