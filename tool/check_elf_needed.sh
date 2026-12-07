#!/usr/bin/env bash
# Fails unless the ELF library $2 needs only the C library: libc, libm,
# libdl, and the glibc dynamic loader (ld-linux-*). A hardened compiler (the
# Flatpak SDK's gcc, stack protector on) makes an aarch64 library need
# ld-linux-aarch64.so.1, which has the stack protector's guard.
#
# Usage: check_elf_needed.sh <readelf> <library>
set -euo pipefail

readelf="$1"
artifact="$2"
needed="$("$readelf" -d "$artifact" | awk '/NEEDED/ {print $NF}' | tr -d '[]' | sort | tr '\n' ' ')"
for library in $needed; do
  case "$library" in
    libc.so*|libm.so*|libdl.so*|ld-linux-*.so*) ;;
    *) echo "Unexpected dependency: $library" >&2; exit 1 ;;
  esac
done
