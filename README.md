<h1 align="center">Mesa PanVK for Android (mali_kbase)</h1>

<p align="center">
  Open Mesa <b>PanVK</b> Vulkan driver for Android Mali GPUs (Bifrost, Valhall and 5th Gen, arch v6 to v14), talking directly to the vendor <code>mali_kbase</code> kernel driver.
</p>

> [!NOTE]
> **This is the `wmr112/panvk-kbase-android-maliG710` fork.**
> `main` tracks upstream plus Mali-G710 MC10 (MediaTek MT6983, Termux + proot Ubuntu) validation,
> the Zink/BO memory fixes in [`patches/local/`](patches/local/) and a one-click glibc build
> (`scripts/build-glibc.sh`). `compute` is `main` plus build-script overrides for compute builds.
> This fork publishes glibc packages as `g710-glibc-<date>` releases (see [Install / Usage](#install--usage-this-fork)).
> Upstream releases and the PanPlay/PanProbe apps belong to the upstream project and are **not**
> built, installed or tested by this fork.

<p align="center">
  <img src="https://img.shields.io/badge/Vulkan-1.4-AC162C?logo=vulkan&logoColor=white" alt="Vulkan 1.4">
  <img src="https://img.shields.io/badge/Mali-v6%20to%20v14-0091BD?logo=arm&logoColor=white" alt="Mali arch v6 to v14">
  <img src="https://img.shields.io/badge/Mesa-26.3--devel-6E4C9A" alt="Mesa 26.3-devel">
</p>

## About

A patch and build layer around pinned upstream Mesa. It produces one **universal** Mesa PanVK driver for Android Mali GPUs, which talks to Android's proprietary `mali_kbase` kernel interface (`/dev/mali0`). One patch stack serves every supported GPU; per-arch profiles select the right code paths. It is not tied to any single device or launcher.

**Driver identity.** `driverName` is `panvk`. `driverInfo` is `Mesa 26.3.0-devel (git-<sha>, p<patch>, <date>)`, and `deviceName` is the upstream name (for example `Mali-G1-Ultra` or `Mali-G72 MP18`).

This fork's tested scope is the **glibc** ICD on Mali-G710 under Termux + proot Ubuntu; upstream's Android apps and Direct3D launcher paths are not part of its validation.

## Supported GPUs

| Arch | Family | Examples seen in testing |
|---|---|---|
| v6, v7 | Bifrost | Mali-G72, Mali-G52 |
| v9 | Valhall, 1st gen (JM frontend) | Mali-G57, Mali-G78 |
| v10 | Valhall, 3rd gen (CSF) | Mali-G710 |
| v11 | Valhall, 4th gen | Mali-G715, Mali-G615 |
| v12, v13 | 5th Gen | Immortalis-G720, Immortalis-G925 |
| v14 | 5th Gen | Mali-G1-Ultra |

v15 is not fully supported. Details per GPU: [`docs/MALI-GPU-ARCHITECTURES.md`](docs/MALI-GPU-ARCHITECTURES.md), [`docs/KBASE-PROFILES.md`](docs/KBASE-PROFILES.md). Untested here: Mali-G610, G510, G620, G625 and the other models not in the table above. They share an arch with tested GPUs but have not been run by this fork.

## Upstream apps (not tested by this fork)

Upstream ships two Android apps: **PanPlay** (`apps/panvk-launcher`, a Wine/Proton game launcher) and **PanProbe** (`apps/panvk-test`, Vulkan feature/performance tests). This fork has **not** built, installed or validated either app, nor the upstream DXVK/vkd3d launcher paths. See the upstream projects for those:

- [zenithblue-oss/panvk-kbase-android](https://github.com/zenithblue-oss/panvk-kbase-android)
- [zenithblue-oss/panplay](https://github.com/zenithblue-oss/panplay)
- [zenithblue-oss/panprobe](https://github.com/zenithblue-oss/panprobe)

## Install / Usage (this fork)

Prebuilt glibc ICD packages are published under this fork's releases:

- [`g710-glibc-20261221`](https://github.com/wmr112/panvk-kbase-android-maliG710/releases/tag/g710-glibc-20261221) — current: includes `patches/local/` memory fixes (BO cap + MSRTSS disable)
- [`g710-glibc-20261220`](https://github.com/wmr112/panvk-kbase-android-maliG710/releases/tag/g710-glibc-20261220) — initial Mali-G710 glibc build

Each release attaches `Mesa-PanVK-26.3.0-devel-<sha>-g710-glibc.tar.xz` plus `SHA256SUMS.txt`,
`SOURCE.json` and `VALIDATION.json`. Verify the checksum, install `libvulkan_panfrost.so` and
`panfrost_icd.aarch64.json`, and select the ICD with `VK_ICD_FILENAMES` / `VK_DRIVER_FILES`
(see [docs/DEVICE-MT6983-MALI-G710.md](docs/DEVICE-MT6983-MALI-G710.md)). To build from source
instead, see [Building](#building).

For PanPlay/PanProbe use the upstream releases; they are outside this fork's tested scope.

## Tested devices

Upstream builds 115 to 122i (2026-10-29 to 2026-10-31) are upstream data, not re-run by this fork; raw data is in the upstream README, the `worklogs/` folders and [`docs/PERF-PROGRESS.md`](docs/PERF-PROGRESS.md). "Baseline" is build 116. The OnePlus Ace 2V row is this fork's local Mali-G710 validation.

| Arch | GPU | Device | How tested | PanProbe | PanPlay | Result vs build 116 |
|---|---|---|---|---|---|---|
| v6 | Mali-G72 MP18 | Galaxy S9 SM-G960F (starlte) | Firebase Test Lab | 41/41 | cube pass (122g) | D3D11 cube 96 vs 100 fps (-4 %), D3D9 equal |
| v7 | Mali-G52 MC2 | Galaxy A31 SM-A315N | Firebase Test Lab | 41/41 | cube pass (122g) | D3D11 cube -20 %, D3D9 -26 % on one run; not confirmed |
| v9 | Mali-G57 MC2 | Lenovo TB336FU | local | 41/41 | 1-9 pass | PanProbe much faster; see `docs/PERF-PROGRESS.md` |
| v9 | Mali-G78 | Pixel 6a (bluejay) | Firebase Test Lab | 41/41, 146.7 s vs 155.9 s | pass (122g/122h) | cube equal; D3D10, FL 10_0 to 11_1, D3D12 pass |
| v10 | Mali-G710 MC10 | OnePlus Ace 2V (PHP110) | local (Termux + proot Ubuntu 24.04, glibc ICD) | not tested | not tested | fork glibc validation: `vulkaninfo` Mali-G710 MC10; `vkmark` ~388-463 vs lavapipe ~90; Zink/XFCE desktop; box64 games (see below) |
| v10 | Mali-G710 MC7 | Pixel 7 (panther) | Firebase Test Lab | 41/41 (116c, 122e/g) | cube pass (122g) | D3D11 cube -11 % on one run; not confirmed |
| v11 | Mali-G615 MC6 | Poco X6 Pro | local | 41/41 cold and warm | all passes | 122g: D3D11 cube 686 vs 505 fps (+36 %), FL 10_0 to 11_1 +45 to +80 %, D3D10 +58 %, D3D12 +27 to +50 %, cold BC decode 540 vs 5027 ms |
| v12 | Immortalis-G720 MC12 | Galaxy Tab S10 Ultra SM-X926B, SM-X920 | RTL | 41/41 | pass | 122h: D3D12 +7 %, PanProbe 8 % faster, FL fps within noise |
| v13 | Immortalis-G925 MC12 | Galaxy Tab S11 Ultra SM-X930 | RTL | 41/41 | pass | 122h: D3D11 cube +19 %, FL +11 to +17 %, D3D12 +13 %, PanProbe 9 % faster; gears equal on repeat runs |
| v14 | Mali-G1-Ultra | Galaxy Tab S12+ SM-X846B, S12 Ultra SM-X946B, S12 SM-X940 | RTL | 41/41 | scenarios 1-9 pass | 122i: equal to slightly faster, PanProbe 8 % faster (X940) |

Notes:
- "RTL" is Samsung Remote Test Lab. Firebase runs use Firebase Test Lab.
- Rows other than OnePlus Ace 2V are upstream data and were not re-run by this fork.
- Not every upstream build ran on every device. Some Firebase matrices came back invalid and were not retried (see `2026-10-31-ftl-122h-vs-116/results.md`).
- On v11 the first BC decode with a cold shader cache took about 5 s on build 116; build 122g brings it down to about 0.5 s.
- No fps comparison against the older RC4 release is claimed here.

## Community validation: Mali-G710 (MT6983, Termux + proot)

Tested on OnePlus Ace 2V (PHP110) (MediaTek MT6983 / Dimensity 9000, Mali-G710 MC10,
`0xa8620004`, PanVK arch v10, kbase UAPI 1.18) inside a proot Ubuntu 24.04
container with Termux:X11 + XFCE4. Build = Mesa `5a07217f` + universal
`g615-v11-csf` series + `jm-v7-wip` <= 0175 + `patches/local/` (`p0175`):

- `vulkaninfo --summary`: `deviceName = Mali-G710 MC10`, `driverName = panvk`, Vulkan 1.4.363
- `vkmark` (800x600): **~388-463** depending on run/desktop; with forced lavapipe
  (`VK_DRIVER_FILES=/usr/share/vulkan/icd.d/lvp_icd.json`) the same vkmark scores
  about **90** on this device (~4x difference, so the PanVK path is active).
- OpenGL through Zink: `zink Vulkan 1.4(Mali-G710 MC10 (MESA_PANVK))`;
  `glxgears` ~205-248 FPS; the XFCE4 desktop works.
- Zink texture memory blow-up fixed by `patches/local/002-panvk-disable-msrtss-for-zink.patch`
  (MSRTSS is no longer advertised); `patches/local/001-pan_kmod-bo-memory-limit.patch`
  hard-caps live pan_kmod BO bytes at 4 GiB by default (`PANVK_MEM_LIMIT_MB=<MiB>`
  override, `0` disables).
- Runtime note for x86_64 games: box64 0.4.5 + this driver runs Human Resource
  Machine and PlantsVsZombies on the same desktop; PvZ needs
  `BOX64_EMULATED_LIBS=libz.so.1:libSDL2-2.0.so.0` (box64's native SDL2 wrapper
  lacks `SDL_RWsize`, and native zlib's `inflateReset2` does not bridge x86
  callbacks).

See [docs/DEVICE-MT6983-MALI-G710.md](docs/DEVICE-MT6983-MALI-G710.md) for
build/runtime steps and exact commands.

## Known issues

- Upstream PanPlay/DXVK/vkd3d issues (for example DXVK black-face quirks or D3D12 feature-level
  limitations) are tracked upstream; this fork has not tested those paths.
- v15 is not fully supported (upstream limitation).
- Mali-G710 / kbase UAPI 1.18 logs `KBASE_IOCTL_MEM_ALLOC_EX failed ... trying KBASE_IOCTL_MEM_ALLOC`;
  this fallback is harmless.
- X11 WSI on this stack uses software readback; the first frames calibrate cached/uncached
  readback and may hitch briefly on a cold run.
- `compute` branch builds may need `PANVK_PLATFORMS` / `PANVK_CPP_LINK_ARGS` overrides in
  `scripts/build-android.sh`; they are intentionally not part of `main`.

## Building

### One-click glibc build (Mali-G710 / Termux + proot Ubuntu)

Inside the proot Ubuntu 24.04 container, from the repo root:

```sh
./scripts/build-glibc.sh --profile g615-v11-csf --jobs 4
```

The script:
1. fetches pinned Mesa `5a07217f` into `work/mesa` if missing (`scripts/fetch-mesa.sh`);
2. prepares the universal tree with `scripts/prepare-rc5-tree.sh` if
   `work/mesa/.panvk-patchlevel` is absent: 228 base-series patches +
   `jm-v7-wip` 0006..0175 (170) + `patches/local/` (2), committed per patch,
   writing `.panvk-patchlevel = p0175`;
3. configures/builds `build/linux-glibc` (incremental; `--clean` wipes only the
   build dir) and writes `dist/glibc-g615-v11-csf/libvulkan_panfrost.so` and
   `dist/glibc-g615-v11-csf/panfrost_icd.aarch64.json`;
4. runs static validation (`scripts/validate-binary.sh --abi glibc`).

`--mesa DIR` selects an already prepared tree; `--build-dir DIR` selects a
separate build directory (useful for testing a clean tree without touching
`build/linux-glibc`). Prerequisites: `clang` 18 + `lld`, `bison`, `flex`,
`llvm-config-18`, `ninja`, `python3`, `pkg-config`, Meson >= 1.4 (1.12.1 tested
via pip), plus X11/Wayland development headers for `-Dplatforms=x11,wayland`.

### Android Bionic + glibc via build-all.sh

With an Android NDK available (`$ANDROID_NDK_ROOT` or `/opt/android-sdk/ndk`):

```sh
./scripts/build-all.sh --profile g615-v11-csf --jobs 4
```

`build-all.sh` builds glibc first (which fetches/prepares `work/mesa`), then the
Android host codegen tools and the Bionic ICD (`build/android-bionic` ->
`dist/android-<profile>/`). Use `--skip-android` or `--skip-glibc` as needed.

### Manual steps (release tree / single-arch development)

```sh
./scripts/fetch-mesa.sh
./scripts/prepare-rc5-tree.sh --mesa work/mesa   # strict universal tree (p0175)
./scripts/bootstrap-host-tools.sh               # Android host codegen tools
./scripts/build-android.sh --profile g615-v11-csf --api 29
./scripts/validate-binary.sh --abi android dist/android-g615-v11-csf/libvulkan_panfrost.so
./scripts/package-android-adpkg.sh --profile g615-v11-csf
```

The release driver is one universal `.so` for v6 to v14, built from the tree that
`scripts/prepare-rc5-tree.sh` prepares (all patch families plus `patches/local/`
applied in strict mode). The per-arch profiles in `profiles/` (`g52-v7-jm`,
`g57-v9-jm`, `g610-v10-csf`, `g615-v11-csf`, `g720-v12-csf`) are for single-arch
development builds; `scripts/apply-patches.sh` is the lower-level worktree
patcher for those experiments. See [`docs/RELEASE.md`](docs/RELEASE.md) for the
release process used by upstream (including its app tags). This fork publishes glibc
releases as `g710-glibc-<date>` tags; see Releases. The exact Mesa commit is pinned in
`sources.lock`.

## Layout

```text
sources.lock          exact Mesa commit + reference repos (no moving branches)
profiles/             per-GPU Kbase profiles (arch/gpu-id/frontend/uapi)
patches/              qualified patch families + local/ Mali-G710 fixes
meson/                cross files (android-aarch64, linux-aarch64-native)
scripts/              fetch / patch / build / package / validate / release
tests/                kbase-probe, vulkan-smoke, compute, offscreen, ahb, ...
apps/                 upstream PanPlay (panvk-launcher) and PanProbe (panvk-test) sources (not built/tested by this fork)
docs/                 architecture, build, matrix, perf, runtime features, ...
worklogs/             device run logs and results
```

More: [`docs/RUNTIME-FEATURES.md`](docs/RUNTIME-FEATURES.md) (Vulkan features and extensions, what is and is not supported), [`docs/APP-COMPATIBILITY.md`](docs/APP-COMPATIBILITY.md), [`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md), [`CHANGELOG.md`](CHANGELOG.md).

## License

Mesa code remains under its upstream licenses (see `LICENSES/` and
`NOTICE.md`). Build/patch/test scaffolding in this repository is MIT unless
otherwise noted.

## Credits

This project builds on the work of many people. Thank you.

### Driver

- [Mesa](https://gitlab.freedesktop.org/mesa/mesa) / PanVK and Panfrost (MIT): the driver this project patches. Pinned commit in `sources.lock`.
- Arm `mali_kbase` UAPI headers (Linux kernel, GPL-2.0 WITH Linux-syscall-note): vendored, see `NOTICE.md`.
- [wonderkast02/panvk-g720-kbase-csf](https://github.com/wonderkast02/panvk-g720-kbase-csf): CSF / Valhall and 5th Gen reference (kmod backend, CSF lifecycle, AHB, sync, G720 tessellation).
- [LukeValen/panvk-mali-g52](https://github.com/LukeValen/panvk-mali-g52): JM / Bifrost reference.
- [Noysz/panvk-g99-jm](https://github.com/Noysz/panvk-g99-jm) (MIT): JM / Valhall v9 reference. Ported or used as reference in `jm-v9` 003 (multiview/layered, 0042/0048), 007 (resubmit reset, 0072), 008 (async submit events, 0068), 009 (multi-draw indirect, 0044/0039), 010 (robustness2, 0045/0071), 011-013 (XFB, GS and streams, clip/cull, 0060/0063-0066), 014 (tessellation, 0062), 015 (multiViewport, 0066), 016 (queries, 0067) and 018 (per-sample shading and VMR, 0059).
- [FristOneRR-Panvk-Source](https://github.com/FristOneRR-Admin/FristOneRR-Panvk-Source) (Mesa MIT headers): base of the JM kbase submission and v9 JM backend (`jm-v9` 001/002).
- [bmdhacks/malisx2](https://github.com/bmdhacks/malisx2) (MIT): v9 id table (`jm-v9` 021) and kbase JM fixes: atom layout probe, fault propagation, teardown wait (022) and tiler heap commit (023).
- [JimVulkan/mali-panvk](https://github.com/JimVulkan/mali-panvk) (MIT): fill mode reference (`jm-v9` 019).
- Upstream Mesa merge requests [!43414](https://gitlab.freedesktop.org/mesa/mesa/-/merge_requests/43414) (G68 model row), [!37969](https://gitlab.freedesktop.org/mesa/mesa/-/merge_requests/37969) (poly_heap on JM) and [!44535](https://gitlab.freedesktop.org/mesa/mesa/-/merge_requests/44535) (kraid on all Valhall GPUs): v9 references.
- [m8l8th814n-eng/mesa-gs101](https://github.com/m8l8th814n-eng/mesa-gs101): G77/G78 model rows and the G78 transaction elimination finding (facts only, no code; `jm-v9` 021).
- faux123: release notes reporting that cleaning the cache of imported memory before submit fixes black dashes in 32-bit DXVK games (fact only; `jm-v9` 024).
- [nangitagamer777-art/PanVK-kbase](https://github.com/nangitagamer777-art/PanVK-kbase) and [Panvk_Kmod](https://github.com/nangitagamer777-art/Panvk_Kmod): implementation history and secondary reference.
- [GunaCharanTeja/panvk-kbase-android](https://github.com/GunaCharanTeja/panvk-kbase-android) (MIT): the cheap BC3 alpha / BC4 / BC5 endpoint-pair-table encoders and the BC1-to-ETC2 encoder ideas ported (adapted, not copied wholesale) into `csf-v11` 206 for the RC5 bc4 BC mode.
- [leegao/bcn_layer](https://github.com/leegao/bcn_layer) (MIT) with libGPUCounters, and [leegao/mesa-funnymdzz](https://github.com/leegao/mesa-funnymdzz): BCn compatibility and secondary references.
- [Khronos](https://www.khronos.org/) Vulkan headers, registry and [VK-GL-CTS](https://github.com/KhronosGroup/VK-GL-CTS): API definitions and conformance testing.

### PanPlay

- [Winlator](https://github.com/brunodev85/winlator) (LGPL-2.1): built-in X server, renderer and touchpad view (vendored in `apps/panvk-launcher/third_party/winlator`).
- [Wine](https://gitlab.winehq.org/wine/wine) (LGPL-2.1-or-later) and Valve's [Proton](https://github.com/ValveSoftware/Proton), via the [GameNative proton-wine](https://github.com/GameNative/proton-wine) arm64ec build. Wine 11.19 `d3dcompiler_43` / `wined3d` (with vkd3d-shader) as the HLSL compiler fix.
- [GameNative](https://github.com/GameNative): `imagefs_bionic` Android userland for Wine.
- [FEX-Emu](https://github.com/FEX-Emu/FEX) (MIT): x86 / x86-64 emulation (ARM64EC and WoW64).
- [DXVK](https://github.com/doitsujin/dxvk) (Zlib): Direct3D 8/9/10/11 to Vulkan.
- [vkd3d-proton](https://github.com/HansKristian-Work/vkd3d-proton) (LGPL-2.1): Direct3D 12 to Vulkan.
- [cnc-ddraw](https://github.com/FunkyFr3sh/cnc-ddraw) (MIT): DirectDraw renderer for old games.
- Microsoft Visual C++ Redistributable (MFC140, VCOMP140): redistributed under Microsoft's redistribution terms.
- [llvm-mingw](https://github.com/mstorsjo/llvm-mingw): Windows cross toolchain for FEX, DXVK and vkd3d-proton.
- [Apache Commons Compress](https://commons.apache.org/proper/commons-compress/) (Apache-2.0), [XZ for Java](https://tukaani.org/xz/java.html) (0BSD) and [zstd-jni](https://github.com/luben/zstd-jni) (BSD-2-Clause): archive unpacking.

### PanProbe and both apps

- [Android Jetpack / AndroidX and Jetpack Compose](https://developer.android.com/jetpack) (Apache-2.0): app UI.
- Android NDK and the Vulkan loader on Android: native test runner and Vulkan info.

Full license notices: `NOTICE.md`, `LICENSES/` and `apps/panvk-launcher/app/src/main/assets/components-NOTICE.txt`.
