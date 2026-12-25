FROM ubuntu:24.04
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

RUN mkdir -p /root/workspace
VOLUME /root/workspace
WORKDIR /root/workspace
CMD ["/bin/bash"]
