//! Linux ancillary descriptors for Wayland. All raw calls stay in this module.
use crate::i18n as tr;
use std::{
    collections::VecDeque,
    ffi::{CStr, c_char, c_int, c_void},
    fs::File,
    io::{self, Read, Write},
    os::{
        fd::{AsRawFd, FromRawFd, OwnedFd, RawFd},
        unix::net::UnixStream,
    },
};

#[repr(C)]
struct IoVec {
    base: *mut c_void,
    size: usize,
}
#[repr(C)]
struct Message {
    addr: *mut c_void,
    addr_len: u32,
    data: *mut IoVec,
    count: usize,
    control: *mut Control,
    size: usize,
    flags: c_int,
}
#[repr(C)]
struct Control {
    len: usize,
    level: c_int,
    kind: c_int,
    descriptors: [RawFd; 32],
}
const HEADER: usize = std::mem::offset_of!(Control, descriptors);

#[repr(C)]
pub(super) struct Poll {
    fd: RawFd,
    events: i16,
    result: i16,
}
impl Poll {
    pub fn new(fd: RawFd, write: bool) -> Self {
        Self {
            fd,
            events: if write { 4 } else { 1 },
            result: 0,
        }
    }
    pub fn ready(&self) -> bool {
        self.result != 0
    }
}
unsafe extern "C" {
    fn memfd_create(name: *const c_char, flags: u32) -> c_int;
    fn recvmsg(fd: c_int, data: *mut Message, flags: c_int) -> isize;
    fn sendmsg(fd: c_int, data: *const Message, flags: c_int) -> isize;
    fn poll(data: *mut Poll, count: usize, timeout: c_int) -> c_int;
    fn fcntl(fd: c_int, op: c_int, ...) -> c_int;
}

pub(crate) fn memory_file(name: &CStr) -> io::Result<File> {
    // SAFETY: имя с NUL, MFD_CLOEXEC. Только File владеет новым fd.
    let fd = unsafe { memfd_create(name.as_ptr(), 1) };
    if fd < 0 {
        return Err(io::Error::last_os_error());
    }
    Ok(unsafe { File::from_raw_fd(fd) })
}

pub(super) fn wait(events: &mut [Poll], timeout: c_int) -> io::Result<()> {
    // SAFETY: Poll matches pollfd, writable for events.len() records.
    let rc = unsafe { poll(events.as_mut_ptr(), events.len(), timeout) };
    if rc < 0 {
        Err(io::Error::last_os_error())
    } else {
        Ok(())
    }
}

pub(super) fn nonblocking(fd: &OwnedFd) -> io::Result<()> {
    // SAFETY: the live fd is borrowed during F_GETFL / F_SETFL.
    let fd = fd.as_raw_fd();
    let flags = unsafe { fcntl(fd, 3) };
    if flags < 0 || unsafe { fcntl(fd, 4, flags | 0o4000) } < 0 {
        return Err(io::Error::last_os_error());
    }
    Ok(())
}

pub(super) fn send(socket: &mut UnixStream, bytes: &[u8], fd: RawFd) -> io::Result<()> {
    let mut control = Control {
        len: HEADER + 4,
        level: 1,
        kind: 1,
        descriptors: [-1; 32],
    };
    control.descriptors[0] = fd;
    let mut data = IoVec {
        base: bytes.as_ptr().cast_mut().cast(),
        size: bytes.len(),
    };
    let msg = Message {
        addr: std::ptr::null_mut(),
        addr_len: 0,
        data: &mut data,
        count: 1,
        control: &mut control,
        size: (HEADER + 4).next_multiple_of(size_of::<usize>()),
        flags: 0,
    };
    // SAFETY: sendmsg only reads our iovec and the single SCM_RIGHTS descriptor.
    let n = unsafe { sendmsg(socket.as_raw_fd(), &msg, 0x4000) };
    if n <= 0 {
        return Err(io::Error::last_os_error());
    }
    socket.write_all(&bytes[n as usize..])
}

