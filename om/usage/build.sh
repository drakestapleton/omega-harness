#!/bin/sh
# SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
# build.sh: Compile Pure Seeded OM-2 omega-usage-collect (Linux aarch64 or macOS arm64 Mach-O)
# and enforce omega-inspector scan --strict CLEAN across every .om source file.
set -eu

ROOT="$(cd "$(dirname "$0")" && pwd)"
cd "$ROOT"

HOST_OS="$(uname -s)"
TARGET_ARG="${1:-}"
if [ "$TARGET_ARG" = "--target" ]; then
  TARGET_ARG="${2:-}"
fi

INSPECTOR_BIN="${OMEGA_INSPECTOR:-$HOME/.local/bin/omega-inspector}"
mkdir -p "$ROOT/bin"

if [ -x "$INSPECTOR_BIN" ]; then
  for f in "$ROOT"/src/*.om; do
    out="$(timeout --kill-after=10s 30s "$INSPECTOR_BIN" scan --strict "$f" || true)"
    case "$out" in
      *"\"verdict\":\"CLEAN\""*)
        ;;
      *)
        echo "build: omega-inspector FAILED on $f: $out" >&2
        exit 3
        ;;
    esac
  done
  echo "INSPECTOR_STRICT_CLEAN count=$(ls -1 "$ROOT"/src/*.om | wc -l | tr -d " ")"
else
  echo "build: omega-inspector not found at $INSPECTOR_BIN" >&2
  exit 2
fi

if [ "$TARGET_ARG" = "macos" ] || { [ -z "$TARGET_ARG" ] && [ "$HOST_OS" = "Darwin" ]; }; then
  NG_BIN="${NG:-}"
  if [ -z "$NG_BIN" ] && [ -x "$ROOT/../build/.ng-macos" ]; then
    NG_BIN="$ROOT/../build/.ng-macos"
  fi
  if [ -z "$NG_BIN" ] && [ -x "/Users/drakestapleton/workspace/omega-harness/om/build/.ng-macos" ]; then
    NG_BIN="/Users/drakestapleton/workspace/omega-harness/om/build/.ng-macos"
  fi
  [ -n "$NG_BIN" ] && [ -x "$NG_BIN" ] || { echo "build: macOS NG compiler not found (set NG=...)" >&2; exit 2; }
  {
    printf "target macos\nom2\n"
    ( cd "$ROOT/src" && xargs cat < usage_collect_macos.units )
  } > "$ROOT/bin/.assembled_macos.om"
  if [ -x "$INSPECTOR_BIN" ]; then
    out="$(timeout --kill-after=10s 30s "$INSPECTOR_BIN" scan --strict "$ROOT/bin/.assembled_macos.om" || true)"
    case "$out" in
      *"\"verdict\":\"CLEAN\""*) ;;
      *) echo "build: omega-inspector FAILED on assembled macOS unit: $out" >&2; rm -f "$ROOT/bin/.assembled_macos.om"; exit 3 ;;
    esac
  fi
  timeout --kill-after=10s 60s sh -c '{ printf "@ng front-ir\n"; cat "$1"; } | "$2" > "$3"' _ "$ROOT/bin/.assembled_macos.om" "$NG_BIN" "$ROOT/bin/.usage_collect.oir"
  timeout --kill-after=10s 60s sh -c '{ printf "@ng opt\n"; cat "$1"; } | "$2" > "$3"' _ "$ROOT/bin/.usage_collect.oir" "$NG_BIN" "$ROOT/bin/.usage_collect.opt.oir"
  timeout --kill-after=10s 60s sh -c '{ printf "@ng a64 macho\n"; cat "$1"; } | "$2" > "$3"' _ "$ROOT/bin/.usage_collect.opt.oir" "$NG_BIN" "$ROOT/bin/omega-usage-collect.tmp"
  rm -f "$ROOT/bin/.assembled_macos.om" "$ROOT/bin/.usage_collect.oir" "$ROOT/bin/.usage_collect.opt.oir"
  chmod +x "$ROOT/bin/omega-usage-collect.tmp"
  codesign --force --sign - "$ROOT/bin/omega-usage-collect.tmp"
  mv -f "$ROOT/bin/omega-usage-collect.tmp" "$ROOT/bin/omega-usage-collect"
  if command -v shasum >/dev/null 2>&1; then
    shasum -a 256 "$ROOT/bin/omega-usage-collect" > "$ROOT/bin/BUILD.sha256"
  else
    sha256sum "$ROOT/bin/omega-usage-collect" > "$ROOT/bin/BUILD.sha256"
  fi
  cat "$ROOT/bin/BUILD.sha256"
else
  PIN_OMC_SHA="$(grep "^omc-sha256 " "$ROOT/../../PIN" | cut -d" " -f2)"
  OMC_BIN="${OMC:-$HOME/omega-mv/seed/out/omc}"
  [ -x "$OMC_BIN" ] || { echo "build: pinned omc not found at $OMC_BIN" >&2; exit 2; }
  GOT_SHA="$(sha256sum "$OMC_BIN" | cut -d" " -f1)"
  if [ "$GOT_SHA" != "$PIN_OMC_SHA" ]; then
    echo "build: REFUSED omc sha256 mismatch: got=$GOT_SHA want=$PIN_OMC_SHA" >&2
    exit 2
  fi
  {
    printf "om2\n"
    ( cd "$ROOT/src" && xargs cat < usage_collect_linux.units )
  } > "$ROOT/bin/.assembled_linux.om"
  out="$(timeout --kill-after=10s 30s "$INSPECTOR_BIN" scan --strict "$ROOT/bin/.assembled_linux.om" || true)"
  case "$out" in
    *"\"verdict\":\"CLEAN\""*) ;;
    *) echo "build: omega-inspector FAILED on assembled Linux unit: $out" >&2; rm -f "$ROOT/bin/.assembled_linux.om"; exit 3 ;;
  esac
  timeout --kill-after=10s 60s "$OMC_BIN" < "$ROOT/bin/.assembled_linux.om" > "$ROOT/bin/omega-usage-collect.tmp"
  rm -f "$ROOT/bin/.assembled_linux.om"
  chmod +x "$ROOT/bin/omega-usage-collect.tmp"
  mv -f "$ROOT/bin/omega-usage-collect.tmp" "$ROOT/bin/omega-usage-collect"
  sha256sum "$ROOT/bin/omega-usage-collect" > "$ROOT/bin/BUILD.sha256"
  cat "$ROOT/bin/BUILD.sha256"
fi
