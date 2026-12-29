use std::fs;
use std::path::{Path, PathBuf};

pub(super) fn cpu_name(info: &str) -> Option<String> {
    info.lines().find_map(|line| {
        let (key, value) = line.split_once(':')?;
        (key.trim() == "model name" && !value.trim().is_empty()).then(|| value.trim().to_owned())
    })
}

pub(super) fn temperature(input: &Path) -> Option<f64> {
    let v = fs::read_to_string(input).ok()?.trim().parse::<i32>().ok()?;
    (-40000..=150000)
        .contains(&v)
        .then_some(f64::from(v) / 1000.0)
}

// Never substitute a drive or motherboard sensor when a package sensor is absent.
pub(super) fn discover(root: &Path, cpu: bool) -> Option<PathBuf> {
    fs::read_dir(root)
        .ok()?
        .flatten()
        .filter_map(|device| {
            let path = device.path();
            let name = fs::read_to_string(path.join("name")).ok()?;
            let labels: &[&str] = match (cpu, name.trim()) {
                (true, "coretemp") => &["Package id 0", "Package id "],
                (true, "k10temp" | "zenpower") => &["Tdie", "Tctl"],
                (false, "amdgpu") => &["edge", "junction"],
                _ => return None,
            };
            fs::read_dir(&path)
                .ok()?
                .flatten()
                .filter_map(|file| {
                    let file_name = file.file_name();
                    let prefix = file_name.to_str()?.strip_suffix("_label")?;
                    if !prefix.starts_with("temp") {
                        return None;
                    }
                    let label = fs::read_to_string(file.path()).ok()?;
                    let rank = labels.iter().position(|key| label.starts_with(key))?;
                    let input = path.join(format!("{prefix}_input"));
                    temperature(&input).map(|_| (rank, input))
                })
                .min()
        })
        .min()
        .map(|(_, path)| path)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn cpu_label_is_trimmed() {
        assert_eq!(
            cpu_name("model : 6\nmodel name\t: CPU X \n").as_deref(),
            Some("CPU X")
        );
        assert_eq!(cpu_name("processor : 0"), None);
    }

    #[test]
    fn package_sensor_ignores_disks_and_individual_cores() {
        let root = std::env::temp_dir().join(format!("hoshira-sensors-{}", std::process::id()));
        fs::create_dir(&root).unwrap();
        let cpu = root.join("hwmon4");
        fs::create_dir(&cpu).unwrap();
        fs::write(cpu.join("name"), "coretemp\n").unwrap();
        fs::write(cpu.join("temp1_label"), "Core 0").unwrap();
        fs::write(cpu.join("temp1_input"), "90000").unwrap();
        fs::write(cpu.join("temp2_label"), "Package id 0\n").unwrap();
        let input = cpu.join("temp2_input");
        fs::write(&input, "47500\n").unwrap();
        assert_eq!(discover(&root, true).as_ref(), Some(&input));
        assert_eq!(temperature(&input), Some(47.5));
        assert_eq!(discover(&root, false), None);
        fs::write(cpu.join("name"), "nvme").unwrap();
        assert_eq!(discover(&root, true), None);
        fs::write(input.clone(), "2147483647").unwrap();
        assert_eq!(temperature(&input), None);
        fs::remove_dir_all(root).unwrap();
    }
}
