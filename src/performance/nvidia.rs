// Optional NVML driver ABI, resolved only on machines with an active NVIDIA GPU.
use std::ffi::{CStr, c_char, c_int, c_void};
use std::ptr;

#[link(name = "dl")]
unsafe extern "C" {
    fn dlopen(name: *const c_char, flags: c_int) -> *mut c_void;
    fn dlsym(lib: *mut c_void, name: *const c_char) -> *mut c_void;
    fn dlclose(lib: *mut c_void) -> c_int;
}

type Device = *mut c_void;
type Lifecycle = unsafe extern "C" fn() -> c_int;
type Lookup = unsafe extern "C" fn(*const c_char, *mut Device) -> c_int;
type Temperature = unsafe extern "C" fn(Device, u32, *mut u32) -> c_int;
type Name = unsafe extern "C" fn(Device, *mut c_char, u32) -> c_int;
type Rates = unsafe extern "C" fn(Device, *mut Utilization) -> c_int;

#[repr(C)]
#[derive(Default)]
struct Utilization {
    gpu: u32,
    memory: u32,
}

type Read = unsafe extern "C" fn(Device, *mut Memory) -> c_int;

// nvmlMemory_v2_t reports driver reservations separately from allocations.
#[repr(C)]
#[derive(Default)]
struct Memory {
    version: u32,
    total: u64,
    reserved: u64,
    free: u64,
    used: u64,
}

pub(super) struct Nvidia {
    library: *mut c_void,
    shutdown: Option<Lifecycle>,
    device: Device,
    read: Option<Read>,
    rates: Option<Rates>,
    temperature: Option<Temperature>,
    pub(super) name: Option<String>,
}

impl Nvidia {
    pub(super) fn open(pci: &CStr) -> Option<Self> {
        // SAFETY: null-terminated names and exact NVML signatures. Keep the
        // library open for every call, including cleanup on partial failure.
        unsafe {
            let library = dlopen(c"libnvidia-ml.so.1".as_ptr(), 2); // RTLD_NOW
            if library.is_null() {
                return None;
            }
            let mut gpu = Self {
                library,
                shutdown: None,
                device: ptr::null_mut(),
                read: None,
                rates: None,
                temperature: None,
                name: None,
            };
            macro_rules! symbol {
                ($name:expr, $ty:ty) => {{
                    let pointer = dlsym(library, $name.as_ptr());
                    (!pointer.is_null()).then(|| std::mem::transmute::<*mut c_void, $ty>(pointer))
                }};
            }
            let init = symbol!(c"nvmlInit_v2", Lifecycle)?;
            let close = symbol!(c"nvmlShutdown", Lifecycle)?;
            let lookup = symbol!(c"nvmlDeviceGetHandleByPciBusId_v2", Lookup)?;
            gpu.read = symbol!(c"nvmlDeviceGetMemoryInfo_v2", Read);
            gpu.rates = symbol!(c"nvmlDeviceGetUtilizationRates", Rates);
            gpu.temperature = symbol!(c"nvmlDeviceGetTemperature", Temperature);
            if init() != 0 {
                return None;
            }
            gpu.shutdown = Some(close);
            if lookup(pci.as_ptr(), &mut gpu.device) != 0 || gpu.device.is_null() {
                return None;
            }
            let mut buffer = [0u8; 128];
            if let Some(get_name) = symbol!(c"nvmlDeviceGetName", Name)
                && get_name(gpu.device, buffer.as_mut_ptr().cast(), buffer.len() as u32) == 0
            {
                gpu.name = CStr::from_bytes_until_nul(&buffer)
                    .ok()
                    .and_then(|s| s.to_str().ok())
                    .map(str::to_owned);
            }
            Some(gpu)
        }
    }

    pub(super) fn utilization(&self) -> Option<u32> {
        let mut rates = Utilization::default();
        // SAFETY: self owns the initialized NVML handle, with writable output.
        (unsafe { self.rates?(self.device, &mut rates) } == 0 && rates.gpu <= 100)
            .then_some(rates.gpu)
    }

    pub(super) fn temperature(&self) -> Option<f64> {
        let mut celsius = 0;
        // SAFETY: device is live, sensor 0 is NVML_TEMPERATURE_GPU.
        (unsafe { self.temperature?(self.device, 0, &mut celsius) } == 0 && celsius <= 150)
            .then_some(f64::from(celsius))
    }

    pub(super) fn memory(&self) -> Option<super::Usage> {
        let mut info = Memory {
            version: (2 << 24) | size_of::<Memory>() as u32,
            ..Memory::default()
        };
        // SAFETY: open obtained the handle; self owns the initialized library.
        if unsafe { self.read?(self.device, &mut info) } != 0 {
            return None;
        }
        super::Usage::new(info.used, info.total)
    }
}

impl Drop for Nvidia {
    fn drop(&mut self) {
        // SAFETY: shutdown once after successful init, then release our dlopen reference.
        unsafe {
            if let Some(close) = self.shutdown {
                close();
            }
            dlclose(self.library);
        }
    }
}
