use std::{
    cell::RefCell,
    collections::{HashMap, VecDeque},
    io::Write,
    time::Instant,
};

#[derive(Default)]
struct Path {
    points: VecDeque<(u64, i32, i32)>,
    last: u64,
}
impl Path {
    fn sample(&mut self, t: u64, x: i32, y: i32) -> Option<String> {
        while self.points.front().is_some_and(|p| t - p.0 > 26) {
            self.points.pop_front();
        }
        if let Some(&(_, a, b)) = self.points.back() {
            if x.abs_diff(a) > 450 || y.abs_diff(b) > 450 {
                self.points.clear();
            }
        }
        self.points.push_back((t, x, y));
        let &(start, a, b) = self.points.front()?;
        let dt = t - start;
        if dt < 5
            || t - self.last < 5
            || (x.abs_diff(a) as f64).hypot(y.abs_diff(b) as f64) < dt as f64 * 0.95
        {
            return None;
        }
        self.last = t;
        let mut path = String::new();
        let mut prev = (t, x, y);
        let mut iter = self.points.iter().rev().skip(1).peekable();
        for i in 1..=14 {
            let age = i as f64 * 1.8;
            if age > dt as f64 {
                break;
            }
            while let Some(&&p) = iter.peek() {
                if (t - p.0) as f64 >= age {
                    break;
                }
                prev = p;
                iter.next();
            }
            let Some(&&p) = iter.peek() else { break };
            let k = (age - (t - prev.0) as f64) / (prev.0 - p.0).max(1) as f64;
            let lerp = |a: i32, b: i32| (a as f64 + (b as f64 - a as f64) * k).round() as i32;
            path.push_str(&format!(" {} {}", lerp(prev.1, p.1), lerp(prev.2, p.2)));
        }
        Some(path)
    }
}
thread_local! {
    static START:Instant=Instant::now();
    static PATHS:RefCell<HashMap<u32,Path>>=RefCell::default();
}
#[unsafe(no_mangle)]
extern "C" fn motion(id: u32, x: i32, y: i32, reset: bool) -> bool {
    let t = START.with(|s| s.elapsed().as_millis() as u64);
    PATHS.with_borrow_mut(|paths| {
        if reset {
            paths.remove(&id);
            return false;
        }
        if let Some(line) = paths.entry(id).or_default().sample(t, x, y) {
            println!("move {id}{line}");
            return true;
        }
        false
    })
}
#[unsafe(no_mangle)]
unsafe extern "C" fn sprite(id: u32, hot_x: i32, hot_y: i32, ptr: *const u8, len: usize) {
    // The Wayland adapter keeps the encoded cursor alive for this call only.
    let bytes = unsafe { std::slice::from_raw_parts(ptr, len) };
    let alphabet = b"ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/";
    let mut out = Vec::with_capacity(len.div_ceil(3) * 4);
    for c in bytes.chunks(3) {
        let v = ((c[0] as usize) << 16)
            | ((c.get(1).copied().unwrap_or(0) as usize) << 8)
            | c.get(2).copied().unwrap_or(0) as usize;
        for i in 0..4 {
            out.push(if i > c.len() {
                b'='
            } else {
                alphabet[(v >> (18 - 6 * i)) & 63]
            });
        }
    }
    let mut stdout = std::io::stdout().lock();
    write!(stdout, "image {id} {hot_x} {hot_y} ").unwrap();
    stdout.write_all(&out).unwrap();
    writeln!(stdout).unwrap();
}
#[cfg(not(test))]
fn main() {
    unsafe extern "C" {
        fn watch(output: *const std::ffi::c_char) -> i32;
    }
    let mut args = std::env::args_os().skip(1);
    let output = match (args.next(), args.next(), args.next()) {
        (None, None, None) => None,
        (Some(mode), Some(name), None) if mode == "--position" && !name.is_empty() => {
            Some(std::ffi::CString::new(name.as_encoded_bytes()).expect("argv contains no NUL"))
        }
        _ => std::process::exit(2),
    };
    // SAFETY: the optional output name stays alive for the full Wayland dispatch loop.
    let name = output.as_ref().map_or(std::ptr::null(), |s| s.as_ptr());
    std::process::exit(unsafe { watch(name) });
}
#[test]
fn speed_and_expiry() {
    let mut p = Path::default();
    for i in 0..40 {
        assert!(p.sample(i, i as i32 / 2, 0).is_none());
    }
    assert!(p.sample(100, 10, 20).is_none());
    assert!(p.sample(110, 40, 30).unwrap().starts_with(" 35 28"));
    assert!(p.sample(111, 48, 30).is_none());
    assert!(p.sample(120, 1500, 30).is_none());
    assert!(p.sample(155, 100, 30).is_none());
}
