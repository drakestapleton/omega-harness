#!/bin/sh
# SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
# install.sh: Atomically install omega-usage binaries, UI, sync script, and host supervisor units.
set -eu

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
BIN_DIR="$HOME/.local/bin"
SHARE_DIR="$HOME/.local/share/omega-usage"
STATE_DIR="$HOME/.local/state/omega-usage"

[ -x "$ROOT/bin/omega-usage-collect" ] || { echo "ERROR: build first ($ROOT/bin/omega-usage-collect missing)" >&2; exit 2; }
[ -x "$ROOT/bin/omega-usage-httpd" ] || { echo "ERROR: build first ($ROOT/bin/omega-usage-httpd missing)" >&2; exit 2; }

mkdir -p "$BIN_DIR" "$SHARE_DIR/ui/assets" "$STATE_DIR/local" "$STATE_DIR/peers" "$STATE_DIR/merged"
chmod 700 "$STATE_DIR" "$STATE_DIR/local" "$STATE_DIR/peers" "$STATE_DIR/merged"

install_exec() {
  src="$1"
  dst="$2"
  cp "$src" "$dst.tmp"
  chmod 755 "$dst.tmp"
  if [ "$(uname -s)" = "Darwin" ] && head -c 4 "$dst.tmp" | grep -q "." 2>/dev/null; then
    case "$dst" in
      *omega-usage-collect|*omega-usage-httpd)
        codesign --force --sign - "$dst.tmp" >/dev/null 2>&1 || true
        ;;
    esac
  fi
  mv -f "$dst.tmp" "$dst"
}

install_exec "$ROOT/bin/omega-usage-collect" "$BIN_DIR/omega-usage-collect"
install_exec "$ROOT/bin/omega-usage-httpd" "$BIN_DIR/omega-usage-httpd"
install_exec "$ROOT/deploy/omega-usage-sync.sh" "$BIN_DIR/omega-usage-sync"

cp "$ROOT/specs/pricing.tsv" "$SHARE_DIR/pricing.tsv.tmp" && mv -f "$SHARE_DIR/pricing.tsv.tmp" "$SHARE_DIR/pricing.tsv"
cp "$ROOT/ui/index.html" "$SHARE_DIR/ui/index.html.tmp" && mv -f "$SHARE_DIR/ui/index.html.tmp" "$SHARE_DIR/ui/index.html"
cp "$ROOT/ui/assets/"* "$SHARE_DIR/ui/assets/"

if [ "$(uname -s)" = "Darwin" ]; then
  LA_DIR="$HOME/Library/LaunchAgents"
  mkdir -p "$LA_DIR" "$HOME/Library/Logs"
  UID_NUM="$(id -u)"
  for p in com.omega.usage-collect.plist com.omega.usage-httpd.plist; do
    plutil -lint "$ROOT/deploy/macos/$p" >/dev/null
    cp "$ROOT/deploy/macos/$p" "$LA_DIR/$p.tmp"
    mv -f "$LA_DIR/$p.tmp" "$LA_DIR/$p"
    lbl="${p%.plist}"
    launchctl bootout "gui/$UID_NUM/$lbl" 2>/dev/null || true
    launchctl bootstrap "gui/$UID_NUM" "$LA_DIR/$p"
  done
  echo "INSTALLED_MACOS_LAUNCHAGENTS ok"
else
  SVC_DIR="$HOME/.config/aien-supervise/services"
  mkdir -p "$SVC_DIR"
  for s in omega-usage-collect.svc omega-usage-httpd.svc; do
    cp "$ROOT/deploy/spark/$s" "$SVC_DIR/$s.tmp"
    mv -f "$SVC_DIR/$s.tmp" "$SVC_DIR/$s"
  done
  if [ -x "$BIN_DIR/aien-supervise" ]; then
    "$BIN_DIR/aien-supervise" reload >/dev/null 2>&1 || true
  fi
  echo "INSTALLED_SPARK_SUPERVISE ok"
fi
