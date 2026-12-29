//! Stable x64 ABI used by the installed WPF program and Windows PowerShell 5.1.
//! No Rust-owned memory crosses the boundary. All lengths are element counts.
#![deny(unsafe_op_in_unsafe_fn)]
mod dns_sb;
mod metrics;
mod registry;
mod statistics;

use registry::{Target, Value, LIMIT};
use std::panic::{catch_unwind, UnwindSafe};

fn status(action: impl FnOnce() -> Result<(), u32> + UnwindSafe) -> u32 {
    match catch_unwind(action) {
        Ok(Ok(())) => 0,
        Ok(Err(code)) if code != 0 => code,
        _ => 31,
    }
}
#[no_mangle]
pub extern "system" fn tgf_abi() -> u32 {
    0x0005_0001
}

/// # Safety
/// Caller provides a non-null writable buffer with at least ten u64 slots.
#[no_mangle]
pub unsafe extern "system" fn tgf_metrics(out: *mut u64, count: u32) -> u32 {
    status(|| {
        if out.is_null() || count != 10 {
            return Err(87);
        }
        let values = metrics::snapshot()?;
        unsafe {
            std::ptr::copy_nonoverlapping(values.as_ptr(), out, 10);
        }
        Ok(())
    })
}

unsafe fn input<'a, T>(ptr: *const T, n: u32, max: usize) -> Result<&'a [T], u32> {
    if n == 0 {
        return Ok(&[]);
    }
    if ptr.is_null() || n as usize > max {
        return Err(87);
    }
    Ok(unsafe { std::slice::from_raw_parts(ptr, n as usize) })
}

/// # Safety
/// Paths and names are pinned UTF-16 buffers. Data and both scalar outputs
/// must be valid and disjoint. Callers retry 234 using the returned byte count.
#[no_mangle]
pub unsafe extern "system" fn tgf_read(
    path: *const u16,
    path_len: u32,
    name: *const u16,
    name_len: u32,
    data: *mut u8,
    capacity: u32,
    kind: *mut u32,
    length: *mut u32,
) -> u32 {
    status(|| {
        if kind.is_null() || length.is_null() || data.is_null() || capacity as usize > LIMIT {
            return Err(87);
        }
        let target =
            unsafe { Target::new(input(path, path_len, 16383)?, input(name, name_len, 16383)?)? };
        let value = target.read()?;
        unsafe {
            *length = value.data.len() as u32;
            *kind = value.kind;
        }
        if value.data.len() > capacity as usize {
            return Err(234);
        }
        unsafe {
            std::ptr::copy_nonoverlapping(value.data.as_ptr(), data, value.data.len());
        }
        Ok(())
    })
}

/// # Safety
/// Each pointer describes a readable buffer for the supplied length and call
/// duration. The expected value and desired value include the Windows type.
#[no_mangle]
pub unsafe extern "system" fn tgf_apply(
    path: *const u16,
    path_len: u32,
    name: *const u16,
    name_len: u32,
    old_kind: u32,
    old_data: *const u8,
    old_len: u32,
    kind: u32,
    data: *const u8,
    len: u32,
) -> u32 {
    status(|| {
        let target =
            unsafe { Target::new(input(path, path_len, 16383)?, input(name, name_len, 16383)?)? };
        let old = Value::observed(
            old_kind,
            unsafe { input(old_data, old_len, LIMIT)? }.to_vec(),
        )?;
        let new = Value::checked(kind, unsafe { input(data, len, LIMIT)? }.to_vec())?;
        target.apply(&old, &new)
    })
}

/// # Safety
/// Caller provides a pinned, non-overlapping input and output buffer. The
/// output is always 104 doubles, including up to 90 time-weighted bins.
#[no_mangle]
pub unsafe extern "system" fn tgf_frame_series(
    samples: *const f64,
    n: u32,
    out: *mut f64,
    slots: u32,
) -> u32 {
    status(|| {
        if slots != 104 || out.is_null() {
            return Err(87);
        }
        let samples = unsafe { input(samples, n, 500_000)? };
        let values = statistics::series(samples)?;
        unsafe {
            std::ptr::copy_nonoverlapping(values.as_ptr(), out, 104);
        }
        Ok(())
    })
}

#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn invalid_buffers_fail_without_native_access() {
        unsafe {
            assert_eq!(tgf_metrics(std::ptr::null_mut(), 10), 87);
            assert!(input::<u8>(std::ptr::null(), 1, 1).is_err());
            assert!(input::<u8>(std::ptr::null(), 0, 1).unwrap().is_empty());
            assert!(input::<u8>([0].as_ptr(), 2, 1).is_err());
        }
    }
    #[test]
    fn runtime_errors_do_not_cross_ffi() {
        assert_eq!(status(|| Err(5)), 5);
        assert_eq!(status(|| Err(0)), 31);
        assert_eq!(status(|| panic!("fixture")), 31);
    }
    #[test]
    fn operating_system_metrics_are_available() {
        let mut sample = [0; 10];
        assert_eq!(unsafe { tgf_metrics(sample.as_mut_ptr(), 10) }, 0);
        assert!(sample[1] >= sample[0]);
        assert!(sample[3] > 0 && sample[3] != u64::MAX && sample[3] >= sample[4]);
        assert!(sample[5] > 0 && sample[8] > 0);
    }
}
