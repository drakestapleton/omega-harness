#!/bin/sh
# SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
# build.sh: Compile Pure Seeded OM-2 om-huskd (Linux aarch64 + Linux x86_64) via pinned omc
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
      echo "note: macOS a64macos Mach-O is intentionally omitted on Linux-only /proc/meminfo builds (see specs/OMHUSKD_SPEC.md)."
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
  for f in "$ROOT"/src/*.om "$ROOT"/src/crypto/*.om; do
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
  echo "INSPECTOR_STRICT_CLEAN count=$(ls -1 "$ROOT"/src/*.om "$ROOT"/src/crypto/*.om | wc -l)"
else
  echo "build: omega-inspector not found at $INSPECTOR_BIN" >&2
  exit 2
fi

build_a64() {
  { printf 'om2\n'; ( cd "$ROOT/src" && xargs cat < huskd.units ); } | timeout 60s "$OMC_BIN" > "$ROOT/bin/om-huskd.tmp"
  chmod +x "$ROOT/bin/om-huskd.tmp"
  mv -f "$ROOT/bin/om-huskd.tmp" "$ROOT/bin/om-huskd"
}

build_x86() {
  { printf 'target x86linux\nom2\n'; ( cd "$ROOT/src" && xargs cat < huskd.units ); } | timeout 60s "$OMC_BIN" > "$ROOT/bin/om-huskd-x86_64.tmp"
  chmod +x "$ROOT/bin/om-huskd-x86_64.tmp"
  mv -f "$ROOT/bin/om-huskd-x86_64.tmp" "$ROOT/bin/om-huskd-x86_64"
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
  for b in om-huskd om-huskd-x86_64; do
    [ -f "$b" ] && LIST="$LIST $b"
  done
  sha256sum $LIST > BUILD.sha256
  cat BUILD.sha256
)
