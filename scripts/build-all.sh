#!/bin/sh
# build-all.sh — one-click build driver for a profile
# Usage: ./scripts/build-all.sh --profile g615-v11-csf [--jobs N]
#          [--skip-glibc] [--skip-android]
# glibc is built first: it also fetches/prepares work/mesa (Mesa pin + universal
# series + jm-v7-wip <= 0175 + patches/local) if needed. Android is skipped when
# --skip-android is given or when no Android NDK is found.
set -eu
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
PROFILE=""; JOBS=""; SKIP_GLIBC=0; SKIP_ANDROID=0
while [ $# -gt 0 ]; do case "$1" in
  --profile) PROFILE="$2"; shift 2;;
  --jobs) JOBS="$2"; shift 2;;
  --skip-glibc) SKIP_GLIBC=1; shift;;
  --skip-android) SKIP_ANDROID=1; shift;;
  *) echo "usage: build-all.sh --profile <p> [--jobs N] [--skip-glibc] [--skip-android]" >&2; exit 2;;
esac; done
[ -n "$PROFILE" ] || { echo "--profile required" >&2; exit 2; }
[ -n "$JOBS" ] || JOBS="${PANVK_JOBS:-$(nproc 2>/dev/null || echo 2)}"

if [ "$SKIP_GLIBC" = 0 ]; then
  "$ROOT/scripts/build-glibc.sh" --profile "$PROFILE" --jobs "$JOBS"
fi

if [ "$SKIP_ANDROID" = 0 ]; then
  NDK="${ANDROID_NDK_ROOT:-${ANDROID_HOME:-/opt/android-sdk}/ndk}"
  if ! ls -d "$NDK"/*/toolchains/llvm/prebuilt/linux-*/bin "$NDK"/toolchains/llvm/prebuilt/linux-*/bin >/dev/null 2>&1; then
    echo "WARN: Android NDK not found under $NDK; skipping Android build (use --skip-android to silence)" >&2
  else
    MESA="${MESA:-$ROOT/work/mesa}" "$ROOT/scripts/bootstrap-host-tools.sh" --mesa "${MESA:-$ROOT/work/mesa}" --out "$ROOT/build/host-tools"
    "$ROOT/scripts/build-android.sh" --profile "$PROFILE" --ndk "$NDK"
  fi
fi
echo "OK build-all profile=$PROFILE"
