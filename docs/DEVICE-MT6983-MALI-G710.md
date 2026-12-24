# Mali-G710 (MediaTek MT6983) on Termux + proot Ubuntu + XFCE

Validated on 2026-12-20 .. 2026-12-24 with Mesa `5a07217f` + the
`g615-v11-csf` base series (228 patches) + `jm-v7-wip` <= 0175 (170 patches) +
`patches/local/` (2 patches), i.e. `.panvk-patchlevel = p0175`. This is the
glibc (`linux-aarch64-native`) build running inside a proot Ubuntu 24.04
container on a Termux Android phone.

## Device

| Item | Value |
|---|---|
| Phone | OnePlus Ace 2V (PHP110) |
| SoC | MediaTek MT6983 (Dimensity 9000) |
| GPU | Mali-G710 MC10, `gpu_id 0xa8620004` (PanVK arch v10, CSF) |
| Kernel | `5.10.246-android12-9`, `mali_kbase` UAPI 1.18 |
| Runtime | Termux + proot Ubuntu 24.04.5 LTS, glibc 2.39 |
| Display | Termux:X11 (`termux-x11 :0`) + XFCE 4.18 |

## One-click build (glibc)

From the repository root inside the proot Ubuntu 24.04 container:

```sh
./scripts/build-glibc.sh --profile g615-v11-csf --jobs 4
```

What the script does:

1. If `work/mesa` is missing, `scripts/fetch-mesa.sh` creates it and fetches
   the pinned Mesa commit (`5a07217f034b3e50d8c7c7794f97a2df1742613b`) with a
   shallow single-commit fetch.
2. If `work/mesa/.panvk-patchlevel` is missing, `scripts/prepare-rc5-tree.sh`
   prepares the strict universal tree:
   - base series in `apply-patches.sh` order (common, android, kbase-common,
     app-loader, wsi, csf, csf-v11 <= 233, jm-v9, jm-v7 = 228 patches), one
     commit per patch;
   - `git am` of `patches/jm-v7-wip` 0006..0175 (170 patches);
   - `patches/local/` (001 BO memory cap, 002 disable MSRTSS; 2 patches);
   - writes `.panvk-patchlevel = p0175`.
3. Configures `build/linux-glibc` if needed and runs
   `ninja -j<jobs> -C build/linux-glibc`. Existing build directories are reused
   incrementally; `--clean` removes only the build directory.
4. Copies the ICD and manifest to `dist/glibc-g615-v11-csf/`:
   - `libvulkan_panfrost.so`
   - `panfrost_icd.aarch64.json`
   and runs static validation (`scripts/validate-binary.sh --abi glibc`).

Options: `--mesa DIR` (already prepared tree), `--build-dir DIR`, `--jobs N`,
`--clean`. `MESA` / `BDIR` environment variables work too.

> To test a clean prepared tree without touching `build/linux-glibc`, pass a
> separate tree/build dir, e.g.
> `./scripts/build-glibc.sh --profile g615-v11-csf --mesa work/mesa-clean --build-dir build/linux-glibc-clean --jobs 4`.

`scripts/build-all.sh --profile g615-v11-csf --jobs 4` runs the glibc build
first (which prepares `work/mesa`), then builds host codegen tools and the
Android Bionic ICD when an NDK is found (`--skip-android` / `--skip-glibc` are
available).

Prerequisites (Ubuntu 24.04 container):

- `clang` 18 + `lld`, `bison`, `flex`, `llvm-config-18`, `ninja`, `python3`,
  `pkg-config`
- Meson >= 1.4 (1.12.1 installed via pip works; Ubuntu 24.04 ships 1.3.2 which
  is too old)
- X11/Wayland development headers for `-Dplatforms=x11,wayland`
- Termux side: `git` and `python3` for `fetch-mesa.sh` / `prepare-rc5-tree.sh`

## Manual build (same result)

1. Prepare the Mesa tree:
   ```sh
   ./scripts/fetch-mesa.sh
   ./scripts/prepare-rc5-tree.sh --mesa work/mesa
   ```
   `prepare-rc5-tree.sh` requires `work/mesa` to be clean at Mesa `5a07217f`;
   it applies the whole series strictly and fails on any offset, fuzz or
   conflict. Do not use the plain `git apply` loop with an enclosing
   repository: `work/mesa` must be its own git repository.
