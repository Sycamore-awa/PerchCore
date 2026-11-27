#!/usr/bin/env python3
"""Validate the Android arm64 shared library without starting a device."""

from pathlib import Path
import os
import re
import shutil
import subprocess
import sys


EXPECTED_EXPORTS = {"perch_call", "perch_context_call", "perch_string_free"}
EXPECTED_NEEDED = {"libc.so", "libdl.so", "libm.so"}


def find_readelf() -> str:
    override = os.environ.get("PERCH_READELF_BIN")
    if override:
        return override
    ndk_home = os.environ.get("ANDROID_NDK_HOME")
    if ndk_home:
        ndk_tools = sorted(
            Path(ndk_home).glob("toolchains/llvm/prebuilt/*/bin/llvm-readelf")
        )
        if ndk_tools:
            return str(ndk_tools[0])
    for name in ("llvm-readelf", "readelf"):
        binary = shutil.which(name)
        if binary:
            return binary
    raise SystemExit("Install llvm-readelf or readelf, or set PERCH_READELF_BIN")


def main() -> None:
    if len(sys.argv) != 2:
        raise SystemExit("usage: check_android_library.py <libperch_ffi.so>")

    library = Path(sys.argv[1])
    if not library.is_file():
        raise SystemExit(f"Android library not found: {library}")

    readelf = find_readelf()
    print(f"Using readelf: {readelf}")
    result = subprocess.run(
        [readelf, "--file-header", "--dynamic-table", "--dyn-symbols", str(library)],
        capture_output=True,
        text=True,
    )
    if result.returncode:
        print(result.stderr, file=sys.stderr)
        raise SystemExit("readelf failed")

    output = result.stdout
    required_headers = {
        "Class": r"Class:\s+ELF64\b",
        "Type": r"Type:\s+DYN\b",
        "Machine": r"Machine:\s+AArch64\b",
    }
    for label, pattern in required_headers.items():
        if not re.search(pattern, output):
            raise SystemExit(f"unexpected Android ELF {label.lower()}")
        print(f"ELF {label.lower()} verified")

    needed = set(re.findall(r"NEEDED.*\[([^]]+)]", output))
    if needed != EXPECTED_NEEDED:
        raise SystemExit(
            f"unexpected shared dependencies: {sorted(needed)}; "
            f"expected {sorted(EXPECTED_NEEDED)}"
        )
    print(f"shared dependencies verified: {', '.join(sorted(needed))}")

    symbols = {
        fields[-1].split("@", 1)[0]
        for line in output.splitlines()
        if len(fields := line.split()) >= 8
        and fields[3] == "FUNC"
        and fields[4] == "GLOBAL"
        and fields[6] != "UND"
    }
    missing = EXPECTED_EXPORTS - symbols
    if missing:
        raise SystemExit(f"missing global exports: {', '.join(sorted(missing))}")
    for symbol in sorted(EXPECTED_EXPORTS):
        print(f"export verified: {symbol}")


if __name__ == "__main__":
    main()
