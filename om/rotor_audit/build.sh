#!/bin/sh
# SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
# build.sh: Compile Pure Seeded OM-2 rotor-audit (Linux aarch64 + Linux x86_64) via pinned omc
# and enforce omega-inspector scan --strict CLEAN across every .om source file.
set -eu

ROOT="$(cd "$(dirname "$0")" && pwd)"
cd "$ROOT"

PIN_OMC_SHA="6ac2b1e7bd9b37f8800a0199960f9cb8170707d9fc58f51f3f00125a2d070173"
OMC_BIN="${OMC:-/home/drakestapleton/omega-mv/seed/out/omc}"
INSPECTOR_BIN="${OMEGA_INSPECTOR:-$HOME/.local/bin/omega-inspector}"
TARGET_ARG=""

while [ $# -gt 0 ]; do
  case "$1" in
    --target)
      TARGET_ARG="${2:?missing target}"
      shift 2
      ;;
    -h|--help)
      echo "usage: sh build.sh [--target aarch64|x86linux]"
      exit 0
      ;;
    *)
      if [ -x "$1" ]; then
        OMC_BIN="$1"
      else
        echo "build: unknown argument '$1'" >&2
        exit 2
      fi
      shift
      ;;
  esac
done

if [ ! -x "$OMC_BIN" ]; then
  echo "build: pinned omc not found at $OMC_BIN" >&2
  exit 2
fi

GOT_SHA="$(sha256sum "$OMC_BIN" | awk '{print $1}')"
if [ "$GOT_SHA" != "$PIN_OMC_SHA" ]; then
  echo "build: REFUSED omc sha256 mismatch: got=$GOT_SHA want=$PIN_OMC_SHA" >&2
  exit 2
fi

mkdir -p "$ROOT/bin"

if [ -x "$INSPECTOR_BIN" ]; then
  for f in "$ROOT"/src/*.om; do
    out="$(timeout 30s "$INSPECTOR_BIN" scan --strict "$f" || true)"
    case "$out" in
      *'"verdict":"CLEAN"'*)
        ;;
      *)
        echo "build: omega-inspector FAILED on $f: $out" >&2
        exit 3
        ;;
    esac
  done
  echo "INSPECTOR_STRICT_CLEAN count=$(ls -1 "$ROOT"/src/*.om | wc -l)"
else
  echo "build: omega-inspector not found at $INSPECTOR_BIN" >&2
  exit 2
fi

build_a64() {
  {
    printf 'om2\n'
    cat "$ROOT/src/rotor_target_a64.om"
    ( cd "$ROOT/src" && xargs cat < rotor_audit.units )
  } | timeout 60s "$OMC_BIN" > "$ROOT/bin/rotor-audit.tmp"
  chmod +x "$ROOT/bin/rotor-audit.tmp"
  mv -f "$ROOT/bin/rotor-audit.tmp" "$ROOT/bin/rotor-audit"
}

build_x86() {
  {
    printf 'target x86linux\nom2\n'
    cat "$ROOT/src/rotor_target_x86.om"
    ( cd "$ROOT/src" && xargs cat < rotor_audit.units )
  } | timeout 60s "$OMC_BIN" > "$ROOT/bin/rotor-audit-x86_64.tmp"
  chmod +x "$ROOT/bin/rotor-audit-x86_64.tmp"
  mv -f "$ROOT/bin/rotor-audit-x86_64.tmp" "$ROOT/bin/rotor-audit-x86_64"
}

case "$TARGET_ARG" in
  "")
    build_a64
    build_x86
    ;;
  aarch64)
    build_a64
    ;;
  x86linux)
    build_x86
    ;;
  *)
    echo "build: unsupported target '$TARGET_ARG' (supported: aarch64, x86linux)" >&2
    exit 2
    ;;
esac

(
  cd "$ROOT/bin"
  LIST=""
  for b in rotor-audit rotor-audit-x86_64; do
    [ -f "$b" ] && LIST="$LIST $b"
  done
  sha256sum $LIST > BUILD.sha256
  cat BUILD.sha256
)