2. Build native glibc ICD:
   ```sh
   meson setup build/linux-glibc work/mesa \
     --native-file meson/linux-aarch64-native.ini \
     -Dbuildtype=release -Dplatforms=x11,wayland \
     -Dgallium-drivers= -Dvulkan-drivers=panfrost \
     -Dpanfrost-kmds=kbase \
     -Degl=disabled -Dgles1=disabled -Dgles2=disabled -Dopengl=false \
     -Dglx=disabled -Dgbm=disabled -Dzstd=disabled -Dlibunwind=disabled
   ninja -C build/linux-glibc -j4
   ```
   This produces `build/linux-glibc/src/panfrost/vulkan/libvulkan_panfrost.so`
   and `panfrost_icd.aarch64.json`. `scripts/build-glibc.sh` does the same
   non-interactively and copies both into `dist/glibc-g615-v11-csf/`.
3. Static check:
   ```sh
   ./scripts/validate-binary.sh --abi glibc dist/glibc-g615-v11-csf/libvulkan_panfrost.so
   ```

## Runtime

Install the built ICD into the container:

```sh
install -m 755 dist/glibc-g615-v11-csf/libvulkan_panfrost.so \
  /usr/local/lib/aarch64-linux-gnu/
install -m 644 dist/glibc-g615-v11-csf/panfrost_icd.aarch64.json \
  /usr/share/vulkan/icd.d/panvk-kbase-mali-g710.json
```

The generated manifest contains
`"library_path": "/usr/local/lib/aarch64-linux-gnu/libvulkan_panfrost.so"`, so
either install the `.so` there or edit `library_path` to match your location.

`/dev/mali0` is directly openable (`O_RDWR`) both from Termux and inside the
proot container, so no root/vendor-driver replacement is needed.

```sh
export VK_ICD_FILENAMES=/path/to/panfrost_icd.aarch64.json
export VK_DRIVER_FILES=$VK_ICD_FILENAMES
unset LD_LIBRARY_PATH LD_PRELOAD
vulkaninfo --summary
```

Results:

```
deviceName = Mali-G710 MC10
deviceID   = 0xa8620004
driverName = panvk
driverInfo = Mesa 26.3.0-devel (git-..., p0175, ...)
apiVersion = 1.4.363
```

- `vkmark --winsys xcb` (800x600): **388-463** depending on run/desktop.
  Same-device comparison with forced lavapipe
  (`VK_DRIVER_FILES=/usr/share/vulkan/icd.d/lvp_icd.json`) scores about **90**,
  so the PanVK path is roughly 4x software Vulkan.
- OpenGL through Zink:
  ```sh
  export MESA_LOADER_DRIVER_OVERRIDE=zink
  export GALLIUM_DRIVER=zink
  glxinfo -B   # zink Vulkan 1.4(Mali-G710 MC10 (MESA_PANVK)), Accelerated: yes
  ```
  `glxgears` runs at ~205-248 FPS.
- XFCE4 inside proot Ubuntu:
  ```sh
  proot-distro login ubuntu --shared-tmp --user <user> -- bash -c '
    export DISPLAY=:0
    export VK_ICD_FILENAMES=/path/to/panfrost_icd.aarch64.json
    export VK_DRIVER_FILES=$VK_ICD_FILENAMES
    export MESA_LOADER_DRIVER_OVERRIDE=zink
    export GALLIUM_DRIVER=zink
    export PULSE_SERVER=tcp:127.0.0.1:4713
    unset LD_LIBRARY_PATH LD_PRELOAD
    dbus-launch --exit-with-session startxfce4
  '
  ```
  `--shared-tmp` is needed so `/tmp/.X11-unix/X0` from Termux:X11 is visible
  in the container.

## Notes / known issues

- Do **not** start `termux-x11` with `-disable-dri3` for the PanVK/Zink path:
  `xdpyinfo` then reports `DRI3 not available` and `glxinfo` fails with
  `couldn't find RGB GLX visual or fbconfig`. Start it as `termux-x11 :0`.
