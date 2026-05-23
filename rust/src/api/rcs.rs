// Bridge to the gmessages_bridge static library (go.mau.fi/mautrix-gmessages wrapper).
// Exposes a minimal async surface to Dart for the RCS debug panel.

use std::ffi::{CStr, CString};
use std::os::raw::{c_char, c_int};
use std::path::PathBuf;

use anyhow::{anyhow, Result};
use serde::{Deserialize, Serialize};
use tokio::task;

use crate::frb_generated::StreamSink;

unsafe extern "C" {
    fn OBStartGaiaPairing(cookies: *const c_char) -> *mut c_char;
    fn OBPollPairingEvent(timeout_ms: c_int) -> *mut c_char;
    fn OBPollEvent(timeout_ms: c_int) -> *mut c_char;
    fn OBSaveSession(path: *const c_char) -> *mut c_char;
    fn OBLoadSession(path: *const c_char) -> *mut c_char;
    fn OBConnect() -> *mut c_char;
    fn OBHasSession() -> c_int;
    fn OBLogout() -> *mut c_char;
    fn OBFreeString(p: *mut c_char);
}

fn take_c_string(ptr: *mut c_char) -> String {
    if ptr.is_null() {
        return String::new();
    }
    let s = unsafe { CStr::from_ptr(ptr).to_string_lossy().into_owned() };
    unsafe { OBFreeString(ptr) };
    s
}

fn check_ok(raw: String) -> Result<serde_json::Value> {
    let v: serde_json::Value = serde_json::from_str(&raw)
        .map_err(|e| anyhow!("bridge returned non-JSON ({}): {}", e, raw))?;
    if let Some(err) = v.get("error").and_then(|e| e.as_str()) {
        return Err(anyhow!("{}", err));
    }
    Ok(v)
}

fn session_path(state_path: &str) -> PathBuf {
    PathBuf::from(state_path).join("rcs_session.json")
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub enum RcsPairingEvent {
    Emoji(String),
    Success,
    Error(String),
    Timeout,
    None,
}

/// Flat event shape we forward to the Dart debug screen. `raw_json` carries
/// the full JSON for events we haven't structured yet so the UI can show
/// something useful for unknown kinds.
#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct RcsEvent {
    pub kind: String,
    pub conversation_id: Option<String>,
    pub participant_id: Option<String>,
    pub message_id: Option<String>,
    pub timestamp: Option<i64>,
    pub text: Option<String>,
    pub error: Option<String>,
    pub raw_json: String,
}

impl RcsEvent {
    fn from_value(v: serde_json::Value) -> Self {
        let raw_json = serde_json::to_string(&v).unwrap_or_default();
        let get_str = |k: &str| v.get(k).and_then(|x| x.as_str()).map(|s| s.to_string());
        let get_i64 = |k: &str| v.get(k).and_then(|x| x.as_i64());
        Self {
            kind: get_str("kind").unwrap_or_else(|| "unknown".to_string()),
            conversation_id: get_str("conversation_id"),
            participant_id: get_str("participant_id"),
            message_id: get_str("message_id"),
            timestamp: get_i64("timestamp"),
            text: get_str("text"),
            error: get_str("error"),
            raw_json,
        }
    }
}

pub async fn rcs_start_gaia_pairing(cookies: String) -> Result<()> {
    task::spawn_blocking(move || {
        let c = CString::new(cookies)?;
        let raw = unsafe { OBStartGaiaPairing(c.as_ptr()) };
        check_ok(take_c_string(raw)).map(|_| ())
    })
    .await?
}

pub async fn rcs_poll_pairing_event(timeout_ms: i32) -> RcsPairingEvent {
    let res: Result<RcsPairingEvent> = task::spawn_blocking(move || {
        let raw = unsafe { OBPollPairingEvent(timeout_ms as c_int) };
        let s = take_c_string(raw);
        let v: serde_json::Value = serde_json::from_str(&s).unwrap_or(serde_json::Value::Null);
        Ok(match v.get("type").and_then(|x| x.as_str()) {
            Some("emoji") => RcsPairingEvent::Emoji(
                v.get("emoji").and_then(|x| x.as_str()).unwrap_or("").to_string(),
            ),
            Some("success") => RcsPairingEvent::Success,
            Some("error") => RcsPairingEvent::Error(
                v.get("error").and_then(|x| x.as_str()).unwrap_or("").to_string(),
            ),
            Some("timeout") => RcsPairingEvent::Timeout,
            _ => RcsPairingEvent::None,
        })
    })
    .await
    .unwrap_or(Ok(RcsPairingEvent::None));
    res.unwrap_or(RcsPairingEvent::None)
}

pub async fn rcs_save_session(state_path: String) -> Result<()> {
    task::spawn_blocking(move || {
        let p = CString::new(session_path(&state_path).to_string_lossy().into_owned())?;
        let raw = unsafe { OBSaveSession(p.as_ptr()) };
        check_ok(take_c_string(raw)).map(|_| ())
    })
    .await?
}

/// Returns true if a saved session was loaded, false if no session file existed.
pub async fn rcs_load_session(state_path: String) -> Result<bool> {
    task::spawn_blocking(move || {
        let p = CString::new(session_path(&state_path).to_string_lossy().into_owned())?;
        let raw = unsafe { OBLoadSession(p.as_ptr()) };
        let v = check_ok(take_c_string(raw))?;
        Ok(v.get("loaded").and_then(|x| x.as_bool()).unwrap_or(false))
    })
    .await?
}

pub async fn rcs_connect() -> Result<()> {
    task::spawn_blocking(move || {
        let raw = unsafe { OBConnect() };
        check_ok(take_c_string(raw)).map(|_| ())
    })
    .await?
}

pub async fn rcs_has_session() -> bool {
    task::spawn_blocking(|| unsafe { OBHasSession() != 0 })
        .await
        .unwrap_or(false)
}

pub async fn rcs_logout() -> Result<()> {
    task::spawn_blocking(|| {
        let raw = unsafe { OBLogout() };
        check_ok(take_c_string(raw)).map(|_| ())
    })
    .await?
}

/// Streams events from libgm to Dart until the sink closes or the bridge clears.
/// Each iteration calls into the Go side with a 1s timeout; "timeout" / "none"
/// events are filtered out before forwarding.
pub async fn rcs_event_stream(sink: StreamSink<RcsEvent>) {
    loop {
        let raw_string = task::spawn_blocking(|| {
            let raw = unsafe { OBPollEvent(1000) };
            take_c_string(raw)
        })
        .await
        .unwrap_or_default();

        let v: serde_json::Value = match serde_json::from_str(&raw_string) {
            Ok(v) => v,
            Err(_) => continue,
        };

        let kind = v.get("kind").and_then(|x| x.as_str()).unwrap_or("");
        if kind == "timeout" || kind == "none" || kind.is_empty() {
            continue;
        }

        if sink.add(RcsEvent::from_value(v)).is_err() {
            // sink closed; stop polling
            break;
        }
    }
}
