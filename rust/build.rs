use std::env;
use std::path::PathBuf;
use std::process::Command;

fn main() -> std::io::Result<()> {
    // Existing protobuf compilation for mac_hw_info.
    let mut prost_build = prost_build::Config::new();
    prost_build.protoc_arg("--experimental_allow_proto3_optional");
    prost_build.compile_protos(&["src/mac_hw_info.proto"], &["src/"])?;

    // Build the gmessages_bridge Go static library and link it into the crate.
    // Set SKIP_GMESSAGES_BRIDGE=1 to stub it out (e.g. when bisecting build issues
    // or building in an environment without Go installed).
    if env::var("SKIP_GMESSAGES_BRIDGE").is_ok() {
        println!("cargo:warning=SKIP_GMESSAGES_BRIDGE set; gmessages_bridge will not be built or linked");
        return Ok(());
    }
    build_gmessages_bridge()?;
    Ok(())
}

fn build_gmessages_bridge() -> std::io::Result<()> {
    let manifest_dir = PathBuf::from(env::var("CARGO_MANIFEST_DIR").unwrap());
    let bridge_dir = manifest_dir.join("gmessages_bridge");
    let out_dir = PathBuf::from(env::var("OUT_DIR").unwrap());
    let target = env::var("TARGET").unwrap_or_default();
    let is_android = target.contains("android");
    let output_path = if is_android {
        android_artifact_dir(&out_dir).join("libgmessages_bridge.so")
    } else {
        out_dir.join("libgmessages_bridge.a")
    };

    // Re-run if any Go source changes.
    println!("cargo:rerun-if-changed={}", bridge_dir.display());
    println!("cargo:rerun-if-env-changed=SKIP_GMESSAGES_BRIDGE");
    println!("cargo:rerun-if-env-changed=GMESSAGES_BRIDGE_CC");
    println!("cargo:rerun-if-env-changed=GMESSAGES_BRIDGE_GOOS");
    println!("cargo:rerun-if-env-changed=GMESSAGES_BRIDGE_GOARCH");

    let mut cmd = Command::new("go");
    cmd.arg("build")
        .arg(if is_android { "-buildmode=c-shared" } else { "-buildmode=c-archive" })
        .arg("-trimpath")
        .arg("-ldflags")
        .arg("-extldflags=-Wl,-z,max-page-size=16384")
        .arg("-o")
        .arg(&output_path)
        .arg(".")
        .current_dir(&bridge_dir)
        .env("CGO_ENABLED", "1");

    // Cross-compile knobs for Android / iOS. The caller is expected to set
    // GMESSAGES_BRIDGE_CC to the appropriate NDK clang (e.g.
    // aarch64-linux-android21-clang) and matching GOOS/GOARCH. This keeps
    // the build script simple and lets the higher-level Flutter/Cargo
    // toolchain own NDK discovery.
    if let Ok(cc) = env::var("GMESSAGES_BRIDGE_CC") {
        cmd.env("CC", cc);
    } else if is_android {
        if let Some(cc) = android_cc_for_target(&target) {
            cmd.env("CC", cc);
        }
    }
    if let Ok(goos) = env::var("GMESSAGES_BRIDGE_GOOS") {
        cmd.env("GOOS", goos);
    } else if target.contains("android") {
        cmd.env("GOOS", "android");
    } else if target.contains("apple-ios") {
        cmd.env("GOOS", "ios");
    }
    if let Ok(goarch) = env::var("GMESSAGES_BRIDGE_GOARCH") {
        cmd.env("GOARCH", goarch);
    } else if target.starts_with("aarch64") {
        cmd.env("GOARCH", "arm64");
    } else if target.starts_with("x86_64") {
        cmd.env("GOARCH", "amd64");
    } else if target.starts_with("armv7") {
        cmd.env("GOARCH", "arm");
        cmd.env("GOARM", "7");
    } else if target.starts_with("i686") {
        cmd.env("GOARCH", "386");
    }

    let status = cmd.status().map_err(|e| {
        std::io::Error::new(
            std::io::ErrorKind::Other,
            format!(
                "failed to spawn `go build` for gmessages_bridge (is Go installed?): {}",
                e
            ),
        )
    })?;
    if !status.success() {
        return Err(std::io::Error::new(
            std::io::ErrorKind::Other,
            format!("go build for gmessages_bridge exited {}", status),
        ));
    }

    println!(
        "cargo:rustc-link-search=native={}",
        output_path.parent().unwrap().display()
    );
    if is_android {
        println!("cargo:rustc-link-lib=dylib=gmessages_bridge");
        println!("cargo:rustc-link-arg=-Wl,-z,max-page-size=16384");
    } else {
        println!("cargo:rustc-link-lib=static=gmessages_bridge");
    }

    // c-archive output needs the platform pthread/system libs to satisfy
    // Go runtime symbols. Skipped on Android because the NDK linker
    // pulls bionic equivalents implicitly.
    if !target.contains("android") {
        println!("cargo:rustc-link-lib=pthread");
        if target.contains("linux") {
            println!("cargo:rustc-link-lib=dl");
        }
        if target.contains("apple") {
            println!("cargo:rustc-link-lib=framework=CoreFoundation");
            println!("cargo:rustc-link-lib=framework=Security");
        }
    }

    Ok(())
}

fn android_artifact_dir(out_dir: &std::path::Path) -> PathBuf {
    // OUT_DIR looks like:
    // <target-dir>/<triple>/<profile>/build/<pkg-hash>/out
    // Cargokit packages extra shared libraries that sit in <profile>.
    out_dir
        .ancestors()
        .nth(3)
        .map(PathBuf::from)
        .unwrap_or_else(|| out_dir.to_path_buf())
}

fn android_cc_for_target(target: &str) -> Option<String> {
    let key = format!("CC_{}", target);
    if let Ok(cc) = env::var(&key) {
        if let Some(driver) = android_target_driver(&cc, target) {
            return Some(driver);
        }
        return Some(cc);
    }
    env::var("CC")
        .ok()
        .and_then(|cc| android_target_driver(&cc, target).or(Some(cc)))
}

fn android_target_driver(cc: &str, target: &str) -> Option<String> {
    let clang_path = std::path::Path::new(cc);
    let bin_dir = clang_path.parent()?;
    let prefix = if target.starts_with("aarch64") {
        "aarch64-linux-android"
    } else if target.starts_with("armv7") {
        "armv7a-linux-androideabi"
    } else if target.starts_with("i686") {
        "i686-linux-android"
    } else if target.starts_with("x86_64") {
        "x86_64-linux-android"
    } else {
        return None;
    };
    for api in ["24", "23", "22", "21"] {
        let driver = bin_dir.join(format!("{prefix}{api}-clang"));
        if driver.exists() {
            return Some(driver.to_string_lossy().into_owned());
        }
    }
    None
}
