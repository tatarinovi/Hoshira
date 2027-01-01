// Adapted from Trendorin/yami 4.0.1, shell/src/sys.rs (LICENSES/Yami-MIT.txt).
use serde::{Deserialize, Serialize};
use std::{fs, time::Instant};

#[derive(Serialize, Deserialize)]
pub(super) struct Network {
    iface: String,
    rx: Option<u64>,
    tx: Option<u64>,
}

struct Counters {
    at: Instant,
    iface: String,
    rx: u64,
    tx: u64,
}

fn usable(flags: &str, iface: &str) -> bool {
    // RTF_UP without RTF_REJECT. IPv6 lists a synthetic default route on lo.
    iface != "lo" && u32::from_str_radix(flags, 16).is_ok_and(|f| f & 0x201 == 1)
}

fn ipv4(table: &str) -> Option<&str> {
    table
        .lines()
        .filter_map(|row| {
            let mut parts = row.split_whitespace();
            let iface = parts.next()?;
            if parts.next()? != "00000000" || !usable(parts.nth(1)?, iface) {
                return None;
            }
            let metric = parts.nth(2)?.parse::<u32>().ok()?;
            (parts.next()? == "00000000").then_some((metric, iface))
        })
        .min_by_key(|r| r.0)
        .map(|r| r.1)
}

fn ipv6(table: &str) -> Option<&str> {
    table
        .lines()
        .filter_map(|row| {
            let mut parts = row.split_whitespace();
            // Both destination and source prefix must be unrestricted.
            if parts.nth(1)? != "00" || parts.nth(1)? != "00" {
                return None;
            }
            let metric = u32::from_str_radix(parts.nth(1)?, 16).ok()?;
            let flags = parts.nth(2)?;
            let iface = parts.next()?;
            usable(flags, iface).then_some((metric, iface))
        })
        .min_by_key(|r| r.0)
        .map(|r| r.1)
}

fn bytes(dev: &str, iface: &str) -> Option<(u64, u64)> {
    dev.lines().find_map(|row| {
        let (name, values) = row.rsplit_once(':')?;
        if name.trim() != iface {
            return None;
        }
        let mut fields = values.split_whitespace();
        Some((fields.next()?.parse().ok()?, fields.nth(7)?.parse().ok()?))
    })
}

impl Counters {
    fn read() -> Option<Self> {
        let iface = fs::read_to_string("/proc/net/route")
            .ok()
            .and_then(|s| ipv4(&s).map(str::to_owned))
            .or_else(|| {
                ipv6(&fs::read_to_string("/proc/net/ipv6_route").ok()?).map(str::to_owned)
            })?;
        let (rx, tx) = bytes(&fs::read_to_string("/proc/net/dev").ok()?, &iface)?;
        Some(Self {
            at: Instant::now(),
            iface,
            rx,
            tx,
        })
    }

    fn rates(&self, prev: &Self) -> Option<(u64, u64)> {
        let elapsed = self.at.checked_duration_since(prev.at)?.as_secs_f64();
        if self.iface != prev.iface || elapsed == 0.0 || elapsed > 3.5 {
            return None;
        }
        let rate = |delta: u64| (delta as f64 / elapsed).round() as u64;
        Some((
            rate(self.rx.checked_sub(prev.rx)?),
            rate(self.tx.checked_sub(prev.tx)?),
        ))
    }
}

#[derive(Default)]
pub(super) struct Meter(Option<Counters>);

impl Meter {
    pub(super) fn sample(&mut self) -> Option<Network> {
        self.update(Counters::read())
    }

    fn update(&mut self, current: Option<Counters>) -> Option<Network> {
        let previous = std::mem::replace(&mut self.0, current);
        let current = self.0.as_ref()?;
        let rates = previous.as_ref().and_then(|prev| current.rates(prev));
        Some(Network {
            iface: current.iface.clone(),
            rx: rates.map(|r| r.0),
            tx: rates.map(|r| r.1),
        })
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::time::Duration;

    #[test]
    fn prefer_lowest_metric_up_default_without_double_counting() {
        let routes = "vpn 00000000 0 0001 0 0 1 00000080
                      old 00000000 0 0002 0 0 2 00000000
                      bad 00000000 0 0201 0 0 3 00000000
                      wlan0 00000000 0 0003 0 0 600 00000000
                      eth0 00000000 0 0003 0 0 100 00000000";
        assert_eq!(ipv4(routes), Some("eth0"));
        assert_eq!(ipv6("0 00 0 00 0 ffffffff 0 0 00200200 lo"), None);
        assert_eq!(
            ipv6(
                "0 00 0 00 0 00000abc 0 0 00000003 wlan0
                         0 40 0 00 0 00000003 0 0 00000001 eth1
                         0 00 0 00 0 00000099 0 0 00000001 eth0"
            ),
            Some("eth0")
        );
        assert_eq!(
            bytes("eth01: 555\n eth0: 142 0 0 0 0 0 0 0 700 123", "eth0"),
            Some((142, 700))
        );
        assert_eq!(bytes("eth0: 142 0 0 0", "eth0"), None);
    }

    #[test]
    fn measure_real_interval_and_invalidate_stale_counters() {
        let t = Instant::now();
        let point = |ms, iface: &str, rx, tx| {
            Some(Counters {
                at: t + Duration::from_millis(ms),
                iface: iface.into(),
                rx,
                tx,
            })
        };
        let mut meter = Meter::default();
        assert_eq!(meter.update(point(0, "eth0", 500, 300)).unwrap().rx, None);
        let a = meter.update(point(2500, "eth0", 1000, 500)).unwrap();
        assert_eq!((a.rx, a.tx), (Some(200), Some(80)));
        assert_eq!(meter.update(point(4500, "eth0", 12, 900)).unwrap().tx, None);
        assert_eq!(
            meter.update(point(6500, "vpn", 9999, 8888)).unwrap().rx,
            None
        );
        assert_eq!(
            meter.update(point(10500, "vpn", 19999, 9999)).unwrap().rx,
            None
        );
        assert!(meter.update(None).is_none());
        assert_eq!(
            meter.update(point(12500, "vpn", 29999, 19999)).unwrap().tx,
            None
        );
    }
}