- UAPI 1.18 logs a harmless fallback:
  `KBASE_IOCTL_MEM_ALLOC_EX failed: Inappropriate ioctl for device; trying KBASE_IOCTL_MEM_ALLOC`.
- X11 WSI uses `sw readback`; the first scene calibrates cached/uncached readback
  for 8 frames, which causes a short initial hitch on a cold run.
- LÖVE/OpenGL games (e.g. Kingdom Rush aarch64 AppImage, extracted because FUSE
  is unavailable in proot) render correctly; a static main menu is not a frozen
  frame.
- Container audio may print ALSA `Could not open device` if PulseAudio is not
  mapped to the container (`PULSE_SERVER=tcp:127.0.0.1:4713`).
- Mesa's `llvmpipe`/lavapipe is still enumerated by the Vulkan loader even when
  the desktop is started with software GL env vars (`GALLIUM_DRIVER=llvmpipe`,
  `LIBGL_ALWAYS_SOFTWARE=1` only affect GL/EGL). To force software Vulkan for one
  command use `VK_DRIVER_FILES=/usr/share/vulkan/icd.d/lvp_icd.json`; to make the
  whole desktop software-only, export that in the session as well.

## Local fixes for Zink memory blow-up and BO cap (2026-12-21)

On Slay the Spire with system Mesa Zink, Zink sets
`VK_IMAGE_CREATE_MULTISAMPLED_RENDER_TO_SINGLE_SAMPLED_BIT_EXT` on every
single-sampled image whenever PanVK advertises
`VK_EXT_multisampled_render_to_single_sampled`. PanVK then creates and counts
2x/4x/8x/16x companion images (`ms_imgs`), inflating a 16 MiB 2048x2048 RGBA
texture to about 496 MiB; four textures consumed ~1.9 GiB and total
`VkDeviceMemory` reached 6+ GiB, triggering the Android LMK kill of Termux.

Two patches under `patches/local/` record the fix and are applied automatically
by `prepare-rc5-tree.sh` (and therefore by `build-glibc.sh`) after
`jm-v7-wip`:

- `001-pan_kmod-bo-memory-limit.patch`: hard cap on total live `pan_kmod` BO
  bytes. Default 4 GiB; override with `PANVK_MEM_LIMIT_MB=<MiB>`, `0`
  disables. Over-limit allocations return OOM to the application instead of
  starving the whole system.
- `002-panvk-disable-msrtss-for-zink.patch`: stop advertising
  `VK_EXT_multisampled_render_to_single_sampled` and its feature.

With the fixes, Slay the Spire `VkDeviceMemory` drops from 6+ GiB to ~870 MiB
and the game reaches its main menu. For a manual `git apply` build, apply the
two files after `jm-v7-wip`:

```sh
git -C work/mesa apply patches/local/001-pan_kmod-bo-memory-limit.patch
git -C work/mesa apply patches/local/002-panvk-disable-msrtss-for-zink.patch
```

## x86_64 games via box64 (runtime note)

The glibc ICD also works under box64 0.4.5 on the same Zink/PanVK desktop:

- Human Resource Machine (`box64 /opt/HumanResourceMachine/HumanResourceMachine.bin.x86_64`)
  starts and runs from the tested tree; Plants vs. Zombies
  (`box64 /opt/PlantsVsZombies/usr/bin/game/pvz-portable`) reaches the main menu.
- Ubuntu noble's box64 0.2.6 crashes early in its `glXGetProcAddressARB`
  wrapper; use box64 0.4.5 or newer.
- For PvZ, box64's native SDL2 wrapper lacks `SDL_RWsize`, and native zlib's
  `inflateReset2` does not bridge x86 allocation callbacks. Set
  `BOX64_EMULATED_LIBS=libz.so.1:libSDL2-2.0.so.0` (or add the same under
  `[pvz-portable]` in `/etc/box64.box64rc`) with an x86_64 `libz.so.1` present
  under `/usr/x86_64-linux-gnu/lib/`.
