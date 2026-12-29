//! Windows registry values. A missing value differs from an empty value.
//! The caller owns persistence and the session lock. No command strings enter this module.
use std::{ffi::c_void, ptr};

pub const ABSENT: u32 = u32::MAX;
pub const LIMIT: usize = 1 << 20;
const QUERY: u32 = 1;
const SET: u32 = 2;
const KEY_64: u32 = 0x0100;
const NOT_FOUND: u32 = 2;
const MORE_DATA: u32 = 234;
const INVALID_DATA: u32 = 13;
const REVISION_MISMATCH: u32 = 1306;
type Hkey = *mut c_void;

#[link(name = "advapi32")]
extern "system" {
    fn RegOpenKeyExW(
        root: Hkey,
        path: *const u16,
        options: u32,
        rights: u32,
        result: *mut Hkey,
    ) -> u32;
    fn RegCreateKeyExW(
        root: Hkey,
        path: *const u16,
        reserved: u32,
        class: *mut u16,
        options: u32,
        rights: u32,
        security: *const c_void,
        result: *mut Hkey,
        disposition: *mut u32,
    ) -> u32;
    fn RegQueryValueExW(
        key: Hkey,
        name: *const u16,
        reserved: *mut u32,
        kind: *mut u32,
        buffer: *mut u8,
        size: *mut u32,
    ) -> u32;
    fn RegSetValueExW(
        key: Hkey,
        name: *const u16,
        reserved: u32,
        kind: u32,
        bytes: *const u8,
        size: u32,
    ) -> u32;
    fn RegDeleteValueW(key: Hkey, name: *const u16) -> u32;
    fn RegCloseKey(key: Hkey) -> u32;
}

struct Key(Hkey);
impl Drop for Key {
    fn drop(&mut self) {
        // Only handles returned by successful Open/Create are wrapped.
        unsafe {
            RegCloseKey(self.0);
        }
    }
}

#[derive(Clone, Debug, Eq, PartialEq)]
pub struct Value {
    pub kind: u32,
    pub data: Vec<u8>,
}
impl Value {
    fn missing() -> Self {
        Self {
            kind: ABSENT,
            data: vec![],
        }
    }
    // Existing Windows values may lack terminators. Preserve their exact wire
    // image for comparison, but never emit a new unterminated string.
    pub fn observed(kind: u32, data: Vec<u8>) -> Result<Self, u32> {
        if matches!(kind, 1 | 2 | 7) && data.len().is_multiple_of(2) && data.len() <= LIMIT {
            return Ok(Self { kind, data });
        }
        Self::checked(kind, data)
    }
    pub fn checked(kind: u32, data: Vec<u8>) -> Result<Self, u32> {
        let n = data.len();
        if n > LIMIT {
            return Err(223);
        }
        let valid = match kind {
            ABSENT => n == 0,
            1 | 2 => n >= 2 && n.is_multiple_of(2) && data.ends_with(&[0, 0]),
            3 => true,
            4 => n == 4,
            7 => n >= 4 && n.is_multiple_of(2) && data.ends_with(&[0, 0, 0, 0]),
            11 => n == 8,
            _ => false,
        };
        if !valid {
            return Err(INVALID_DATA);
        }
        Ok(Self { kind, data })
    }
}

