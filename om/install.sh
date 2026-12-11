#!/bin/sh
# SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
# Atomic cross-platform installer for pure seeded-Omega omega CLI (Linux AArch64/x86_64 + Darwin ARM64).
set -eu

OM_ROOT="$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)"
SRC_BIN="$OM_ROOT/bin/omega"
DEST_DIR="${OMEGA_INSTALL_DIR:-${Q36_INSTALL_DIR:-$HOME/.local/bin}}"
DEST_OMEGA="$DEST_DIR/omega"
DEST_Q36="$DEST_DIR/q36-chat"
HOST_OS="$(uname -s)"

file_size() {
  if [ "$HOST_OS" = "Linux" ]; then
    stat -c%s "$1"
  else
    stat -f%z "$1"
  fi
}

if [ ! -x "$SRC_BIN" ]; then
  sh "$OM_ROOT/build.sh" omega
fi

if [ ! -x "$SRC_BIN" ]; then
  echo "ERROR: built binary missing or not executable at $SRC_BIN" >&2
  exit 1
fi

mkdir -p "$DEST_DIR"
TMP_BIN="${DEST_OMEGA}.tmp.$$"
cp "$SRC_BIN" "$TMP_BIN"
chmod +x "$TMP_BIN"
if [ "$HOST_OS" = "Darwin" ]; then
  codesign --force --sign - "$TMP_BIN" >/dev/null 2>&1
fi
mv -f "$TMP_BIN" "$DEST_OMEGA"

TMP_SYM="${DEST_Q36}.tmp.$$"
rm -f "$TMP_SYM"
ln -s omega "$TMP_SYM"
mv -f "$TMP_SYM" "$DEST_Q36"

echo "INSTALLED $DEST_OMEGA ($(file_size "$DEST_OMEGA") bytes, $HOST_OS) + symlink $DEST_Q36 -> omega"
