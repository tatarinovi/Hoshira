//! Preview compositor changes without writing them until the user can see and accept them.
mod profiles;

use crate::config::{Error, Result};
use serde::{Deserialize, Serialize};
use serde_json::{Value, json};
use std::{
    collections::BTreeMap,
    fs::{self, File},
    io::{self, Write},
    os::unix::process::CommandExt,
    process::Command,
    sync::mpsc,
    thread,
    time::Duration,
};

const LAYOUT: &str = "cfg/layout.kdl";
const SECONDS: u64 = 20;
const ROTATIONS: [&str; 8] = [
    "normal",
    "90",
    "180",
    "270",
    "flipped",
    "flipped-90",
    "flipped-180",
    "flipped-270",
];

#[derive(Debug, Deserialize, Serialize, Clone, PartialEq, Eq)]
struct Mode {
    width: u32,
    height: u32,
    #[serde(alias = "refresh_mhz")]
    refresh_rate: u32,
}
impl Mode {
    fn spec(&self) -> String {
        format!(
            "{}x{}@{}.{:03}",
            self.width,
            self.height,
            self.refresh_rate / 1000,
            self.refresh_rate % 1000
        )
    }
}

#[derive(Debug, Deserialize, Serialize, Clone, PartialEq)]
#[serde(deny_unknown_fields)]
struct Setting {
    mode: Mode,
    #[serde(default)]
    vrr: bool,
    scale: f64,
    transform: String,
    x: i32,
    y: i32,
}
type Plan = BTreeMap<String, Setting>;
#[derive(Deserialize, Serialize)]
struct Output {
    #[serde(default, skip_serializing_if = "Option::is_none")]
    powered: Option<bool>,
    model: String,
    #[serde(default)]
    vrr_supported: bool,
    #[serde(default)]
    vrr_enabled: bool,
    modes: Vec<Mode>,
    current_mode: Option<usize>,
    logical: Option<Logical>,
}
#[derive(Deserialize, Serialize)]
struct Logical {
    x: i32,
    y: i32,
    scale: f64,
    transform: String,
}
type Outputs = BTreeMap<String, Output>;

fn reject(message: impl ToString) -> Error {
    Error::new("displays", message)
}

fn msg(args: &[&str]) -> Result<Vec<u8>> {
    let output = Command::new("niri").arg("msg").args(args).output()?;
    if !output.status.success() {
        return Err(reject(String::from_utf8_lossy(&output.stderr).trim()));
    }
    Ok(output.stdout)
}

// В Umbriel DPMS не меняет расположение выхода. Только enabled определяет,
// нужно ли показывать экран в схеме. adaptive_sync может быть неизвестен.
fn umbriel_outputs() -> Result<Outputs> {
    #[derive(Deserialize)]
    struct Entry {
        name: String,
        model: String,
        enabled: bool,
        powered: bool,
        adaptive_sync: Option<bool>,
        position: Position,
        scale: f64,
        transform: String,
        modes: Vec<Choice>,
    }
    #[derive(Deserialize)]
    struct Position {
        x: i32,
        y: i32,
    }
    #[derive(Deserialize)]
    struct Choice {
        #[serde(flatten)]
        mode: Mode,
        current: bool,
    }
    let entries: Vec<Entry> =
        serde_json::from_value(crate::umbriel::query("outputs")?).map_err(reject)?;
    let mut outputs = Outputs::new();
    for entry in entries {
        let current_mode = entry.modes.iter().position(|m| m.current);
        let output = Output {
            model: entry.model,
            powered: Some(entry.powered),
            vrr_supported: entry.adaptive_sync.is_some(),
            vrr_enabled: entry.adaptive_sync.unwrap_or(false),
            modes: entry.modes.into_iter().map(|m| m.mode).collect(),
            current_mode: current_mode.filter(|_| entry.enabled),
            logical: entry.enabled.then_some(Logical {
                x: entry.position.x,
                y: entry.position.y,
                scale: entry.scale,
                transform: entry.transform,
            }),
        };
        outputs.insert(entry.name, output);
    }
    Ok(outputs)
}

fn snapshot() -> Result<(Outputs, Plan)> {
    let outputs = if crate::compositor::umbriel() {
        umbriel_outputs()?
    } else {
        serde_json::from_slice(&msg(&["-j", "outputs"])?).map_err(reject)?
    };
    let mut plan = Plan::new();
    for (name, output) in &outputs {
        if let (Some(mode), Some(logical)) = (output.current_mode, &output.logical) {
            let raw = logical.transform.to_lowercase().replace(['_', '-'], "");
            let transform = ROTATIONS
                .iter()
                .find(|t| t.replace('-', "") == raw)
                .ok_or_else(|| reject(format!("Неизвестный поворот {raw}")))?;
            plan.insert(
                name.clone(),
                Setting {
                    mode: output
                        .modes
                        .get(mode)
                        .ok_or_else(|| reject("Список режимов изменился"))?
                        .clone(),
                    scale: logical.scale,
                    vrr: output.vrr_enabled,
                    x: logical.x,
                    y: logical.y,
                    transform: transform.to_string(),
                },
            );
        }
    }
    Ok((outputs, plan))
}