pub struct Target {
    root: Hkey,
    path: Vec<u16>,
    name: Vec<u16>,
}
impl Target {
    pub fn new(path: &[u16], name: &[u16]) -> Result<Self, u32> {
        if path.len() < 7
            || path.len() > 16383
            || name.len() > 16383
            || path.contains(&0)
            || name.contains(&0)
        {
            return Err(87);
        }
        let prefix = String::from_utf16(&path[..6])
            .map_err(|_| 87u32)?
            .to_ascii_uppercase();
        let (root, key) = match prefix.as_str() {
            "HKCU:\\" => (-2147483647isize as Hkey, &path[6..]),
            "HKLM:\\" => (-2147483646isize as Hkey, &path[6..]),
            // Only the NumLock setting on the Windows sign-in screen needs HKEY_USERS.
            "HKU:\\."
                if String::from_utf16_lossy(path)
                    .eq_ignore_ascii_case(r"HKU:\.DEFAULT\Control Panel\Keyboard")
                    && String::from_utf16_lossy(name)
                        .eq_ignore_ascii_case("InitialKeyboardIndicators") =>
            {
                (-2147483645isize as Hkey, &path[5..])
            }
            _ => return Err(87),
        };
        if key
            .split(|&v| v == 92)
            .any(|p| p.is_empty() || p == [46] || p == [46, 46])
            || key.contains(&47)
        {
            return Err(87);
        }
        Ok(Self {
            root,
            path: [key, &[0u16]].concat(),
            name: [name, &[0u16]].concat(),
        })
    }
    fn open(&self, write: bool, create: bool) -> Result<Option<Key>, u32> {
        let mut h = ptr::null_mut();
        let rights = QUERY | KEY_64 | if write { SET } else { 0 };
        // UTF-16 arrays own the trailing NUL for the full duration of the API call.
        let rc = unsafe {
            if create {
                RegCreateKeyExW(
                    self.root,
                    self.path.as_ptr(),
                    0,
                    ptr::null_mut(),
                    0,
                    rights,
                    ptr::null(),
                    &mut h,
                    ptr::null_mut(),
                )
            } else {
                RegOpenKeyExW(self.root, self.path.as_ptr(), 0, rights, &mut h)
            }
        };
        match rc {
            0 => Ok(Some(Key(h))),
            NOT_FOUND if !create => Ok(None),
            err => Err(err),
        }
    }
    fn query(&self, key: &Key) -> Result<Value, u32> {
        let mut bytes = vec![0u8; 256];
        for _ in 0..5 {
            let mut size = bytes.len() as u32;
            let mut kind = 0;
            // Windows receives exactly the number of initialized bytes available.
            let rc = unsafe {
                RegQueryValueExW(
                    key.0,
                    self.name.as_ptr(),
                    ptr::null_mut(),
                    &mut kind,
                    bytes.as_mut_ptr(),
                    &mut size,
                )
            };
            match rc {
                NOT_FOUND => return Ok(Value::missing()),
                MORE_DATA if (size as usize) <= LIMIT => bytes.resize(size as usize, 0),
                0 if size as usize <= bytes.len() => {
                    bytes.truncate(size as usize);
                    return Value::observed(kind, bytes);
                }
                0 => return Err(INVALID_DATA),
                e => return Err(e),
            }
        }
        Err(MORE_DATA)
    }
    pub fn read(&self) -> Result<Value, u32> {
        match self.open(false, false)? {
            Some(key) => self.query(&key),
            None => Ok(Value::missing()),
        }
    }
    pub fn apply(&self, expected: &Value, desired: &Value) -> Result<(), u32> {
        let key = match self.open(true, false)? {
            Some(h) => h,
            None if expected.kind != ABSENT => return Err(REVISION_MISMATCH),
            None if desired.kind == ABSENT => return Ok(()),
            None => self.open(true, true)?.ok_or(NOT_FOUND)?,
        };
        // Recheck on the same handle. The Windows registry has no atomic compare-and-swap.
        let current = self.query(&key)?;
        if !should_write(&current, expected, desired)? {
            return Ok(());
        }
        let rc = unsafe {
            if desired.kind == ABSENT {
                RegDeleteValueW(key.0, self.name.as_ptr())
            } else {
                RegSetValueExW(
                    key.0,
                    self.name.as_ptr(),
                    0,
                    desired.kind,
                    desired.data.as_ptr(),
                    desired.data.len() as u32,
                )
            }
        };
        if rc != 0 {
            return Err(rc);
        }
        if self.query(&key)? != *desired {
            return Err(29);
        }
        Ok(())
    }
}
fn should_write(current: &Value, expected: &Value, desired: &Value) -> Result<bool, u32> {
    if current != expected {
        return Err(REVISION_MISMATCH);
    }
    Ok(current != desired)
}
#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn only_known_hives_and_relative_paths() {
        for p in ["HKCU:\\Software\\TGF", "hklm:\\System\\CurrentControlSet"] {
            assert!(Target::new(&p.encode_utf16().collect::<Vec<_>>(), &[]).is_ok())
        }
        for p in [
            "HKU:\\x",
            "HKCU:\\",
            "HKCU:\\..\\x",
            "HKCU:\\x\0z",
            "HKCU:\\x\\\\y",
            "HKCU:\\x/y",
        ] {
            assert!(Target::new(&p.encode_utf16().collect::<Vec<_>>(), &[]).is_err())
        }
    }
    #[test]
    fn only_default_keyboard_indicator_is_accessible_under_users() {
        let path: Vec<u16> = r"HKU:\.DEFAULT\Control Panel\Keyboard"
            .encode_utf16()
            .collect();
        let name: Vec<u16> = "InitialKeyboardIndicators".encode_utf16().collect();
        let target = Target::new(&path, &name).unwrap();
        assert_eq!(target.path[0], b'.' as u16);
        assert!(Target::new(&path, &[]).is_err());
        let other: Vec<u16> = r"HKU:\.DEFAULT\Control Panel\Mouse"
            .encode_utf16()
            .collect();
        assert!(Target::new(&other, &name).is_err());
    }
    #[test]
    fn wire_types_are_bounded() {
        for (k, size) in [(1, 2), (2, 2), (3, 0), (4, 4), (7, 4), (11, 8), (ABSENT, 0)] {
            assert!(Value::checked(k, vec![0; size]).is_ok());
        }
        for (k, size) in [
            (1, 3),
            (7, 2),
            (7, 5),
            (11, 4),
            (4, 8),
            (ABSENT, 1),
            (3, LIMIT + 1),
            (9, 2),
        ] {
            assert!(Value::checked(k, vec![0; size]).is_err());
        }
        assert!(Value::checked(1, vec![1, 0]).is_err());
    }
    #[test]
    fn unpadded_existing_strings_are_readable_but_never_generated() {
        for kind in [1, 2, 7] {
            let raw = vec![65, 0];
            assert_eq!(Value::observed(kind, raw.clone()).unwrap().data, raw);
            assert!(Value::checked(kind, raw).is_err());
            assert!(Value::observed(kind, vec![65]).is_err());
        }
    }
    #[test]
    fn drift_cannot_be_overwritten() {
        let a = Value::missing();
        let b = Value::checked(3, vec![]).unwrap();
        assert_eq!(should_write(&a, &a, &b), Ok(true));
        assert_eq!(should_write(&a, &b, &a), Err(REVISION_MISMATCH));
        assert_eq!(should_write(&b, &b, &b), Ok(false));
    }
}
