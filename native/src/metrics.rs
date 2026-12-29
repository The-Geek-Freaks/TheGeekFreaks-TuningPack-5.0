//! Read-only Windows metrics. CPU counters use FILETIME units of 100 ns.
//! Kernel time includes idle time. Disk free is space available to this user.

const UNKNOWN: u64 = u64::MAX;

#[repr(C)]
#[derive(Clone, Copy, Default)]
struct FileTime {
    low: u32,
    high: u32,
}

impl FileTime {
    fn ticks(self) -> u64 {
        (u64::from(self.high) << 32) | u64::from(self.low)
    }
}

#[repr(C)]
#[derive(Default)]
struct MemoryStatus {
    length: u32,
    load: u32,
    total_physical: u64,
    available_physical: u64,
    total_page_file: u64,
    available_page_file: u64,
    total_virtual: u64,
    available_virtual: u64,
    available_extended_virtual: u64,
}

#[repr(C)]
#[derive(Default)]
struct PowerStatus {
    ac_line_status: u8,
    battery_flag: u8,
    battery_percent: u8,
    system_status_flag: u8,
    battery_life_time: u32,
    battery_full_life_time: u32,
}

fn battery_percent(status: &PowerStatus) -> u64 {
    // 0xff and a no-battery flag are documented sentinel values.
    if status.battery_flag == 255 || status.battery_flag & 128 != 0 || status.battery_percent > 100
    {
        UNKNOWN
    } else {
        u64::from(status.battery_percent)
    }
}

#[cfg(windows)]
#[link(name = "kernel32")]
extern "system" {
    fn GetSystemTimes(idle: *mut FileTime, kernel: *mut FileTime, user: *mut FileTime) -> i32;
    fn GlobalMemoryStatusEx(status: *mut MemoryStatus) -> i32;
    fn GetTickCount64() -> u64;
    fn GetWindowsDirectoryW(buffer: *mut u16, size: u32) -> u32;
    fn GetVolumePathNameW(path: *const u16, volume: *mut u16, size: u32) -> i32;
    fn GetDiskFreeSpaceExW(
        path: *const u16,
        available: *mut u64,
        total: *mut u64,
        free: *mut u64,
    ) -> i32;
    fn GetActiveProcessorCount(group: u16) -> u32;
    fn GetSystemPowerStatus(status: *mut PowerStatus) -> i32;
    fn GetLastError() -> u32;
}

/// Layout: idle, kernel including idle, user, total RAM bytes, available RAM
/// bytes, uptime milliseconds, caller-available system-volume bytes, total
/// system-volume bytes, active logical processors, battery percent.
/// Optional values are `u64::MAX` if their Windows query fails. Failure to
/// read the CPU counters returns the Windows error code, or 31 if absent.
#[cfg(windows)]
pub fn snapshot() -> Result<[u64; 10], u32> {
    let (mut idle, mut kernel, mut user) = (
        FileTime::default(),
        FileTime::default(),
        FileTime::default(),
    );
    // Windows APIs are supplied with valid buffers of the documented size.
    unsafe {
        if GetSystemTimes(&mut idle, &mut kernel, &mut user) == 0 {
            let error = GetLastError();
            return Err(if error == 0 { 31 } else { error });
        }
        let mut result = [UNKNOWN; 10];
        result[0] = idle.ticks();
        result[1] = kernel.ticks();
        result[2] = user.ticks();
        let mut memory = MemoryStatus {
            length: std::mem::size_of::<MemoryStatus>() as u32,
            ..Default::default()
        };
        if GlobalMemoryStatusEx(&mut memory) != 0 {
            result[3] = memory.total_physical;
            result[4] = memory.available_physical;
        }
        result[5] = GetTickCount64();
        let mut windows_dir = [0u16; 32768];
        let count = GetWindowsDirectoryW(windows_dir.as_mut_ptr(), windows_dir.len() as u32);
        if count > 0 && (count as usize) < windows_dir.len() {
            let mut volume = [0u16; 32768];
            if GetVolumePathNameW(
                windows_dir.as_ptr(),
                volume.as_mut_ptr(),
                volume.len() as u32,
            ) != 0
            {
                let (mut available, mut total, mut free) = (0u64, 0u64, 0u64);
                if GetDiskFreeSpaceExW(volume.as_ptr(), &mut available, &mut total, &mut free) != 0
                {
                    result[6] = available;
                    result[7] = total;
                }
            }
        }
        // ALL_PROCESSOR_GROUPS, so machines with more than 64 CPUs are covered.
        let processors = GetActiveProcessorCount(0xffff);
        if processors != 0 {
            result[8] = u64::from(processors);
        }
        let mut power = PowerStatus::default();
        if GetSystemPowerStatus(&mut power) != 0 {
            result[9] = battery_percent(&power);
        }
        Ok(result)
    }
}

#[cfg(not(windows))]
pub fn snapshot() -> Result<[u64; 10], u32> {
    Err(50)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn filetime_keeps_all_64_bits() {
        assert_eq!(
            FileTime {
                low: 0xabcdef01,
                high: 0x12345678
            }
            .ticks(),
            0x12345678abcdef01
        );
        assert_eq!(FileTime::default().ticks(), 0);
    }

    #[test]
    fn battery_sentinels_are_not_zero_percent() {
        let mut status = PowerStatus {
            battery_flag: 0,
            battery_percent: 0,
            ..Default::default()
        };
        assert_eq!(battery_percent(&status), 0);
        status.battery_percent = 100;
        assert_eq!(battery_percent(&status), 100);
        status.battery_percent = 255;
        assert_eq!(battery_percent(&status), UNKNOWN);
        status.battery_percent = 50;
        status.battery_flag = 128;
        assert_eq!(battery_percent(&status), UNKNOWN);
        status.battery_flag = 255;
        assert_eq!(battery_percent(&status), UNKNOWN);
    }

    #[test]
    fn native_layouts_match_win32_contract() {
        assert_eq!(std::mem::size_of::<FileTime>(), 8);
        assert_eq!(std::mem::size_of::<MemoryStatus>(), 64);
        assert_eq!(std::mem::size_of::<PowerStatus>(), 12);
    }
}
