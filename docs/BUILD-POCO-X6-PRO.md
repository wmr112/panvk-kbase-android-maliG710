# Build on Poco X6 Pro (duchamp, Dimensity 8300-Ultra, G615)

Preferred: NativeCode AI -> ARM64 Alpaquita/glibc PRoot -> NDK cross compiler
(Bionic) + native compiler (glibc). Keep checkout + ccache on fast internal
storage (e.g. `/opt/panvk-build/` or app-private bind mount), never SAF/FUSE.

Prerequisites (PRoot): `ccache ninja git meson python clang` + Android NDK
(host has NDKs under `/opt/android-sdk/ndk/`; latest 30.0.14904198).
Meson must be >= 1.4 (Ubuntu 24.04's 1.3.2 is too old; pip 1.12.x works).

## One-click glibc build

```sh
./scripts/build-glibc.sh --profile g615-v11-csf --jobs 4
```

This fetches the pinned Mesa commit into `work/mesa` if missing, runs
`prepare-rc5-tree.sh` (the universal base series + `jm-v7-wip` <= 0175 +
`patches/local/`) when `work/mesa/.panvk-patchlevel` is absent, builds
`build/linux-glibc`, and copies the ICD + manifest to
`dist/glibc-g615-v11-csf/`. Add `--clean` to wipe only the build dir.

## Full / Android build

```sh
./scripts/build-all.sh --profile g615-v11-csf --jobs 4
```

`build-all.sh` runs the glibc build first (which prepares `work/mesa`), then
`bootstrap-host-tools.sh` and `build-android.sh` when an NDK is available. Use
`--skip-android` or `--skip-glibc` if only one side is needed.

Manual equivalent:

```sh
./scripts/fetch-mesa.sh
./scripts/prepare-rc5-tree.sh --mesa work/mesa   # strict universal tree (p0175)
./scripts/bootstrap-host-tools.sh
./scripts/build-android.sh --profile g615-v11-csf   # Bionic, minimal: PanVK + Kbase + Android WSI
./scripts/build-glibc.sh --profile g615-v11-csf     # glibc ICD, reuses work/mesa + build/linux-glibc
```

Incremental loop: `ninja -C build/android-bionic` (or `build/linux-glibc`) +
`ccache`; never full clean rebuild per patch; never build unrelated Gallium
drivers; no Zink in the Android app driver unless a consumer needs it.

Dev loop on rooted Poco: sync source -> build changed target -> package
locally -> static validate -> loader-test APK -> bounded Vulkan tests ->
save logs -> Samba S3 (Android gates pass) / NativeCode (glibc gates pass) ->
release candidate only after full gate set.
