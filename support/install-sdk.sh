#!/usr/bin/env bash
set -euo pipefail
TARBALL="${1:?usage: install-sdk.sh <tarball> [prefix]}"
PREFIX="${2:-/opt/a30-toolchain}"
[ -f "$TARBALL" ] || { echo "tarball not found: $TARBALL" >&2; exit 1; }
rm -rf "$PREFIX"; mkdir -p "$PREFIX"
tar -xzf "$TARBALL" -C "$PREFIX" --strip-components=1
[ -x "$PREFIX/relocate-sdk.sh" ] || { echo "relocate-sdk.sh missing: wrong SDK layout" >&2; exit 1; }
"$PREFIX/relocate-sdk.sh" "$PREFIX" >/dev/null
echo "Installed: $PREFIX"
