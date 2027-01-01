mod network;
mod nvidia;
mod sensors;

use serde::{Deserialize, Serialize};
use std::{
    collections::VecDeque,
    ffi::CString,
    fs,
    io::{BufRead, BufReader},
    path::PathBuf,
    sync::{Arc, Mutex},
    thread,
    time::{Duration, Instant, SystemTime, UNIX_EPOCH},
};

const PERIOD: Duration = Duration::from_secs(2);
const WINDOW_MS: u64 = 60_000;

#[derive(Clone, Copy, Serialize, Deserialize, Debug, PartialEq)]
struct Usage {
    used: u64,
    total: u64,
}

impl Usage {
    fn new(used: u64, total: u64) -> Option<Self> {
        (total > 0 && used <= total).then_some(Self { used, total })
    }
}

#[derive(Clone, Copy, Debug, PartialEq)]
struct Cpu {
    total: u64,
    idle: u64,
}

impl Cpu {
    fn parse(line: &str) -> Option<Self> {
        let mut fields = line.strip_prefix("cpu ")?.split_whitespace();
        // guest and guest_nice are already included in user and nice.
        let mut ticks = [0_u64; 8];
        for counter in &mut ticks {
            *counter = fields.next()?.parse().ok()?;
        }
        Some(Self {
            total: ticks.iter().sum(),
            idle: ticks[3] + ticks[4],
        })
    }

    fn percent(self, previous: Self) -> Option<f64> {
        let total = self.total.checked_sub(previous.total)?;
        let idle = self.idle.checked_sub(previous.idle)?;
        let busy = total.checked_sub(idle)?;
        (total > 0).then(|| (busy as f64 * 1000.0 / total as f64).round() / 10.0)
    }
}

fn memory(info: &str, total_key: &str, free_key: &str) -> Option<Usage> {
    let bytes = |key: &str| {
        info.lines()
            .find_map(|line| line.strip_prefix(key))?
            .split_whitespace()
            .next()?
            .parse::<u64>()
            .ok()?
            .checked_mul(1024)
    };
    let total = bytes(total_key)?;
    Usage::new(total.checked_sub(bytes(free_key)?)?, total)
}

fn ram(info: &str) -> Option<Usage> {
    memory(info, "MemTotal:", "MemAvailable:")
}

fn swap(info: &str) -> Option<Usage> {
    memory(info, "SwapTotal:", "SwapFree:")
}

enum Gpu {
    Nvidia(nvidia::Nvidia),
    Sysfs {
        root: PathBuf,
        temperature: Option<PathBuf>,
        name: Option<String>,
    },
}

impl Gpu {
    fn detect() -> Option<Self> {
        let mut cards = fs::read_dir("/sys/class/drm")
            .ok()?
            .flatten()
            .filter(|entry| {
                entry
                    .file_name()
                    .to_string_lossy()
                    .strip_prefix("card")
                    .is_some_and(|s| s.parse::<u32>().is_ok())
            })
            .map(|entry| entry.path().join("device"))
            .collect::<Vec<_>>();
        cards.sort_by_key(|path| {
            (
                !fs::read_to_string(path.join("boot_vga")).is_ok_and(|s| s.trim() == "1"),
                path.clone(),
            )
        });
        cards.into_iter().find_map(|path| {
            if fs::read_to_string(path.join("power/runtime_status"))
                .is_ok_and(|s| s.trim() == "suspended")
            {
                return None;
            }
            if fs::read_to_string(path.join("vendor")).ok()?.trim() == "0x10de" {
                let pci =
                    CString::new(path.canonicalize().ok()?.file_name()?.as_encoded_bytes()).ok()?;
                nvidia::Nvidia::open(&pci).map(Self::Nvidia)
            } else {
                let temperature = sensors::discover(&path.join("hwmon"), false);
                let name = fs::read_to_string(path.join("product_name"))
                    .ok()
                    .map(|s| s.trim().to_owned())
                    .filter(|s| !s.is_empty());
                let gpu = Self::Sysfs {
                    root: path,
                    temperature,
                    name,
                };
                (gpu.memory().is_some() || gpu.utilization().is_some()).then_some(gpu)
            }
        })
    }

