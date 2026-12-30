//! SIGINT/SIGTERM прерывают accept, чтобы Core успел снять временные эффекты.
//! Соединение с Wayland закрывается само, но команды композитора переживают Core.
use std::{
    ffi::c_int,
    io,
    os::{fd::AsRawFd, unix::net::UnixListener},
    sync::atomic::{AtomicI32, Ordering},
};

static LISTENER: AtomicI32 = AtomicI32::new(-1);
const SIGINT: c_int = 2;
const SIGTERM: c_int = 15;
const SHUT_RDWR: c_int = 2;

unsafe extern "C" {
    fn signal(sig: c_int, handler: extern "C" fn(c_int)) -> usize;
    fn shutdown(fd: c_int, how: c_int) -> c_int;
}

extern "C" fn stop(_: c_int) {
    let fd = LISTENER.swap(-1, Ordering::Relaxed);
    if fd >= 0 {
        // SAFETY: shutdown допускается в обработчике сигнала. Дескриптор
        // остаётся во владении UnixListener до конца цикла обслуживания.
        unsafe { shutdown(fd, SHUT_RDWR) };
    }
}

pub(super) fn install(listener: &UnixListener) -> io::Result<()> {
    LISTENER.store(listener.as_raw_fd(), Ordering::Relaxed);
    for sig in [SIGINT, SIGTERM] {
        // SAFETY: обработчик имеет C ABI, не вызывает аллокатор и не берёт блокировок.
        if unsafe { signal(sig, stop) } == usize::MAX {
            return Err(io::Error::last_os_error());
        }
    }
    if super::REVISION.is_some() {
        // Umbriel can run outside graphical-session.target. The display connection
        // survives compositor IPC restarts and closes on logout, without polling.
        let display = std::env::var_os("WAYLAND_DISPLAY").ok_or(io::ErrorKind::NotFound)?;
        let runtime = super::absolute("XDG_RUNTIME_DIR").ok_or(io::ErrorKind::NotFound)?;
        let mut socket = std::os::unix::net::UnixStream::connect(runtime.join(display))?;
        std::thread::Builder::new()
            .name("session-end".into())
            .spawn(move || {
                let _ = io::copy(&mut socket, &mut io::sink());
                stop(0);
            })?;
    }
    Ok(())
}

pub(super) fn stopping() -> bool {
    LISTENER.load(Ordering::Relaxed) < 0
}