pub(super) fn receive(
    socket: &UnixStream,
    bytes: &mut [u8],
    fds: &mut VecDeque<OwnedFd>,
) -> io::Result<usize> {
    let mut control = Control {
        len: 0,
        level: 0,
        kind: 0,
        descriptors: [-1; 32],
    };
    let mut data = IoVec {
        base: bytes.as_mut_ptr().cast(),
        size: bytes.len(),
    };
    let mut msg = Message {
        addr: std::ptr::null_mut(),
        addr_len: 0,
        data: &mut data,
        count: 1,
        control: &mut control,
        size: size_of::<Control>(),
        flags: 0,
    };
    // SAFETY: pointers and lengths describe exclusively borrowed writable storage.
    let n = unsafe { recvmsg(socket.as_raw_fd(), &mut msg, 0x40000000) };
    if n < 0 {
        return Err(io::Error::last_os_error());
    }
    if msg.size >= HEADER && control.level == 1 && control.kind == 1 {
        let count = control.len.saturating_sub(HEADER) / 4;
        for fd in control
            .descriptors
            .into_iter()
            .take(count)
            .filter(|fd| *fd >= 0)
        {
            // SAFETY: the kernel installed a separate descriptor for each SCM_RIGHTS entry.
            fds.push_back(unsafe { OwnedFd::from_raw_fd(fd) });
        }
    }
    if msg.flags & 8 != 0 || fds.len() > 64 {
        return Err(io::Error::other("Wayland descriptor overflow"));
    }
    Ok(n as usize)
}

use crate::config::{Error, Result};
use std::{env, path::PathBuf};
fn invalid() -> Error {
    Error::new("wayland_protocol", tr::WAYLAND_INVALID_MESSAGE)
}
pub(crate) fn connect() -> Result<UnixStream> {
    let display = env::var_os("WAYLAND_DISPLAY")
        .map(PathBuf::from)
        .ok_or_else(|| Error::new("no_wayland", tr::WAYLAND_SESSION_MISSING))?;
    let path = if display.is_absolute() {
        display
    } else {
        crate::config::absolute("XDG_RUNTIME_DIR")
            .ok_or_else(invalid)?
            .join(display)
    };
    Ok(UnixStream::connect(path)?)
}
pub(crate) fn word(bytes: &[u8]) -> Result<u32> {
    Ok(u32::from_ne_bytes(
        bytes.get(..4).ok_or_else(invalid)?.try_into().unwrap(),
    ))
}

// Только для протоколов без входящих файловых дескрипторов.
pub(crate) fn event(conn: &mut UnixStream) -> Result<(u32, u32, Vec<u8>)> {
    let mut header = [0; 8];
    conn.read_exact(&mut header)?;
    let id = word(&header)?;
    let code = word(&header[4..])?;
    let len = (code >> 16) as usize;
    if len < 8 || len % 4 != 0 || (id == 1 && code & 65535 == 0) {
        return Err(invalid());
    }
    let mut body = vec![0; len - 8];
    conn.read_exact(&mut body)?;
    Ok((id, code & 65535, body))
}
pub(crate) fn string(bytes: &[u8]) -> Result<&str> {
    let len = word(bytes)? as usize;
    let data = bytes
        .get(4..4 + len)
        .and_then(|b| b.strip_suffix(&[0]))
        .ok_or_else(invalid)?;
    std::str::from_utf8(data).map_err(|_| invalid())
}
pub(crate) fn packet(id: u32, op: u32, first: &[u32], text: Option<&str>, last: &[u32]) -> Vec<u8> {
    let mut bytes = Vec::new();
    for x in [id, op].iter().chain(first) {
        bytes.extend(x.to_ne_bytes());
    }
    if let Some(s) = text {
        bytes.extend(((s.len() + 1) as u32).to_ne_bytes());
        bytes.extend(s.as_bytes());
        bytes.resize((bytes.len() + 1).next_multiple_of(4), 0);
    }
    for x in last {
        bytes.extend(x.to_ne_bytes());
    }
    let code = (bytes.len() as u32) << 16 | op;
    bytes[4..8].copy_from_slice(&code.to_ne_bytes());
    bytes
}
