#!/usr/bin/env bash
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
U="${1:?usage: check-sync.sh <other defconfig> [toolchain defconfig]}"
T="${2:-$HERE/../configs/a30_toolchain_defconfig}"
KEYS='^(BR2_arm|BR2_cortex_a7|BR2_ARM_[A-Z0-9_]+|BR2_TOOLCHAIN_[A-Z0-9_]+|BR2_KERNEL_HEADERS_[A-Za-z0-9_]+|BR2_GCC_VERSION_[A-Za-z0-9_]+|BR2_BINUTILS_VERSION_[A-Za-z0-9_]+|BR2_PACKAGE_HOST_LINUX_HEADERS_CUSTOM_[0-9_]+)='
pick() { grep -E "$KEYS" "$1" | sort -u; }
if diff <(pick "$U") <(pick "$T"); then
  echo "IN SYNC: toolchain keys match."
else
  echo; echo "DIFFERENCES above ('<' other defconfig, '>' toolchain defconfig). Align them before rebuilding." >&2; exit 1
fi
