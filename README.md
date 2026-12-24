# a30-toolchain

A **toolchain-only** project for the Miyoo A30 (Allwinner A33, Cortex-A7, ARMv7 hard-float), packaged as a Docker
image in the style of `union-miyoomini-toolchain`. The rootfs and any application/frontend live in other repos and
take their toolchain from here. There is no SDL2, Mesa, or any other library: only gcc, g++, glibc, binutils, and
kernel headers.

- Built from Buildroot (default: fork `Santuybe/buildroot`, branch `2025.02.x`).
- Tuple: `arm-buildroot-linux-gnueabihf-`.
- Common A30 flags: `-marm -mtune=cortex-a7 -mcpu=cortex-a7 -mfpu=neon-vfpv4 -mfloat-abi=hard` (exported as `A30_CFLAGS`).

## Layout

| File | Purpose |
|---|---|
| `build.sh` | Builds the Buildroot SDK into `a30-toolchain-vN.tar.gz` |
| `configs/a30_toolchain_defconfig` | Architecture + toolchain, no target packages |
| `Dockerfile` | Ubuntu 24.04 image with the SDK at `/opt/a30-toolchain` |
| `Makefile` | `make shell`, `make fetch`, `make docker`, `make test`, `make toolchain`, `make check` |
| `support/install-sdk.sh` | Extracts the tarball to a folder and runs `relocate-sdk.sh` |
| `support/setup-env.sh` | Sets `CROSS_COMPILE`, `PREFIX`, `SYSROOT`, `PATH`, `PKG_CONFIG_*`, `A30_CFLAGS`, `A30_CMAKE_TOOLCHAIN` |
| `support/test-toolchain.sh` | Compiles C/C++ and checks the ELF: hard-float, ARMv7, `ld-linux-armhf` interpreter, highest GLIBC symbol |
| `support/check-sync.sh` | Compares architecture/toolchain keys against another defconfig |
| `.github/workflows/toolchain.yml` | The `build-toolchain` workflow |

Lines such as `# BR2_... is not set` in the defconfig are not comments: they are Kconfig syntax for disabling an option.

## Build outputs

Workflow `build-toolchain` (inputs `version`, `push_image`):

| Output | Location | Used for |
|---|---|---|
| `a30-toolchain-vN.tar.gz` (+ `.sha256/.info/.br2.fragment`) | Releases `toolchain-vN` | host linux/amd64 (nama lama, compat) |
| `a30-toolchain-vN-aarch64.tar.gz` (+ `.sha256/.info/.br2.fragment`) | Releases `toolchain-vN` | host linux/arm64 (native; juga Apple Silicon via Docker) |
| `a30-toolchain-vN-linux-{amd64,arm64}.tar.gz` | Releases `toolchain-vN` | alias untuk Docker build multi-arch |
| `ghcr.io/<owner>/a30-toolchain:vN` and `:latest` | GHCR | Docker image multi-arch (linux/amd64,linux/arm64) |

After creating the repo: Settings, Actions, General, Workflow permissions, select Read and write. The GHCR package is
private by default; make it public if other repos must pull it without logging in. If the repo is not
`Santuybe/a30-toolchain`, change `REPO` in the `Makefile`.

## Using with Docker

`./workspace` on the host becomes `/root/workspace` in the container.

```bash
make fetch VERSION=1
make shell
make test
```

In another repo's CI:

```bash
docker run --rm -v "$PWD:/root/workspace" ghcr.io/<owner>/a30-toolchain:v1 make -C <folder>
```

Variables preset in the image: `A30_TOOLCHAIN`, `SYSROOT`, `PREFIX` (`$SYSROOT/usr`), `CROSS_COMPILE`, `PATH`,
`PKG_CONFIG_SYSROOT_DIR`, `PKG_CONFIG_LIBDIR`. The image is Ubuntu 24.04 because the SDK host tools are built on
ubuntu-24.04 (glibc 2.39); the runtime image must not be older.

