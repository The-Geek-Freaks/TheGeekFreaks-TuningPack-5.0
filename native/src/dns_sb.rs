//! Windows 10's Schannel cannot negotiate the DNS.SB endpoint's TLS 1.3.
//! Keep certificate validation in Windows. The client can contact only DNS.SB.
use std::sync::Arc;
use std::time::Duration;
use ureq::tls::{RootCerts, TlsConfig, TlsProvider};

// The five public A questions from Get-TGFDnsDomains, encoded as DNS wire messages.
// No URL, headers, application data or executable path are supplied by the caller.
const QUERIES: [&str; 5] = [
    "AAABAAABAAAAAAAAB2V4YW1wbGUDY29tAAABAAE", // example.com
    "AAABAAABAAAAAAAAB2V4YW1wbGUDbmV0AAABAAE", // example.net
    "AAABAAABAAAAAAAAB2V4YW1wbGUDb3JnAAABAAE", // example.org
    "AAABAAABAAAAAAAACmNsb3VkZmxhcmUDY29tAAABAAE", // cloudflare.com
    "AAABAAABAAAAAAAACXdpa2lwZWRpYQNvcmcAAAEAAQ", // wikipedia.org
];

fn endpoint(index: u32) -> Result<String, u32> {
    let query = QUERIES.get(index as usize).ok_or(87u32)?;
    Ok(format!("https://doh.dns.sb/dns-query?dns={query}"))
}

fn query(index: u32, timeout_ms: u32) -> Result<Vec<u8>, u32> {
    let url = endpoint(index)?;
    if !(500..=10_000).contains(&timeout_ms) {
        return Err(87);
    }
    let tls = TlsConfig::builder()
        .provider(TlsProvider::Rustls)
        .root_certs(RootCerts::PlatformVerifier)
        .unversioned_rustls_crypto_provider(Arc::new(rustls::crypto::ring::default_provider()))
        .build();
    // One new connection per question. The caller rejects non-direct proxy settings.
    let agent = ureq::Agent::config_builder()
        .tls_config(tls)
        .proxy(None)
        .https_only(true)
        .max_redirects(0)
        .timeout_global(Some(Duration::from_millis(timeout_ms.into())))
        .build()
        .new_agent();
    let mut response = agent
        .get(&url)
        .header("Accept", "application/dns-message")
        .header("Cache-Control", "no-store")
        .call()
        .map_err(|err| match err {
            ureq::Error::Timeout(_) => 12002u32,
            ureq::Error::StatusCode(_) => 12152,
            _ => 12030,
        })?;
    let mime = response
        .headers()
        .get("content-type")
        .and_then(|v| v.to_str().ok())
        .and_then(|v| v.split(';').next())
        .unwrap_or_default();
    if response.status() != 200 || !mime.trim().eq_ignore_ascii_case("application/dns-message") {
        return Err(12152);
    }
    response
        .body_mut()
        .with_config()
        .limit(4096)
        .read_to_vec()
        .map_err(|_| 13u32)
}

/// # Safety
/// Caller provides a writable 4096-byte buffer, and a distinct writable count.
/// The caller validates the DNS question, response code, type and answer.
#[no_mangle]
pub unsafe extern "system" fn tgf_dns_sb(
    index: u32,
    timeout_ms: u32,
    out: *mut u8,
    capacity: u32,
    count: *mut u32,
) -> u32 {
    super::status(|| {
        if out.is_null() || capacity != 4096 || count.is_null() {
            return Err(87);
        }
        unsafe { *count = 0 };
        let bytes = query(index, timeout_ms)?;
        if !(12..=4096).contains(&bytes.len()) {
            return Err(13);
        }
        unsafe {
            std::ptr::copy_nonoverlapping(bytes.as_ptr(), out, bytes.len());
            *count = bytes.len() as u32;
        }
        Ok(())
    })
}

#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn bounded_questions_and_deadline() {
        for i in 0..5 {
            assert!(endpoint(i)
                .unwrap()
                .starts_with("https://doh.dns.sb/dns-query?dns="));
        }
        assert_eq!(query(5, 4000), Err(87));
        assert_eq!(query(0, 0), Err(87));
        let mut bytes = [0; 4096];
        let mut n = 1;
        assert_eq!(
            unsafe { tgf_dns_sb(8, 4000, bytes.as_mut_ptr(), 4096, &mut n) },
            87
        );
        assert_eq!(n, 0);
        assert_eq!(
            unsafe { tgf_dns_sb(0, 4000, bytes.as_mut_ptr(), 1, &mut n) },
            87
        );
    }
}
