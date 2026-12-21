# Mali-G710 (MediaTek MT6983) on Termux + proot Ubuntu + XFCE

Verified on 2026-12-20 with Mesa `5a07217f` + the `g615-v11-csf` patch series +
`jm-v7-wip` (<= 0175). This is a glibc (`linux-aarch64-native`) build running
inside a proot Ubuntu 24.04 container on a Termux Android phone.

## Device

| Item | Value |
|---|---|
| Phone | OnePlus PHP110 |
| SoC | MediaTek MT6983 (Dimensity 9000) |
| GPU | Mali-G710 MC10, `gpu_id 0xa8620004` (PanVK arch v10, CSF) |
| Kernel | `5.10.246-android12-9`, `mali_kbase` UAPI 1.18 |
| Runtime | Termux + proot Ubuntu 24.04.5 LTS, glibc 2.39 |
| Display | Termux:X11 (`termux-x11 :0`) + XFCE 4.18 |

## Build

The universal patch series is selected with the `g615-v11-csf` profile; the
profile name is the upstream universal build profile, while runtime selection
uses the real `gpu_id` and picks v10 / Mali-G710. `profiles/g610-v10-csf.json`
is only a placeholder and has no `patches/csf-v10/` directory.

1. Extract Mesa `5a07217f034b3e50d8c7c7794f97a2df1742613b` into `work/mesa`.
   Make it its own git repository before applying patches (`git init`), otherwise
   `git -C work/mesa apply` resolves the enclosing project repository and skips
   every patch.
2. Apply the series strictly:
   ```sh
   ./scripts/apply-patches.sh --profile g615-v11-csf   # 228 patches
   ```
3. Apply `patches/jm-v7-wip` with `git am` (<= 0175, 170 patches). This is
   required: `csf-v11/226` references `gs_bo_pool` added by the jm-v7-wip series.
   Write `p0175` to `work/mesa/.panvk-patchlevel`.
4. In the Ubuntu container:
   - `meson` >= 1.4 is required (1.12.1 via pip works; Ubuntu 24.04 ships 1.3.2).
   - `clang` 18, `bison`, `flex`, `lld`, `llvm-config` 18.
   - Configure with the same options as `scripts/build-glibc.sh`:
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
   - Install `build/linux-glibc/src/panfrost/vulkan/libvulkan_panfrost.so`
     to `/usr/local/lib/aarch64-linux-gnu/` and copy the generated
     `panfrost_icd.aarch64.json`.

## Runtime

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

- `vkmark --winsys xcb` (all 7 scenes, 800x600): Score 463
  (vertex 484, texture 630, shading 454, effect2d 489, desktop 386, cube 424, clear 377).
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

## Local fixes for Zink memory blow-up (2026-12-21)

On Slay the Spire with system Mesa Zink, Zink sets
`VK_IMAGE_CREATE_MULTISAMPLED_RENDER_TO_SINGLE_SAMPLED_BIT_EXT` on every
single-sampled image whenever PanVK advertises
`VK_EXT_multisampled_render_to_single_sampled`. PanVK then creates and counts
2x/4x/8x/16x companion images (`ms_imgs`), inflating a 16 MiB 2048x2048 RGBA
texture to about 496 MiB; four textures consumed ~1.9 GiB and total
`VkDeviceMemory` reached 6+ GiB, triggering the Android LMK kill of Termux.

Two local patches under `patches/local/` record the fix. Apply them after
`jm-v7-wip`:

```sh
git -C work/mesa apply patches/local/001-pan_kmod-bo-memory-limit.patch
git -C work/mesa apply patches/local/002-panvk-disable-msrtss-for-zink.patch
```

- `001-pan_kmod-bo-memory-limit.patch`: hard cap on total live `pan_kmod` BO
  bytes. Default 4 GiB; override with `PANVK_MEM_LIMIT_MB=<MiB>`, `0`
  disables. Over-limit allocations return OOM to the application instead of
  starving the whole system.
- `002-panvk-disable-msrtss-for-zink.patch`: stop advertising
  `VK_EXT_multisampled_render_to_single_sampled` and its feature. With the
  fix, Slay the Spire `VkDeviceMemory` drops from 6+ GiB to ~870 MiB and the
  game reaches its main menu.
