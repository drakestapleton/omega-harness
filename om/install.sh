#!/bin/sh
# SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
# Atomic macOS installer for pure seeded-Omega q36-chat.
set -eu

OM_ROOT="$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)"
SRC_BIN="$OM_ROOT/bin/q36-chat"
DEST_DIR="${Q36_INSTALL_DIR:-$HOME/.local/bin}"
DEST_BIN="$DEST_DIR/q36-chat"

if [ ! -x "$SRC_BIN" ]; then
  sh "$OM_ROOT/build.sh" q36-chat
fi

if [ ! -x "$SRC_BIN" ]; then
  echo "ERROR: built binary missing or not executable at $SRC_BIN" >&2
  exit 1
fi

mkdir -p "$DEST_DIR"
TMP_BIN="${DEST_BIN}.tmp.$$"
cp "$SRC_BIN" "$TMP_BIN"
chmod +x "$TMP_BIN"
codesign --force --sign - "$TMP_BIN" >/dev/null 2>&1
mv -f "$TMP_BIN" "$DEST_BIN"
echo "INSTALLED $DEST_BIN ($(stat -f%z "$DEST_BIN") bytes)"
