FROM ubuntu:24.04
LABEL org.opencontainers.image.description="Miyoo A30 toolchain (arm-buildroot-linux-gnueabihf, Cortex-A7 hard-float)"

ENV DEBIAN_FRONTEND=noninteractive
RUN apt-get update && apt-get install -y --no-install-recommends \
      bc build-essential bzip2 ca-certificates cmake cpio file git make pkg-config \
      python3 rsync unzip wget xz-utils zip \
    && rm -rf /var/lib/apt/lists/*

ARG TOOLCHAIN_TARBALL
COPY ${TOOLCHAIN_TARBALL} /tmp/toolchain.tar.gz
COPY support/ /opt/a30-support/
RUN /opt/a30-support/install-sdk.sh /tmp/toolchain.tar.gz /opt/a30-toolchain \
    && rm -f /tmp/toolchain.tar.gz \
    && printf '. /opt/a30-support/setup-env.sh /opt/a30-toolchain\n' >> /root/.bashrc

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