## Host arch / macOS (opsi A: Docker)
- Target tetap `arm-buildroot-linux-gnueabihf` (A30). Yang beda: arch host yang menjalankan compiler.
- Release asset: `a30-toolchain-vN.tar.gz` (linux/amd64, nama lama/compat), `a30-toolchain-vN-aarch64.tar.gz` (linux/arm64), plus alias `-linux-amd64/-linux-arm64` untuk build image.
- Image Docker `ghcr.io/<owner>/a30-toolchain:vN` = manifest multi-arch `linux/amd64,linux/arm64` (native di x64, ARM64 Linux, macOS Docker Desktop Apple Silicon/Intel; tanpa qemu).

## Using without Docker

```bash
support/install-sdk.sh a30-toolchain-v1.tar.gz /opt/a30-toolchain
. support/setup-env.sh /opt/a30-toolchain
support/test-toolchain.sh /opt/a30-toolchain
```

For CMake: `-DCMAKE_TOOLCHAIN_FILE=$A30_CMAKE_TOOLCHAIN`.

## Using in the rootfs repo (Buildroot external toolchain)

1. Extract the tarball to `/opt/a30-toolchain` with `install-sdk.sh`.
2. Paste the contents of `a30-toolchain-vN.br2.fragment` into `a30_defconfig`.
3. Change `BR2_TOOLCHAIN_EXTERNAL_PATH` if you extracted elsewhere.

The GCC and kernel headers versions in the fragment are read from `.config` at build time. If one cannot be read,
`build.sh` prints a warning and omits that line; fill it in manually from the `.info` file. The fragment has not been
tested against the rootfs repo's Buildroot. If Buildroot rejects it, match the values to `.info`.

## Building it yourself

```bash
sudo apt install build-essential git cpio unzip rsync bc file wget curl python3 perl
VERSION=1 bash build.sh
VERSION=1 DRY_RUN=1 bash build.sh
```

`DRY_RUN=1` only assembles and verifies `.config`, without compiling. A full build is expected to take 30 to 60 minutes.

| Variable | Meaning | Default |
|---|---|---|
| `VERSION` | Release tag (letters, digits, `.`, `_`, `-`) | `dev` |
| `BR_REPO` | Buildroot repository | `https://github.com/Santuybe/buildroot.git` |
| `BR_REF` | Buildroot branch or tag | `2025.02.x` |
| `DEFCONFIG` | Base defconfig | `configs/a30_toolchain_defconfig` |
| `BR2_EXTERNAL` | br2-external tree, if `DEFCONFIG` uses packages from it | empty |
| `EXTRA_FRAGMENT` | File with extra `BR2_*` options | empty |
| `WORK_DIR` | Working directory | `$PWD/.work` |
| `OUT_DIR` | Output directory | `$PWD` |
| `DL_DIR` | Buildroot download cache | `$WORK_DIR/dl` |
| `JOBS` | make parallelism | `nproc` |
| `DRY_RUN` | `1` stops before compilation | `0` |

`build.sh` flow: clone Buildroot, assemble the defconfig (`DEFCONFIG` + `EXTRA_FRAGMENT`), run `olddefconfig`, verify
the required options in `.config` (fails hard if any is missing, for example because an option was renamed on that
branch), run `make sdk`, check the tarball contents (`relocate-sdk.sh`, `bin/<tuple>-gcc`, `bin/<tuple>-g++`,
`usr/include/stdio.h`), then write `.sha256`, `.info`, and `.br2.fragment`. When run as root (for example inside
Docker), `FORCE_UNSAFE_CONFIGURE=1` is set automatically.

## Keeping in sync with another defconfig

```bash
make check OTHER_DEFCONFIG=/path/to/a30_defconfig
```

Only useful if some defconfig still builds its own toolchain. With an external toolchain this check is not needed.

## Notes

- The script flow was tested against a stub Buildroot. A real Buildroot build, the Docker image, and the GHCR push
  have not been run; the `BR2_*` option names are only proven by the first CI build.
- With glibc 2.34 or newer, binaries reference symbols such as `pthread_create@GLIBC_2.34`, so they will not run on
  stock firmware that ships an older glibc.
- The kernel headers used by the toolchain must not be newer than the kernel running on the device.