fn check(outputs: &Outputs, before: &Plan, next: &Plan) -> Result<()> {
    if next.is_empty() || before.is_empty() {
        return Err(reject("Нужен хотя бы один работающий экран."));
    }
    if before.keys().chain(next.keys()).any(|name| {
        !outputs.contains_key(name)
            || name.is_empty()
            || name.starts_with('-')
            || !name
                .bytes()
                .all(|b| b.is_ascii_alphanumeric() || b"-_.".contains(&b))
    }) {
        return Err(reject("Подключённые экраны изменились. Обновите список."));
    }
    let mut rects = Vec::new();
    for (name, setting) in next {
        if !outputs[name].modes.contains(&setting.mode)
            || setting.vrr && !outputs[name].vrr_supported
            || !(0.5..=4.0).contains(&setting.scale)
            || setting.x.unsigned_abs().max(setting.y.unsigned_abs()) > 100_000
            || !ROTATIONS.contains(&setting.transform.as_str())
        {
            return Err(reject(format!("Недопустимый режим или положение {name}")));
        }
        let (mut width, mut height) = (setting.mode.width, setting.mode.height);
        if setting.transform.ends_with("90") || setting.transform.ends_with("270") {
            std::mem::swap(&mut width, &mut height);
        }
        let (x, y) = (setting.x, setting.y);
        let right = x + (width as f64 / setting.scale).round() as i32;
        let bottom = y + (height as f64 / setting.scale).round() as i32;
        if rects
            .iter()
            .any(|&(a, b, c, d)| x < c && a < right && y < d && b < bottom)
        {
            return Err(reject(
                "Экраны перекрываются. Раздвиньте их или нажмите «В ряд».",
            ));
        }
        rects.push((x, y, right, bottom));
    }
    Ok(())
}

fn known_body(old: &str) -> bool {
    let mut lines = old.lines().skip(1);
    let Some(mode) = lines.next() else {
        return false;
    };
    if mode == "    off" {
        return lines.next() == Some("}") && lines.next().is_none();
    }
    mode.starts_with("    mode ")
        && ["    scale ", "    transform ", "    position "]
            .iter()
            .all(|prefix| lines.next().is_some_and(|line| line.starts_with(prefix)))
        && matches!(
            lines.collect::<Vec<_>>().as_slice(),
            ["}"] | ["    variable-refresh-rate", "}"]
        )
}

fn render(original: &str, before: &Plan, plan: &Plan) -> Result<String> {
    let mut text = original.to_owned();
    for name in plan
        .keys()
        .chain(before.keys().filter(|n| !plan.contains_key(*n)))
    {
        let start = format!("// Hoshira display {name}\n");
        let end = format!("// End Hoshira display {name}\n");
        let body = if let Some(s) = plan.get(name) {
            let vrr = if s.vrr {
                "    variable-refresh-rate\n"
            } else {
                ""
            };
            format!(
                "    mode \"{}\"\n    scale {}\n    transform \"{}\"\n    position x={} y={}\n{vrr}",
                s.mode.spec(),
                s.scale,
                s.transform,
                s.x,
                s.y
            )
        } else {
            "    off\n".into()
        };
        let block = format!("{start}output \"{name}\" {{\n{body}}}\n{end}");
        if let Some((head, tail)) = text.split_once(&start) {
            let (old, rest) = tail
                .split_once(&end)
                .ok_or_else(|| reject("Повреждён блок экрана"))?;
            if !old.starts_with(&format!("output \"{name}\" {{\n"))
                || !known_body(old)
                || !old.ends_with("}\n")
                || rest.contains(&start)
            {
                return Err(reject(
                    "Блок экрана изменён вручную. Проверьте cfg/layout.kdl.",
                ));
            }
            text = format!("{head}{block}{rest}");
        } else {
            if text
                .lines()
                .any(|l| l.trim_start().starts_with(&format!("output \"{name}\"")))
            {
                return Err(reject(format!(
                    "{name} уже настроен вручную в cfg/layout.kdl"
                )));
            }
            if !text.ends_with('\n') {
                text.push('\n');
            }
            text.push_str(&block);
        }
    }
    Ok(text)
}

