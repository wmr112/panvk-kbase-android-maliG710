#!/bin/sh
# build-glibc.sh — one-click ARM64 glibc PanVK ICD build
#
# On an aarch64 host (Termux + proot Ubuntu, NativeCode / Bachata):
#   1. fetches the pinned Mesa commit into work/mesa if missing
#   2. prepares the universal patched tree (prepare-rc5-tree.sh: base series +
#      jm-v7-wip <= 0175 + patches/local/*.patch) if .panvk-patchlevel is missing
#   3. configures/builds build/linux-glibc and installs the result into
#      dist/glibc-<profile>/
#
# On non-aarch64 hosts the prepared tree is shipped to a device chroot via ADB
# (--serial / --chroot-wrapper), as before.
#
# Usage: ./scripts/build-glibc.sh --profile g615-v11-csf [--jobs N] [--clean]
#        [--mesa DIR] [--build-dir DIR] [--serial S] [--device-root DIR]
#        [--chroot-wrapper PATH]
set -eu
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
PROFILE=""
CLEAN=0
JOBS="${PANVK_JOBS:-$(nproc 2>/dev/null || echo 2)}"
MESA="${MESA:-$ROOT/work/mesa}"
BDIR="${BDIR:-$ROOT/build/linux-glibc}"
SERIAL="${ANDROID_SERIAL:-}"
DEVICE_ROOT="/tmp/panvk-glibc"
CHROOT_WRAPPER="/data/local/tmp/nativecode_chroot.sh"
while [ $# -gt 0 ]; do
  case "$1" in
    --profile) PROFILE="$2"; shift 2;;
    --jobs) JOBS="$2"; shift 2;;
    --clean) CLEAN=1; shift 1;;
    --mesa) MESA="$2"; shift 2;;
    --build-dir) BDIR="$2"; shift 2;;
    --serial) SERIAL="$2"; shift 2;;
    --device-root) DEVICE_ROOT="$2"; shift 2;;
    --chroot-wrapper) CHROOT_WRAPPER="$2"; shift 2;;
    *) echo "unknown $1" >&2; exit 2;;
  esac
done
[ -n "$PROFILE" ] || { echo "--profile required" >&2; exit 2; }
[ -f "$ROOT/profiles/$PROFILE.json" ] || { echo "unknown profile: $PROFILE" >&2; exit 2; }
case "$JOBS" in ''|*[!0-9]*|0) echo "--jobs must be a positive integer" >&2; exit 2;; esac
MESA_PIN="$(python3 -c "import json;print(json.load(open('$ROOT/sources.lock'))['mesaCommit'])")"
PATCH_ID="$(python3 "$ROOT/scripts/compute-patch-series-id.py" --profile "$PROFILE" --bare)"
SOURCE_ID="${MESA_PIN}-${PATCH_ID}"
DDIR="$ROOT/dist/glibc-$PROFILE"

# ---- 1. prepare Mesa tree (shared by aarch64 native and ADB device builds) ----
if [ ! -d "$MESA/.git" ]; then
  "$ROOT/scripts/fetch-mesa.sh" --mesa "$MESA"
fi
if [ ! -f "$MESA/.panvk-patchlevel" ]; then
  if [ -n "$(git -C "$MESA" status --porcelain 2>/dev/null)" ]; then
    echo "BUILD-FAIL: $MESA has no .panvk-patchlevel and is not clean; run scripts/fetch-mesa.sh first" >&2
    exit 1
  fi
  echo "[*] Preparing universal Mesa tree in $MESA ..."
  "$ROOT/scripts/prepare-rc5-tree.sh" --mesa "$MESA" --base "$MESA_PIN"
fi
# If the pinned commit object is present in this repo, make sure it is an ancestor of HEAD.
if git -C "$MESA" cat-file -e "$MESA_PIN^{commit}" 2>/dev/null; then
  git -C "$MESA" merge-base --is-ancestor "$MESA_PIN" HEAD || {
    echo "BUILD-FAIL: $MESA HEAD does not contain pinned Mesa $MESA_PIN" >&2; exit 1; }
fi
echo "[*] Using Mesa tree: $MESA (patchlevel $(cat "$MESA/.panvk-patchlevel" 2>/dev/null || echo '?'))"

mkdir -p "$DDIR"

if [ "$(uname -m)" = "aarch64" ]; then
  # ---- 2. native aarch64 glibc build ----
  if [ "$CLEAN" = "1" ]; then
    rm -rf "$BDIR"
  fi
  if [ ! -f "$BDIR/build.ninja" ]; then
    echo "[*] Configuring $BDIR ..."
    meson setup "$BDIR" "$MESA" \
      --native-file "$ROOT/meson/linux-aarch64-native.ini" \
      -Dbuildtype=release \
      -Dplatforms=x11,wayland \
      -Dgallium-drivers= \
      -Dvulkan-drivers=panfrost \
      -Dpanfrost-kmds=kbase \
      -Degl=disabled -Dgles1=disabled -Dgles2=disabled -Dopengl=false \
      -Dglx=disabled -Dgbm=disabled -Dzstd=disabled -Dlibunwind=disabled
  fi
  echo "[*] Building with ninja -j$JOBS ..."
  ninja -j"$JOBS" -C "$BDIR"
  SO="$(find "$BDIR" -name libvulkan_panfrost.so | head -n1)"
  [ -n "$SO" ] || { echo "BUILD-FAIL: ICD missing from $BDIR" >&2; exit 1; }
  cp "$SO" "$DDIR/libvulkan_panfrost.so"
  ICD="$(find "$BDIR" -name 'panfrost_icd.*.json' | head -n1)"
  [ -n "$ICD" ] || { echo "BUILD-FAIL: ICD manifest missing from $BDIR" >&2; exit 1; }
  cp "$ICD" "$DDIR/panfrost_icd.aarch64.json"
