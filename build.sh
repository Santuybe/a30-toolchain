#!/usr/bin/env bash
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
VERSION="${VERSION:-dev}"
BR_REPO="${BR_REPO:-https://github.com/Santuybe/buildroot.git}"
BR_REF="${BR_REF:-2025.02.x}"
DEFCONFIG="${DEFCONFIG:-$HERE/configs/a30_toolchain_defconfig}"
WORK_DIR="${WORK_DIR:-$PWD/.work}"
OUT_DIR="${OUT_DIR:-$PWD}"
DL_DIR="${DL_DIR:-$WORK_DIR/dl}"
JOBS="${JOBS:-$(nproc)}"
DRY_RUN="${DRY_RUN:-0}"
EXTRA_FRAGMENT="${EXTRA_FRAGMENT:-}"

TUPLE="arm-buildroot-linux-gnueabihf"
BR_SRC="$WORK_DIR/buildroot"
BR_OUT="$WORK_DIR/output"
NAME="a30-toolchain-v${VERSION}"

log() { printf '\n==> %s\n' "$*"; }
die() { printf 'ERROR: %s\n' "$*" >&2; exit 1; }

[ -f "$DEFCONFIG" ] || die "DEFCONFIG not found: $DEFCONFIG"
case "$VERSION" in *[!A-Za-z0-9._-]*|"") die "VERSION may only contain letters, digits, . _ -";; esac
mkdir -p "$WORK_DIR" "$OUT_DIR" "$DL_DIR"

[ "$(id -u)" -eq 0 ] && export FORCE_UNSAFE_CONFIGURE=1

if [ ! -d "$BR_SRC/.git" ]; then
  log "Clone $BR_REPO ($BR_REF)"
  git clone --depth 1 --branch "$BR_REF" "$BR_REPO" "$BR_SRC"
else
  log "Using existing Buildroot at $BR_SRC"
fi
echo "Buildroot commit: $(git -C "$BR_SRC" rev-parse --short HEAD)"

log "Assembling defconfig"
mkdir -p "$BR_SRC/configs"
FINAL="$BR_SRC/configs/_a30_toolchain_defconfig"
{
  cat "$DEFCONFIG"
  if [ -n "$EXTRA_FRAGMENT" ]; then
    [ -f "$EXTRA_FRAGMENT" ] || die "EXTRA_FRAGMENT not found: $EXTRA_FRAGMENT"
    echo; cat "$EXTRA_FRAGMENT"
  fi
  echo
  echo "BR2_DL_DIR=\"$DL_DIR\""
  echo "BR2_JLEVEL=$JOBS"
  echo "# BR2_TARGET_ROOTFS_TAR is not set"
} > "$FINAL"

MAKE_BR=(make -C "$BR_SRC" "O=$BR_OUT")
[ -n "${BR2_EXTERNAL:-}" ] && MAKE_BR+=("BR2_EXTERNAL=$BR2_EXTERNAL")
"${MAKE_BR[@]}" _a30_toolchain_defconfig
"${MAKE_BR[@]}" olddefconfig

log "Verifying .config"
CFG="$BR_OUT/.config"
need=(BR2_arm BR2_cortex_a7 BR2_ARM_EABIHF BR2_ARM_FPU_NEON_VFPV4
      BR2_TOOLCHAIN_BUILDROOT BR2_TOOLCHAIN_BUILDROOT_GLIBC BR2_TOOLCHAIN_BUILDROOT_CXX)
missing=0
for k in "${need[@]}"; do
  grep -q "^${k}=y" "$CFG" || { echo "MISSING: $k" >&2; missing=1; }
done
[ "$missing" = 0 ] || die "required option(s) not enabled in .config (option renamed on this branch? check 'make menuconfig')"
grep -E '^BR2_(GCC_VERSION_[0-9A-Za-z_]+|KERNEL_HEADERS_[0-9_]+|PACKAGE_HOST_LINUX_HEADERS_CUSTOM_[0-9_]+)=y' "$CFG" || true