// Keep the previous display lit until a replacement is actually mapped.
fn apply(from: &Plan, to: &Plan) -> Result<()> {
    for name in to.keys().filter(|n| !from.contains_key(*n)) {
        msg(&["output", name, "on"])?;
    }
    if to.keys().any(|name| !from.contains_key(name)) {
        let mut mapped = false;
        for _ in 0..20 {
            let (_, active) = snapshot()?;
            if to.keys().all(|name| active.contains_key(name)) {
                mapped = true;
                break;
            }
            thread::sleep(Duration::from_millis(100));
        }
        if !mapped {
            return Err(reject(
                "Экран не включился. Прежние выходы оставлены включёнными.",
            ));
        }
    }
    let (outputs, current) = snapshot()?;
    for (name, s) in to {
        let prev = current
            .get(name)
            .ok_or_else(|| reject("Экран отсоединён"))?;
        if s.mode != prev.mode {
            msg(&["output", name, "mode", &s.mode.spec()])?;
        }
        if s.scale != prev.scale {
            msg(&["output", name, "scale", &s.scale.to_string()])?;
        }
        if s.transform != prev.transform {
            msg(&["output", name, "transform", &s.transform])?;
        }
        if s.vrr != prev.vrr && outputs[name].vrr_supported {
            msg(&["output", name, "vrr", if s.vrr { "on" } else { "off" }])?;
        }
    }
    if from.keys().any(|n| !to.contains_key(n)) {
        let (_, active) = snapshot()?;
        if !to.keys().any(|n| active.contains_key(n)) {
            return Err(reject("Нет рабочего экрана для переключения"));
        }
        for name in from
            .keys()
            .filter(|n| !to.contains_key(*n) && active.contains_key(*n))
        {
            msg(&["output", name, "off"])?;
        }
    }
    for (name, s) in to {
        msg(&[
            "output",
            name,
            "position",
            "set",
            "--",
            &s.x.to_string(),
            &s.y.to_string(),
        ])?;
    }
    Ok(())
}

fn verify(target: &Plan) -> Result<()> {
    for _ in 0..15 {
        thread::sleep(Duration::from_millis(100));
        if snapshot()?.1 == *target {
            return Ok(());
        }
    }
    Err(reject(
        "Композитор не подтвердил расположение или режим экрана",
    ))
}

#[derive(Deserialize)]
struct Change {
    before: Plan,
    next: Plan,
}

pub(crate) fn confirm() -> Result<bool> {
    let (tx, rx) = mpsc::channel();
    thread::spawn(move || {
        let mut line = String::new();
        let _ = io::stdin().read_line(&mut line);
        let _ = tx.send(line.trim() == "confirm");
    });
    let event = json!({"ok":true,"v":1,"event":"preview","seconds":SECONDS});
    writeln!(io::stdout(), "{event}")?;
    Ok(rx
        .recv_timeout(Duration::from_secs(SECONDS))
        .unwrap_or(false))
}

fn restore(before: &Plan, attempted: &Plan) -> Result<()> {
    let (outputs, current) = snapshot()?;
    // A cable may have been removed while the confirmation was visible.
    // Restore surviving screens and never disable a newly plugged-in display.
    let mut target = before.clone();
    target.retain(|name, _| outputs.contains_key(name));
    if target.is_empty() {
        return Err(reject("Подключите прежние экраны и проверьте режимы"));
    }
    let missing = target.len() != before.len();
    for (name, setting) in &current {
        if !attempted.contains_key(name) {
            target
                .entry(name.clone())
                .or_insert_with(|| setting.clone());
        }
    }
    apply(&current, &target)?;
    verify(&target)?;
    if missing {
        return Err(reject("Восстановлены только подключённые экраны"));
    }
    Ok(())
}

fn guard(raw: &str) -> Result<Value> {
    let change: Change = serde_json::from_str(raw).map_err(reject)?;
    let root = crate::preset::root()?;
    let lock = File::open(&root)?;
    lock.try_lock()
        .map_err(|_| reject("Другое изменение Niri ещё не завершено"))?;
    let (outputs, before) = snapshot()?;
    if change.before != before {
        return Err(reject("Настройки изменились. Обновите список экранов."));
    }
    let next = change.next;
    check(&outputs, &before, &next)?;
    let path = root.join(LAYOUT);
    if path.is_symlink() || path.parent().unwrap().is_symlink() {
        return Err(reject("Для записи необходим обычный файл cfg/layout.kdl"));
    }
    let original = fs::read_to_string(&path)?;
    let new = render(&original, &before, &next)?;
    crate::preset::validate(&root, LAYOUT, &new)?;
    let result: Result<bool> = (|| {
        apply(&before, &next)?;
        verify(&next)?;
        if !confirm()? {
            return Ok(false);
        }
        verify(&next)?;
        crate::preset::commit_locked(&root, LAYOUT, &original, &new)?;
        // Keep the lock across the compositor’s debounced configuration reload.
        thread::sleep(Duration::from_millis(650));
        Ok(true)
    })();
    if !matches!(result, Ok(true)) {
        restore(&before, &next).map_err(|e| Error::new("rollback_failed", e.message))?;
    }
    Ok(json!({"ok":true,"v":1,"saved":result?}))
}