else
  # ---- 2. non-aarch64 host: dispatch build to a device chroot via ADB ----
  [ -n "$SERIAL" ] || { echo "--serial required for device build" >&2; exit 2; }
  SRC="$DEVICE_ROOT/$SOURCE_ID/mesa"
  RBDIR="$DEVICE_ROOT/$SOURCE_ID/build"
  ARCHIVE="$ROOT/build/mesa-$SOURCE_ID.tar.gz"
  DEVICE_ARCHIVE="/data/local/tmp/chrootAlpine$DEVICE_ROOT/$(basename "$ARCHIVE")"
  mkdir -p "$ROOT/build"
  tar --exclude=.git --sort=name --mtime='UTC 1970-01-01' --owner=0 --group=0 --numeric-owner \
    -C "$MESA" -czf "$ARCHIVE" .
  ARCHIVE_SHA="$(sha256sum "$ARCHIVE" | cut -d' ' -f1)"
  echo "Host is $(uname -m), dispatching isolated glibc build on device chroot via ADB..."
  adb -s "$SERIAL" shell "mkdir -p /data/local/tmp/chrootAlpine$DEVICE_ROOT"
  adb -s "$SERIAL" push --sync "$ARCHIVE" "$DEVICE_ARCHIVE"
  adb -s "$SERIAL" shell "$CHROOT_WRAPPER sh --user root -- 'set -eu; test \"\$(sha256sum \"$DEVICE_ROOT/$(basename "$ARCHIVE")\" | cut -d\" \" -f1)\" = \"$ARCHIVE_SHA\"; rm -rf \"$SRC\"; mkdir -p \"$SRC\"; tar -xzf \"$DEVICE_ROOT/$(basename "$ARCHIVE")\" -C \"$SRC\"'"
  if [ "$CLEAN" = "1" ]; then
    adb -s "$SERIAL" shell "$CHROOT_WRAPPER sh --user root -- 'rm -rf \"$RBDIR\"'"
  fi
  echo "Configuring and building in chroot..."
  adb -s "$SERIAL" shell "$CHROOT_WRAPPER sh --user root -- '
    if [ ! -f \"$RBDIR/build.ninja\" ]; then
      meson setup \"$RBDIR\" \"$SRC\" \
        -Dbuildtype=release \
        -Dplatforms=x11,wayland \
        -Dgallium-drivers= \
        -Dvulkan-drivers=panfrost \
        -Dpanfrost-kmds=kbase \
        -Degl=disabled -Dgles1=disabled -Dgles2=disabled -Dopengl=false \
        -Dglx=disabled -Dgbm=disabled -Dzstd=disabled -Dlibunwind=disabled
    fi
    ninja -j$JOBS -C \"$RBDIR\"
  '"
  echo "Pulling built glibc ICD..."
  adb -s "$SERIAL" pull "/data/local/tmp/chrootAlpine$RBDIR/src/panfrost/vulkan/libvulkan_panfrost.so" "$DDIR/libvulkan_panfrost.so"
  adb -s "$SERIAL" pull "/data/local/tmp/chrootAlpine$RBDIR/src/panfrost/vulkan/panfrost_icd.aarch64.json" "$DDIR/panfrost_icd.aarch64.json"
fi

# ---- 3. static validation ----
SO="$DDIR/libvulkan_panfrost.so"
[ -f "$SO" ] || { echo "BUILD-FAIL: $SO not found" >&2; exit 1; }
[ -s "$DDIR/panfrost_icd.aarch64.json" ] || { echo "BUILD-FAIL: ICD manifest missing" >&2; exit 1; }
file "$SO" | grep -q 'ELF 64-bit.*ARM aarch64' || {
  echo "BUILD-FAIL: ICD is not AArch64 ELF" >&2; exit 1;
}
readelf --version-info "$SO" | grep -q 'GLIBC_' || {
  echo "BUILD-FAIL: ICD is not glibc-linked" >&2; exit 1;
}

# Static verification of kbase symbols
if readelf -s "$SO" 2>/dev/null | grep -q "kbase_kmod_ops"; then
  echo "VERIFIED: kbase_kmod_ops present in $SO"
elif strings "$SO" | grep -q "kbase_kmod"; then
  echo "VERIFIED: kbase_kmod present in $SO"
else
  echo "FAIL: kbase symbols missing in $SO" >&2
  exit 1
fi

if readelf -s "$SO" 2>/dev/null | grep -E "(panfrost_kmod|panthor_kmod)"; then
  echo "FAIL: unexpected panfrost/panthor symbols found in $SO" >&2
  exit 1
fi

if [ -x "$ROOT/scripts/validate-binary.sh" ]; then
  "$ROOT/scripts/validate-binary.sh" --abi glibc "$SO" >/dev/null || {
    echo "BUILD-FAIL: validate-binary.sh failed" >&2; exit 1; }
fi

echo "OK glibc build complete: $SO"
echo "OK ICD manifest: $DDIR/panfrost_icd.aarch64.json"