    fn utilization(&self) -> Option<u32> {
        match self {
            Self::Nvidia(card) => card.utilization(),
            Self::Sysfs { root, .. } => fs::read_to_string(root.join("gpu_busy_percent"))
                .ok()?
                .trim()
                .parse::<u32>()
                .ok()
                .filter(|n| *n <= 100),
        }
    }

    fn temperature(&self) -> Option<f64> {
        match self {
            Self::Nvidia(card) => card.temperature(),
            Self::Sysfs { temperature, .. } => sensors::temperature(temperature.as_ref()?),
        }
    }

    fn name(&self) -> Option<String> {
        match self {
            Self::Nvidia(card) => card.name.clone(),
            Self::Sysfs { name, .. } => name.clone(),
        }
    }

    fn memory(&self) -> Option<Usage> {
        match self {
            Self::Nvidia(card) => card.memory(),
            Self::Sysfs { root, .. } => {
                let read = |name: &str| {
                    fs::read_to_string(root.join(name))
                        .ok()?
                        .trim()
                        .parse::<u64>()
                        .ok()
                };
                Usage::new(read("mem_info_vram_used")?, read("mem_info_vram_total")?)
            }
        }
    }
}

#[derive(Default, Serialize, Deserialize)]
struct Sample {
    time_ms: u64,
    cpu: Option<f64>,
    cpu_temp: Option<f64>,
    cpu_name: Option<String>,
    gpu: Option<u32>,
    gpu_temp: Option<f64>,
    gpu_name: Option<String>,
    ram: Option<Usage>,
    vram: Option<Usage>,
    swap: Option<Usage>,
    network: Option<network::Network>,
}

#[derive(Default)]
pub struct History(VecDeque<Sample>);

impl History {
    fn insert(&mut self, sample: Sample) {
        if self.0.back().is_some_and(|s| s.time_ms >= sample.time_ms) {
            self.0.clear();
        }
        while self.0.len() >= 31
            || self
                .0
                .front()
                .is_some_and(|s| sample.time_ms - s.time_ms > WINDOW_MS)
        {
            self.0.pop_front();
        }
        self.0.push_back(sample);
    }

    pub fn snapshot(&self) -> serde_json::Value {
        serde_json::json!(self.0)
    }

