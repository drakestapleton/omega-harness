#!/bin/sh
# SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
# build.sh: Compile Pure Seeded OM-2 omega-usage-collect and omega-usage-httpd
# (Linux aarch64 or macOS arm64 Mach-O) and enforce omega-inspector scan --strict CLEAN.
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

build_macos_unit() {
  units_file="$1"
  bin_name="$2"
  NG_BIN="${NG:-}"
  if [ -z "$NG_BIN" ] && [ -x "$ROOT/../build/.ng-macos" ]; then
    NG_BIN="$ROOT/../build/.ng-macos"
  fi
  if [ -z "$NG_BIN" ] && [ -x "/Users/drakestapleton/workspace/omega-harness/om/build/.ng-macos" ]; then
    NG_BIN="/Users/drakestapleton/workspace/omega-harness/om/build/.ng-macos"
  fi
  [ -n "$NG_BIN" ] && [ -x "$NG_BIN" ] || { echo "build: macOS NG compiler not found (set NG=...)" >&2; exit 2; }
  asm="$ROOT/bin/.assembled_${bin_name}_macos.om"
  oir="$ROOT/bin/.${bin_name}.oir"
  opt="$ROOT/bin/.${bin_name}.opt.oir"
  out="$ROOT/bin/$bin_name"
  {
    printf "target macos\nom2\n"
    ( cd "$ROOT/src" && xargs cat < "$units_file" )
  } > "$asm"
  if [ -x "$INSPECTOR_BIN" ]; then
    iout="$(timeout --kill-after=10s 30s "$INSPECTOR_BIN" scan --strict "$asm" || true)"
    case "$iout" in
      *"\"verdict\":\"CLEAN\""*) ;;
      *) echo "build: omega-inspector FAILED on assembled macOS $bin_name: $iout" >&2; rm -f "$asm"; exit 3 ;;
    esac
  fi
  timeout --kill-after=10s 60s sh -c '{ printf "@ng front-ir\n"; cat "$1"; } | "$2" > "$3"' _ "$asm" "$NG_BIN" "$oir"
  timeout --kill-after=10s 60s sh -c '{ printf "@ng opt\n"; cat "$1"; } | "$2" > "$3"' _ "$oir" "$NG_BIN" "$opt"
  timeout --kill-after=10s 60s sh -c '{ printf "@ng a64 macho\n"; cat "$1"; } | "$2" > "$3"' _ "$opt" "$NG_BIN" "$out.tmp"
  rm -f "$asm" "$oir" "$opt"
  chmod +x "$out.tmp"
  codesign --force --sign - "$out.tmp"
  mv -f "$out.tmp" "$out"
}

build_linux_unit() {
  units_file="$1"
  bin_name="$2"
  PIN_OMC_SHA="$(grep "^omc-sha256 " "$ROOT/../../PIN" | cut -d" " -f2)"
  OMC_BIN="${OMC:-$HOME/omega-mv/seed/out/omc}"
  [ -x "$OMC_BIN" ] || { echo "build: pinned omc not found at $OMC_BIN" >&2; exit 2; }
  GOT_SHA="$(sha256sum "$OMC_BIN" | cut -d" " -f1)"
  if [ "$GOT_SHA" != "$PIN_OMC_SHA" ]; then
    echo "build: REFUSED omc sha256 mismatch: got=$GOT_SHA want=$PIN_OMC_SHA" >&2
    exit 2
  fi
  asm="$ROOT/bin/.assembled_${bin_name}_linux.om"
  out="$ROOT/bin/$bin_name"
  {
    printf "om2\n"
    ( cd "$ROOT/src" && xargs cat < "$units_file" )
  } > "$asm"
  iout="$(timeout --kill-after=10s 30s "$INSPECTOR_BIN" scan --strict "$asm" || true)"
  case "$iout" in
    *"\"verdict\":\"CLEAN\""*) ;;
    *) echo "build: omega-inspector FAILED on assembled Linux $bin_name: $iout" >&2; rm -f "$asm"; exit 3 ;;
  esac
  timeout --kill-after=10s 60s "$OMC_BIN" < "$asm" > "$out.tmp"
  rm -f "$asm"
  chmod +x "$out.tmp"
  mv -f "$out.tmp" "$out"
}

if [ "$TARGET_ARG" = "macos" ] || { [ -z "$TARGET_ARG" ] && [ "$HOST_OS" = "Darwin" ]; }; then
  build_macos_unit "usage_collect_macos.units" "omega-usage-collect"
  build_macos_unit "usage_httpd_macos.units" "omega-usage-httpd"
  if command -v shasum >/dev/null 2>&1; then
    shasum -a 256 "$ROOT/bin/omega-usage-collect" "$ROOT/bin/omega-usage-httpd" > "$ROOT/bin/BUILD.sha256"
  else
    sha256sum "$ROOT/bin/omega-usage-collect" "$ROOT/bin/omega-usage-httpd" > "$ROOT/bin/BUILD.sha256"
  fi
  cat "$ROOT/bin/BUILD.sha256"
else
  build_linux_unit "usage_collect_linux.units" "omega-usage-collect"
  build_linux_unit "usage_httpd_linux.units" "omega-usage-httpd"
  sha256sum "$ROOT/bin/omega-usage-collect" "$ROOT/bin/omega-usage-httpd" > "$ROOT/bin/BUILD.sha256"
  cat "$ROOT/bin/BUILD.sha256"
fi
