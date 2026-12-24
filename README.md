# a30-toolchain

Toolchain Buildroot untuk Miyoo A30 (Allwinner A33, Cortex-A7, ARMv7 hard-float, glibc). Hanya toolchain (gcc/g++/binutils/glibc/headers), tanpa paket aplikasi.

- Tuple: `arm-buildroot-linux-gnueabihf`
- Flags: `-marm -mtune=cortex-a7 -mcpu=cortex-a7 -mfpu=neon-vfpv4 -mfloat-abi=hard` (`A30_CFLAGS`)

## Output (workflow `build-toolchain`)

| Output | Kegunaan |
|---|---|
| `a30-toolchain-vN.tar.gz` (+sha256/info/br2.fragment) | host linux/amd64 (compat) |
| `a30-toolchain-vN-aarch64.tar.gz` (+sha256/info/br2.fragment) | host linux/arm64 |
| `ghcr.io/<owner>/a30-toolchain:vN` | image Docker multi-arch `linux/amd64,linux/arm64` |

Image multi-arch jalan native di Linux x64, Linux arm64, macOS Docker Desktop (Apple Silicon/Intel).

## Pakai (Docker)

```bash
make fetch VERSION=1
make shell
make test
```

CI repo lain:
```bash
docker run --rm -v "$PWD:/root/workspace" ghcr.io/<owner>/a30-toolchain:v1 make -C <dir>
```

Env image: `A30_TOOLCHAIN`, `SYSROOT`, `PREFIX`, `CROSS_COMPILE`, `PATH`, `PKG_CONFIG_*`.

## Pakai (tanpa Docker)

```bash
support/install-sdk.sh a30-toolchain-v1.tar.gz /opt/a30-toolchain
. support/setup-env.sh /opt/a30-toolchain
support/test-toolchain.sh /opt/a30-toolchain
# CMake: -DCMAKE_TOOLCHAIN_FILE=$A30_CMAKE_TOOLCHAIN
```

Pilih tarball sesuai host (`-aarch64` untuk arm64).

## External toolchain (Buildroot)

1. Extract tarball ke `/opt/a30-toolchain` (`install-sdk.sh`).
2. Tempel isi `a30-toolchain-vN.br2.fragment` ke defconfig.
3. Sesuaikan `BR2_TOOLCHAIN_EXTERNAL_PATH` bila perlu.

## Build sendiri

```bash
sudo apt install build-essential git cpio unzip rsync bc file wget curl python3 perl
VERSION=1 bash build.sh
VERSION=1 DRY_RUN=1 bash build.sh   # cek .config saja
```

Variabel penting: `VERSION`, `BR_REPO`, `BR_REF`, `DEFCONFIG`, `EXTRA_FRAGMENT`, `WORK_DIR`, `OUT_DIR`, `DL_DIR`, `JOBS`, `DRY_RUN`.

## Catatan

- Headers toolchain tidak boleh lebih baru dari kernel device.
- glibc >= 2.34 menghasilkan simbol baru (mis. `pthread_create@GLIBC_2.34`); binary bisa tidak jalan di firmware dengan glibc lebih lama.
- `# BR2_... is not set` di defconfig adalah sintaks Kconfig (bukan komentar biasa).