pub fn run(args: &[&str]) -> Result<Value> {
    if crate::compositor::umbriel() && args != ["list"] {
        return Err(Error::new(
            "unsupported",
            "В Umbriel доступен только просмотр экранов",
        ));
    }
    match args {
        ["profiles", rest @ ..] => profiles::run(rest),
        ["list"] => {
            let (outputs, plan) = snapshot()?;
            Ok(json!({"ok":true,"v":1,"outputs":outputs,"plan":plan}))
        }
        ["preview", raw] => {
            // Quickshell may terminate its direct child when a page closes. The worker
            // owns the rollback and receives EOF on stdin even if its parent is gone.
            let status = Command::new(std::env::current_exe()?)
                .args(["displays", "guard", raw])
                .process_group(0)
                .status()?;
            std::process::exit(status.code().unwrap_or(1))
        }
        ["guard", raw] => guard(raw),
        _ => Err(Error::new(
            "usage",
            "hoshira displays list | preview JSON | profiles [save NAME JSON | delete NAME]",
        )),
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn plan_requires_known_modes_and_disjoint_logical_rectangles() {
        let mode = Mode {
            width: 2560,
            height: 1440,
            refresh_rate: 144000,
        };
        let make_output = || Output {
            powered: None,
            model: "test".into(),
            vrr_supported: false,
            vrr_enabled: false,
            modes: vec![mode.clone()],
            current_mode: Some(0),
            logical: None,
        };
        let outputs = Outputs::from([
            ("DP-3".into(), make_output()),
            ("DP-4".into(), make_output()),
        ]);
        let left = Setting {
            vrr: false,
            mode,
            x: -1152,
            y: 0,
            scale: 1.25,
            transform: "90".into(),
        };
        let right = Setting {
            x: 0,
            ..left.clone()
        };
        let before = Plan::from([("DP-3".into(), left), ("DP-4".into(), right)]);
        let mut next = before.clone();
        check(&outputs, &before, &next).unwrap();
        next.get_mut("DP-3").unwrap().x += 1;
        assert!(check(&outputs, &before, &next).is_err());
        next = before.clone();
        next.get_mut("DP-4").unwrap().mode.refresh_rate += 1;
        assert!(check(&outputs, &before, &next).is_err());
        next.remove("DP-4");
        check(&outputs, &before, &next).unwrap();
        check(&outputs, &next, &before).unwrap();
        assert!(check(&outputs, &next, &Plan::new()).is_err());
        let off = render("", &before, &next).unwrap();
        assert!(off.contains("    off\n"));
        assert!(!render(&off, &next, &before).unwrap().contains("    off\n"));
        next.get_mut("DP-3").unwrap().vrr = true;
        assert!(check(&outputs, &before, &next).is_err());
        let mut outputs = outputs;
        outputs.get_mut("DP-3").unwrap().vrr_supported = true;
        check(&outputs, &before, &next).unwrap();
        let vrr = render(&off, &before, &next).unwrap();
        assert!(vrr.contains("    variable-refresh-rate\n"));
        assert_eq!(render(&vrr, &before, &next).unwrap(), vrr);
    }

    #[test]
    fn layout_is_stable_and_disconnected_outputs_are_preserved() {
        let s = Setting {
            vrr: false,
            mode: Mode {
                width: 1920,
                height: 1080,
                refresh_rate: 59940,
            },
            scale: 1.0,
            transform: "normal".into(),
            x: -1920,
            y: 0,
        };
        let plan = Plan::from([("DP-1".into(), s.clone())]);
        let text = render("layout { gaps 10; }\n", &plan, &plan).unwrap();
        assert!(text.contains("1920x1080@59.940"));
        assert_eq!(render(&text, &plan, &plan).unwrap(), text);
        let both = render(&text, &Plan::new(), &Plan::from([("DP-2".into(), s)])).unwrap();
        assert!(both.starts_with(&text));
        assert!(render("output \"DP-1\" {}\n", &plan, &plan).is_err());
    }
}