    pub fn start(saved: serde_json::Value) -> std::io::Result<Arc<Mutex<Self>>> {
        let now = SystemTime::now()
            .duration_since(UNIX_EPOCH)
            .unwrap_or_default()
            .as_millis() as u64;
        let mut initial = Self::default();
        for row in serde_json::from_value::<Vec<Sample>>(saved).unwrap_or_default() {
            if row.time_ms < now && now - row.time_ms <= WINDOW_MS {
                initial.insert(row);
            }
        }
        let history = Arc::new(Mutex::new(initial));
        let target = history.clone();
        thread::Builder::new()
            .name("performance".into())
            .spawn(move || {
                let cpu_name = fs::read_to_string("/proc/cpuinfo")
                    .ok()
                    .and_then(|text| sensors::cpu_name(&text));
                let mut cpu_sensor = None;
                let mut gpu = None;
                let mut retry = Instant::now();
                let mut previous = None;
                let mut net = network::Meter::default();
                loop {
                    let start = Instant::now();
                    if start >= retry {
                        if gpu.is_none() {
                            gpu = Gpu::detect();
                        }
                        cpu_sensor =
                            sensors::discover(std::path::Path::new("/sys/class/hwmon"), true);
                        retry = start + Duration::from_secs(60);
                    }
                    let vram = gpu.as_ref().and_then(Gpu::memory);
                    let gpu_temp = gpu.as_ref().and_then(Gpu::temperature);
                    let gpu_name = gpu.as_ref().and_then(Gpu::name);
                    let utilization = gpu.as_ref().and_then(Gpu::utilization);
                    let cpu_temp = cpu_sensor.as_deref().and_then(sensors::temperature);
                    if vram.is_none() && gpu_temp.is_none() && utilization.is_none() {
                        gpu = None;
                    }
                    let mut line = String::new();
                    let counters = fs::File::open("/proc/stat").ok().and_then(|file| {
                        BufReader::with_capacity(512, file)
                            .read_line(&mut line)
                            .ok()?;
                        Cpu::parse(&line)
                    });
                    let info = fs::read_to_string("/proc/meminfo").unwrap_or_default();
                    let network = net.sample();
                    let ram = ram(&info);
                    let swap = swap(&info);
                    let time_ms = SystemTime::now()
                        .duration_since(UNIX_EPOCH)
                        .unwrap_or_default()
                        .as_millis() as u64;
                    let cpu = counters
                        .zip(previous)
                        .and_then(|(current, last)| current.percent(last));
                    previous = counters;
                    target.lock().unwrap().insert(Sample {
                        time_ms,
                        cpu,
                        cpu_name: cpu_name.clone(),
                        cpu_temp,
                        gpu: utilization,
                        gpu_name,
                        gpu_temp,
                        ram,
                        swap,
                        network,
                        vram,
                    });
                    thread::sleep(PERIOD.saturating_sub(start.elapsed()));
                }
            })?;
        Ok(history)
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn delta_excludes_wait_and_does_not_count_guests_twice() {
        let a = Cpu::parse("cpu  10 5 5 10 10 0 0 0 0 0").unwrap();
        let b = Cpu::parse("cpu  20 5 15 50 50 0 0 0 7 3").unwrap();
        assert_eq!(b.percent(a), Some(20.0));
        assert_eq!(a.percent(b), None);
        assert_eq!(b.percent(b), None);
        assert_eq!(Cpu::parse("cpu0 1 2 3"), None);
    }

    #[test]
    fn memory_uses_available_and_guards_against_missing_data() {
        assert_eq!(
            ram("MemTotal: 1024 kB\nMemFree: 1 kB\nMemAvailable: 600 kB"),
            Usage::new(424 * 1024, 1024 * 1024)
        );
        assert_eq!(ram("MemTotal: 1024 kB"), None);
        assert_eq!(
            swap("SwapTotal: 4096 kB\nSwapFree: 3072 kB"),
            Usage::new(1024 * 1024, 4096 * 1024)
        );
        assert_eq!(swap("SwapTotal: 0 kB\nSwapFree: 0 kB"), None);
        assert_eq!(swap("SwapTotal: 2 kB\nSwapFree: 3 kB"), None);
        assert_eq!(Usage::new(0, 0), None);
        assert_eq!(Usage::new(2, 1), None);
    }

    #[test]
    fn hardware_fields_are_independent_and_optional() {
        let mut history = History::default();
        history.insert(Sample {
            cpu: Some(19.2),
            cpu_temp: Some(45.5),
            gpu: Some(0),
            gpu_name: Some("Adapter".into()),
            ..Sample::default()
        });
        let sample = &history.snapshot()[0];
        assert_eq!(sample["cpu"], 19.2);
        assert_eq!(sample["gpu"], 0);
        assert_eq!(sample["cpu_temp"], 45.5);
        assert_eq!(sample["gpu_name"], "Adapter");
        for key in ["cpu_name", "gpu_temp", "vram"] {
            assert!(sample.get(key).unwrap().is_null());
        }
    }

    #[test]
    fn ring_bounds_age_and_count() {
        let mut history = History::default();
        let add = |history: &mut History, time_ms| {
            history.insert(Sample {
                time_ms,
                ..Sample::default()
            })
        };
        for i in 0..100 {
            add(&mut history, i * 2000);
        }
        assert_eq!(history.0.len(), 31);
        assert_eq!(history.snapshot()[0]["time_ms"], 138000);
        add(&mut history, 300000);
        assert_eq!(history.0.len(), 1);
        add(&mut history, 5000);
        assert_eq!(history.0.len(), 1);
        assert!(history.snapshot()[0]["vram"].is_null());
    }
}
