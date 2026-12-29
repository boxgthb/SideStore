#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
IDEVICE_DIR="$ROOT_DIR/Dependencies/idevice"
LOG_DIR="$ROOT_DIR/build/logs"
mkdir -p "$LOG_DIR"
exec > >(tee "$LOG_DIR/idevice-xcframework.log") 2>&1

if [[ ! -d "$IDEVICE_DIR/ffi" ]]; then
  echo "Missing vendored IDevice source at: $IDEVICE_DIR" >&2
  exit 1
fi

export PATH="$HOME/.cargo/bin:$PATH"
if ! command -v rustup >/dev/null 2>&1; then
  brew install rustup
  export PATH="$(brew --prefix rustup)/bin:$HOME/.cargo/bin:$PATH"
fi
if ! command -v rustup >/dev/null 2>&1; then
  echo "rustup is not available on PATH after Homebrew installation" >&2
  exit 127
fi

if ! rustup toolchain list | grep -q '^stable'; then
  rustup toolchain install stable --profile minimal
fi
rustup default stable
rustup target add \
  aarch64-apple-ios \
  aarch64-apple-ios-sim \
  aarch64-apple-tvos \
  aarch64-apple-tvos-sim \
  aarch64-apple-darwin \
  x86_64-apple-ios \
  x86_64-apple-tvos \
  x86_64-apple-darwin

cd "$IDEVICE_DIR/ffi"

BINDGEN_EXTRA_CLANG_ARGS="--sysroot=$(xcrun --sdk iphoneos --show-sdk-path)" \
  IPHONEOS_DEPLOYMENT_TARGET=17.0 \
  cargo build --release --target aarch64-apple-ios --features obfuscate

BINDGEN_EXTRA_CLANG_ARGS="--sysroot=$(xcrun --sdk iphonesimulator --show-sdk-path)" \
  cargo build --release --target aarch64-apple-ios-sim

BINDGEN_EXTRA_CLANG_ARGS="--sysroot=$(xcrun --sdk appletvos --show-sdk-path)" \
  TVOS_DEPLOYMENT_TARGET=15.0 \
  cargo build --release --target aarch64-apple-tvos --features obfuscate

BINDGEN_EXTRA_CLANG_ARGS="--sysroot=$(xcrun --sdk appletvsimulator --show-sdk-path)" \
  cargo build --release --target aarch64-apple-tvos-sim

cargo build --release --target aarch64-apple-darwin

BINDGEN_EXTRA_CLANG_ARGS="--sysroot=$(xcrun --sdk iphonesimulator --show-sdk-path)" \
  cargo build --release --target x86_64-apple-ios

BINDGEN_EXTRA_CLANG_ARGS="--sysroot=$(xcrun --sdk appletvsimulator --show-sdk-path)" \
  cargo build --release --target x86_64-apple-tvos

cargo build --release --target x86_64-apple-darwin

cd "$IDEVICE_DIR"
rm -rf swift/IDevice.xcframework swift/libs
cp ffi/idevice.h swift/include/idevice.h
mkdir -p swift/libs
lipo -create \
  target/aarch64-apple-ios-sim/release/libidevice_ffi.a \
  target/x86_64-apple-ios/release/libidevice_ffi.a \
  -output swift/libs/idevice-ios-sim.a
lipo -create \
  target/aarch64-apple-tvos-sim/release/libidevice_ffi.a \
  target/x86_64-apple-tvos/release/libidevice_ffi.a \
  -output swift/libs/idevice-tvos-sim.a
lipo -create \
  target/aarch64-apple-darwin/release/libidevice_ffi.a \
  target/x86_64-apple-darwin/release/libidevice_ffi.a \
  -output swift/libs/idevice-macos.a

xcodebuild -create-xcframework \
  -library target/aarch64-apple-ios/release/libidevice_ffi.a -headers swift/include \
  -library swift/libs/idevice-ios-sim.a -headers swift/include \
  -library target/aarch64-apple-tvos/release/libidevice_ffi.a -headers swift/include \
  -library swift/libs/idevice-tvos-sim.a -headers swift/include \
  -library swift/libs/idevice-macos.a -headers swift/include \
  -output swift/IDevice.xcframework

if ! grep -q 'idevice_tcp_provider_new_direct' swift/IDevice.xcframework/*/Headers/idevice.h; then
  echo "Generated IDevice XCFramework is missing idevice_tcp_provider_new_direct" >&2
  exit 1
fi

echo "Built IDevice.xcframework with direct-local Lockdown provider"
