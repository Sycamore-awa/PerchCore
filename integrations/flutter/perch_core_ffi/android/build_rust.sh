#!/usr/bin/env bash

set -euo pipefail

if [ "$#" -ne 2 ]; then
  echo "usage: $0 <android-abi> <output-library>" >&2
  exit 2
fi

ABI="$1"
OUT="$2"
: "${ANDROID_NDK_HOME:?ANDROID_NDK_HOME is required}"

case "${ABI}" in
  arm64-v8a)
    RUST_TARGET="aarch64-linux-android"
    CLANG_PREFIX="aarch64-linux-android"
    CARGO_LINKER_VAR="CARGO_TARGET_AARCH64_LINUX_ANDROID_LINKER"
    ;;
  *)
    echo "unsupported Android ABI: ${ABI}" >&2
    exit 2
    ;;
esac

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
CORE_DIR="${PERCH_CORE_DIR:-${SCRIPT_DIR}/../../../..}"
CARGO_TARGET_DIR="${CARGO_TARGET_DIR:-${CORE_DIR}/target}"
ANDROID_API="${PERCH_ANDROID_API:-24}"

if [ ! -f "${CORE_DIR}/Cargo.toml" ]; then
  echo "PerchCore workspace not found: ${CORE_DIR}" >&2
  exit 1
fi

HOST_TAG="linux-x86_64"
case "$(uname -s):$(uname -m)" in
  Darwin:arm64) HOST_TAG="darwin-x86_64" ;;
  Darwin:x86_64) HOST_TAG="darwin-x86_64" ;;
  Linux:x86_64) HOST_TAG="linux-x86_64" ;;
  *)
    echo "unsupported Android build host: $(uname -s) $(uname -m)" >&2
    exit 1
    ;;
esac

TOOLCHAIN="${ANDROID_NDK_HOME}/toolchains/llvm/prebuilt/${HOST_TAG}"
LINKER="${TOOLCHAIN}/bin/${CLANG_PREFIX}${ANDROID_API}-clang"
if [ ! -x "${LINKER}" ]; then
  echo "Android NDK linker not found: ${LINKER}" >&2
  exit 1
fi

if ! rustup target list --installed | grep -qx "${RUST_TARGET}"; then
  echo "Rust target ${RUST_TARGET} is not installed; run: rustup target add ${RUST_TARGET}" >&2
  exit 1
fi

mkdir -p "$(dirname "${OUT}")"
export CARGO_TARGET_DIR
export "${CARGO_LINKER_VAR}=${LINKER}"
export AR="${TOOLCHAIN}/bin/llvm-ar"

(
  cd "${CORE_DIR}"
  cargo rustc --locked -p perch-ffi --release \
    --target "${RUST_TARGET}" --crate-type cdylib
)

cp -f \
  "${CARGO_TARGET_DIR}/${RUST_TARGET}/release/libperch_ffi.so" \
  "${OUT}"

echo "PerchCore Android library ready: ${OUT}"
