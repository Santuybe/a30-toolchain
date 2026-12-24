_a30_root="${1:-${A30_TOOLCHAIN:-/opt/a30-toolchain}}"
_a30_tuple=arm-buildroot-linux-gnueabihf
if [ ! -x "$_a30_root/bin/${_a30_tuple}-gcc" ]; then
  echo "setup-env: toolchain not found in $_a30_root" >&2
  return 1 2>/dev/null || exit 1
fi
export A30_TOOLCHAIN="$_a30_root"
export SYSROOT="$A30_TOOLCHAIN/$_a30_tuple/sysroot"
export PREFIX="$SYSROOT/usr"
export CROSS_COMPILE="${_a30_tuple}-"
export PATH="$A30_TOOLCHAIN/bin:$PATH"
export CC="${CROSS_COMPILE}gcc" CXX="${CROSS_COMPILE}g++" AR="${CROSS_COMPILE}ar" \
       LD="${CROSS_COMPILE}ld" STRIP="${CROSS_COMPILE}strip" RANLIB="${CROSS_COMPILE}ranlib"
export PKG_CONFIG_SYSROOT_DIR="$SYSROOT"
export PKG_CONFIG_LIBDIR="$SYSROOT/usr/lib/pkgconfig:$SYSROOT/usr/share/pkgconfig"
export A30_CFLAGS="-marm -mtune=cortex-a7 -mcpu=cortex-a7 -mfpu=neon-vfpv4 -mfloat-abi=hard"
export A30_CMAKE_TOOLCHAIN="$A30_TOOLCHAIN/share/buildroot/toolchainfile.cmake"
unset _a30_root _a30_tuple