if [ "$DRY_RUN" = 1 ]; then
  log "DRY_RUN=1: stopping before compilation. Config: $CFG"
  exit 0
fi

log "Building SDK (takes a while; the first build is the slowest)"
"${MAKE_BR[@]}" sdk

SDK="$(ls "$BR_OUT"/images/*_sdk-buildroot.tar.gz 2>/dev/null | head -n1 || true)"
[ -n "$SDK" ] || die "SDK tarball not found in $BR_OUT/images"
cp -f "$SDK" "$OUT_DIR/$NAME.tar.gz"

log "Checking tarball contents"
LIST="$(tar -tzf "$OUT_DIR/$NAME.tar.gz")"
for p in "relocate-sdk.sh" "bin/$TUPLE-gcc" "bin/$TUPLE-g++" "$TUPLE/sysroot/usr/include/stdio.h"; do
  grep -q "/$p\$" <<<"$LIST" || die "not in tarball: $p"
done

( cd "$OUT_DIR" && sha256sum "$NAME.tar.gz" > "$NAME.tar.gz.sha256" )
GCC_KEY="$(grep -oE '^BR2_GCC_VERSION_[0-9]+' "$CFG" | head -n1 | sed 's/BR2_GCC_VERSION_//' || true)"
HDR_KEY="$(grep -oE '^(BR2_PACKAGE_HOST_LINUX_HEADERS_CUSTOM|BR2_KERNEL_HEADERS)_[0-9]+_[0-9]+=y' "$CFG" | head -n1 | sed -E 's/.*_([0-9]+_[0-9]+)=y/\1/' || true)"
{
  echo "version=$VERSION"
  echo "buildroot_repo=$BR_REPO"
  echo "buildroot_ref=$BR_REF"
  echo "buildroot_commit=$(git -C "$BR_SRC" rev-parse HEAD)"
  echo "tuple=$TUPLE"
  echo "gcc_major=$GCC_KEY"
  echo "kernel_headers=$HDR_KEY"
  grep -E '^BR2_(GCC_VERSION_[0-9A-Za-z_]+|KERNEL_HEADERS_[0-9_]+|PACKAGE_HOST_LINUX_HEADERS_CUSTOM_[0-9_]+)=y' "$CFG" || true
} > "$OUT_DIR/$NAME.info"

{
  echo "BR2_TOOLCHAIN_EXTERNAL=y"
  echo "BR2_TOOLCHAIN_EXTERNAL_CUSTOM=y"
  echo "BR2_TOOLCHAIN_EXTERNAL_PATH=\"/opt/a30-toolchain\""
  echo "BR2_TOOLCHAIN_EXTERNAL_CUSTOM_PREFIX=\"$TUPLE\""
  echo "BR2_TOOLCHAIN_EXTERNAL_CUSTOM_GLIBC=y"
  echo "BR2_TOOLCHAIN_EXTERNAL_CXX=y"
  if [ -n "$GCC_KEY" ]; then echo "BR2_TOOLCHAIN_EXTERNAL_GCC_${GCC_KEY}=y"; fi
  if [ -n "$HDR_KEY" ]; then echo "BR2_TOOLCHAIN_EXTERNAL_HEADERS_${HDR_KEY}=y"; fi
} > "$OUT_DIR/$NAME.br2.fragment"
if [ -z "$GCC_KEY" ]; then echo "WARNING: GCC version not detected; set BR2_TOOLCHAIN_EXTERNAL_GCC_* manually (see .info)" >&2; fi
if [ -z "$HDR_KEY" ]; then echo "WARNING: kernel headers version not detected; set BR2_TOOLCHAIN_EXTERNAL_HEADERS_* manually (see .info)" >&2; fi

log "Done: $OUT_DIR/$NAME.tar.gz ($(du -h "$OUT_DIR/$NAME.tar.gz" | cut -f1))"
