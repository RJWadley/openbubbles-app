# gmessages_bridge

A thin Go static library that wraps
[`go.mau.fi/mautrix-gmessages/pkg/libgm`](https://github.com/mautrix/gmessages)
with a small C ABI so the Rust crate (`rust_lib_bluebubbles`) can drive the
Google Messages protocol.

This is **prototype-grade**. It exposes a single global session, JSON-over-C
strings, and blocking poll APIs. It is consumed by `crate::api::rcs` on the
Rust side and surfaced behind the "RCS (Google Messages) Prototype" entry in
the Developer Tools settings panel.

## Build

The crate's `build.rs` invokes `go build -buildmode=c-archive` automatically
during `cargo build`. The Go toolchain must be installed on the build host.

To skip the bridge build (for example, on a CI runner without Go):

```sh
SKIP_GMESSAGES_BRIDGE=1 cargo build
```

For cross-compilation to Android / iOS, the build script honors:

| Env var                   | Purpose                                              |
|---------------------------|------------------------------------------------------|
| `GMESSAGES_BRIDGE_CC`     | Path to NDK clang (e.g. `aarch64-linux-android21-clang`) |
| `GMESSAGES_BRIDGE_GOOS`   | Override `GOOS` (default: inferred from target)      |
| `GMESSAGES_BRIDGE_GOARCH` | Override `GOARCH` (default: inferred from target)    |

## Updating libgm

Bump the `go.mod` dependency, no fork required:

```sh
cd rust/gmessages_bridge
go get -u go.mau.fi/mautrix-gmessages
go mod tidy
```

## Pairing flow

Google killed QR pairing. The only working method is cookie-based Gaia
pairing:

1. Open `https://messages.google.com/web` in a private browser window
2. Sign in with the Google account paired to the phone running Google Messages
3. Open DevTools → Application → Cookies → `messages.google.com`
4. Copy the values of `SID`, `HSID`, `SSID`, `OSID`, `APISID`, `SAPISID`
   (and `__Secure-1PSIDTS` if present) into a single `name=value; name=value`
   string
5. Paste into the RCS debug panel and tap "Pair with Google"
6. The bridge will display an emoji; tap the matching emoji in Google
   Messages on the phone to confirm

## C ABI

All exports return `*C.char` containing JSON. The caller must free returned
strings via `OBFreeString`.

```c
char* OBStartGaiaPairing(char* cookies);
char* OBPollPairingEvent(int timeoutMs);
char* OBPollEvent(int timeoutMs);
char* OBSaveSession(char* path);
char* OBLoadSession(char* path);
char* OBConnect(void);
int   OBHasSession(void);
char* OBLogout(void);
void  OBFreeString(char* p);
```
