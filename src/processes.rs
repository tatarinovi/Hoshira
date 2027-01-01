//! On-demand snapshots, independent of the always-on performance history.
use crate::config::{Error, Result};
use serde_json::{Value, json};
use std::{collections::HashMap, fs, time::Duration};

struct Entry {
    name: String,
    ticks: u64,
    pages: u64,
}
type Table = HashMap<(u32, u64), Entry>;

fn parse(line: &str) -> Option<(u64, Entry)> {
    let (name, fields) = line.split_once('(')?.1.rsplit_once(") ")?;
    let mut it = fields.split_ascii_whitespace(); // starts at field 3
    let user = it.nth(11)?.parse::<u64>().ok()?;
    let system = it.next()?.parse::<u64>().ok()?;
    let start = it.nth(6)?.parse().ok()?;
    let pages = it.nth(1)?.parse().ok()?;
    Some((
        start,
        Entry {
            name: name.chars().filter(|c| !c.is_control()).collect(),
            ticks: user.saturating_add(system),
            pages,
        },
    ))
}

pub(crate) fn counters(path: &std::path::Path) -> Option<(u64, u64, u64)> {
    let (start, entry) = parse(&fs::read_to_string(path.join("stat")).ok()?)?;
    Some((start, entry.ticks, entry.pages))
}

pub(crate) fn page_bytes() -> u64 {
    unsafe extern "C" {
        fn getpagesize() -> i32;
    }
    // SAFETY: libc's getpagesize takes no arguments or pointers.
    unsafe { getpagesize() as u64 }
}

fn snapshot() -> Result<Table> {
    let mut table = Table::new();
    for item in fs::read_dir("/proc")?.flatten() {
        let Some(pid) = item.file_name().to_str().and_then(|s| s.parse().ok()) else {
            continue;
        };
        if let Ok(stat) = fs::read_to_string(item.path().join("stat"))
            && let Some((start, entry)) = parse(&stat)
        {
            table.insert((pid, start), entry);
        }
    }
    Ok(table)
}
fn ticks() -> Result<u64> {
    Ok(fs::read_to_string("/proc/stat")?
        .split_whitespace()
        .skip(1)
        .take(8)
        .filter_map(|s| s.parse::<u64>().ok())
        .sum())
}
pub fn top(metric: &str) -> Result<Value> {
    let cpu = metric == "cpu";
    if !cpu && metric != "ram" {
        return Err(Error::new("usage", "performance top cpu|ram"));
    }
    let mut before = Table::new();
    let scale = if cpu {
        let base = ticks()?;
        before = snapshot()?;
        std::thread::sleep(Duration::from_millis(450));
        100.0 / ticks()?.saturating_sub(base).max(1) as f64
    } else {
        page_bytes() as f64 / 1048576.0
    };
    let mut groups = HashMap::<String, (u64, usize)>::new();
    for (id, entry) in snapshot()? {
        let amount = if cpu {
            let Some(old) = before.get(&id) else { continue };
            entry.ticks.saturating_sub(old.ticks)
        } else {
            entry.pages
        };
        let group = groups.entry(entry.name).or_default();
        group.0 += amount;
        group.1 += 1;
    }
    let mut rows: Vec<_> = groups.into_iter().filter(|(_, v)| v.0 > 0).collect();
    rows.sort_unstable_by(|(a, x), (b, y)| y.0.cmp(&x.0).then(a.cmp(b)));
    let processes:Vec<_>=rows.into_iter().take(5).map(|(name,(value,count))|json!({"name":name,"count":count,"value":(value as f64*scale*10.).round()/10.})).collect();
    Ok(json!({"ok":true,"v":1,"unit":if cpu{"%"}else{"MiB"},"processes":processes}))
}
#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn stat_names_and_units() {
        let (id, p) = parse(
            "7 (task) name) S 4 5 6 7 8 9 10 11 12 13 120 20 16 17 18 19 20 21 333 23 499 25",
        )
        .unwrap();
        assert_eq!(
            (id, p.name.as_str(), p.ticks, p.pages),
            (333, "task) name", 140, 499)
        );
        assert!(parse("bad").is_none());
        assert!(top("other").is_err());
    }
}
