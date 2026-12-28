FROM ubuntu:24.04
SHELL ["/bin/bash", "-eu", "-o", "pipefail", "-c"]

LABEL org.opencontainers.image.description="Miyoo A30 toolchain (arm-buildroot-linux-gnueabihf, Cortex-A7 hard-float). Multi-arch: linux/amd64,linux/arm64."

ENV DEBIAN_FRONTEND=noninteractive
RUN apt-get update && apt-get install -y --no-install-recommends \
      bc build-essential bzip2 ca-certificates cmake cpio file git make pkg-config \
      python3 rsync unzip wget xz-utils zip \
    && rm -rf /var/lib/apt/lists/*

# Multi-arch (workflow buildx): context berisi
#   a30-toolchain-vN-linux-amd64.tar.gz dan -linux-arm64.tar.gz
# Local/manual: set TOOLCHAIN_TARBALL ke nama tarball yang ada di context.
ARG TARGETARCH
ARG VERSION=dev
ARG TOOLCHAIN_TARBALL=
COPY support/ /opt/a30-support/
COPY a30-toolchain-*.tar.gz /tmp/
RUN set -e; \
    if [ -n "$TOOLCHAIN_TARBALL" ] && [ -f "/tmp/$(basename "$TOOLCHAIN_TARBALL")" ]; then \
      T="/tmp/$(basename "$TOOLCHAIN_TARBALL")"; \
    elif [ -n "$TARGETARCH" ] && [ -f "/tmp/a30-toolchain-v${VERSION}-linux-${TARGETARCH}.tar.gz" ]; then \
      T="/tmp/a30-toolchain-v${VERSION}-linux-${TARGETARCH}.tar.gz"; \
    elif [ -f "/tmp/a30-toolchain-v${VERSION}.tar.gz" ]; then \
      T="/tmp/a30-toolchain-v${VERSION}.tar.gz"; \
    else \
      echo "No toolchain tarball for TARGETARCH=${TARGETARCH} VERSION=${VERSION} TOOLCHAIN_TARBALL=${TOOLCHAIN_TARBALL} (expected a30-toolchain-v${VERSION}-linux-${TARGETARCH}.tar.gz)" >&2; ls -la /tmp/ >&2; exit 1; \
    fi; \
    /opt/a30-support/install-sdk.sh "$T" /opt/a30-toolchain && rm -f /tmp/a30-toolchain-*.tar.gz && \
    printf '. /opt/a30-support/setup-env.sh /opt/a30-toolchain\n' >> /root/.bashrc

ENV A30_TOOLCHAIN=/opt/a30-toolchain \
    SYSROOT=/opt/a30-toolchain/arm-buildroot-linux-gnueabihf/sysroot \
    PREFIX=/opt/a30-toolchain/arm-buildroot-linux-gnueabihf/sysroot/usr \
    CROSS_COMPILE=arm-buildroot-linux-gnueabihf- \
    PATH=/opt/a30-toolchain/bin:${PATH} \
    PKG_CONFIG_SYSROOT_DIR=/opt/a30-toolchain/arm-buildroot-linux-gnueabihf/sysroot \
    PKG_CONFIG_LIBDIR=/opt/a30-toolchain/arm-buildroot-linux-gnueabihf/sysroot/usr/lib/pkgconfig:/opt/a30-toolchain/arm-buildroot-linux-gnueabihf/sysroot/usr/share/pkgconfig

# Squashfs tools (armv7) + liblzma untuk packaging MinUI+ (my282/other/squashfs).
# MinUI+ hardcodes /root/buildroot/output/target/usr/{bin,lib}.
RUN set -euo pipefail; \
    PREFIX=/opt/a30-toolchain; TUPLE=arm-buildroot-linux-gnueabihf; \
    CROSS="$PREFIX/bin/${TUPLE}-"; TARGET=/root/buildroot/output/target/usr; \
    mkdir -p "$TARGET/bin" "$TARGET/lib" "$TARGET/include"; \
    WORK="$(mktemp -d)"; cd "$WORK"; \
    wget -q https://tukaani.org/xz/xz-5.2.3.tar.gz -O xz.tar.gz; tar xzf xz.tar.gz; \
    cd xz-5.2.3; \
    CC="${CROSS}gcc" AR="${CROSS}ar" RANLIB="${CROSS}ranlib" STRIP="${CROSS}strip" \
      ./configure --host="$TUPLE" --prefix="$TARGET" --enable-shared --disable-static \
      --disable-xz --disable-xzdec --disable-lzmadec --disable-lzmainfo --disable-lzma-links --disable-scripts --disable-doc >/dev/null; \
    make -j"$(nproc)" >/dev/null; make install >/dev/null; \
    cd "$WORK"; wget -q https://github.com/plougher/squashfs-tools/archive/refs/tags/4.6.1.tar.gz -O sqf.tar.gz; tar xzf sqf.tar.gz; \
    cd squashfs-tools-4.6.1/squashfs-tools; \
    make -j"$(nproc)" CC="${CROSS}gcc" AR="${CROSS}ar" \
      EXTRA_CFLAGS="-O2 -I${TARGET}/include" EXTRA_LDFLAGS="-L${TARGET}/lib" \
      XZ_SUPPORT=1 LZMA_XZ_SUPPORT=1 GZIP_SUPPORT=1 ZSTD_SUPPORT=0 LZO_SUPPORT=0 LZ4_SUPPORT=0 \
      COMP_DEFAULT=xz INSTALL_PREFIX="$TARGET" install >/dev/null; \
    ln -sf liblzma.so.5.2.3 "$TARGET/lib/liblzma.so.5"; \
    ln -sf liblzma.so.5.2.3 "$TARGET/lib/liblzma.so"; \
    test -x "$TARGET/bin/mksquashfs" && test -x "$TARGET/bin/unsquashfs" && test -f "$TARGET/lib/liblzma.so.5.2.3"; \
    rm -rf "$WORK"

RUN mkdir -p /root/workspace
VOLUME /root/workspace
WORKDIR /root/workspace
CMD ["/bin/bash"]
