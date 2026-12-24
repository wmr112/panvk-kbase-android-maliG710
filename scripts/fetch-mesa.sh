#!/bin/sh
# fetch-mesa.sh — fetch the exact pinned Mesa commit from sources.lock
# Uses a shallow single-commit fetch instead of cloning the whole Mesa history.
# Usage: ./scripts/fetch-mesa.sh [--work DIR] [--mesa DIR] [--checkout-only]
set -eu
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
WORK="$ROOT/work"; MESA_DIR=""; CHECKOUT_ONLY=0
while [ $# -gt 0 ]; do case "$1" in
  --work) WORK="$2"; shift 2;;
  --mesa) MESA_DIR="$2"; shift 2;;
  --checkout-only) CHECKOUT_ONLY=1; shift;;
  -*) echo "unknown arg $1" >&2; exit 2;;
  *) WORK="$1"; shift;;
esac; done
MESA_DIR="${MESA_DIR:-$WORK/mesa}"
REPO="$(python3 -c "import json;print(json.load(open('$ROOT/sources.lock'))['mesaRepo'])")"
COMMIT="$(python3 -c "import json;print(json.load(open('$ROOT/sources.lock'))['mesaCommit'])")"
mkdir -p "$(dirname "$MESA_DIR")"
if [ ! -d "$MESA_DIR/.git" ]; then
  git init -q "$MESA_DIR"
fi
if ! git -C "$MESA_DIR" remote get-url origin >/dev/null 2>&1; then
  git -C "$MESA_DIR" remote add origin "$REPO"
fi
if [ "$(git -C "$MESA_DIR" remote get-url origin)" != "$REPO" ]; then
  git -C "$MESA_DIR" remote set-url origin "$REPO"
fi
if [ "$CHECKOUT_ONLY" = 0 ] && ! git -C "$MESA_DIR" cat-file -e "$COMMIT^{commit}" 2>/dev/null; then
  echo "[*] fetching Mesa $COMMIT from $REPO ..." >&2
  git -C "$MESA_DIR" fetch --depth 1 origin "$COMMIT"
fi
git -C "$MESA_DIR" cat-file -e "$COMMIT^{commit}" 2>/dev/null || {
  echo "Mesa commit $COMMIT not present in $MESA_DIR (run without --checkout-only)" >&2; exit 1; }
git -C "$MESA_DIR" checkout --force --detach "$COMMIT"
git -C "$MESA_DIR" reset --hard "$COMMIT"
git -C "$MESA_DIR" clean -fdq -- src/ meson.build meson.options || true
rm -f "$MESA_DIR/.panvk-patchlevel"
echo "OK mesa=$COMMIT dir=$MESA_DIR"
