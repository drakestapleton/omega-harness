#!/bin/sh
# SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
# check-omega-inspector.sh -- Omega Harness static .om hazard gate & pre-commit runner.
#
# Usage:
#   sh scripts/check-omega-inspector.sh --staged        Scan git-staged .om files
#   sh scripts/check-omega-inspector.sh --repo [dir]    Scan all .om files under dir (default .)
#   sh scripts/check-omega-inspector.sh <file.om ...>   Scan explicit .om files
#   sh scripts/check-omega-inspector.sh --self-test     Run omega-inspector 8-engine self-test
#
# OMEGA_INSPECTOR_OM2=1   Scan each file behind an `om2` header, the way om/build.sh compiles the om/
#                         modules (a file whose first line is already `om2` is scanned as is). Scanned
#                         bare, an OM-2 module is judged by the OM-1 register and parameter limits.
set -eu

if [ "${OMEGA_INSPECTOR_SKIP:-0}" = "1" ]; then
  exit 0
fi

INSP="${OMEGA_INSPECTOR:-$HOME/.local/bin/omega-inspector}"
if [ ! -x "$INSP" ]; then
  INSP="$(command -v omega-inspector 2>/dev/null || true)"
fi
if [ -z "$INSP" ] || [ ! -x "$INSP" ]; then
  echo "[omega-harness] SKIP: omega-inspector binary not found (install via ~/.local/bin/omega-inspector or brew tap drakestapleton/omega https://interplane.io/drakestapleton/homebrew-omega.git)" >&2
  exit 0
fi

MODE="${1:-}"
if [ "$MODE" = "--self-test" ]; then
  exec "$INSP" --self-test
fi

STRICT="${OMEGA_INSPECTOR_STRICT:-0}"
SCAN_TOTAL=0
SCAN_CLEAN=0
SCAN_ADVISORY=0
SCAN_BLOCKED=0

extract_num() {
  printf '%s' "$1" | sed -n "s/.*\"$2\":\([0-9][0-9]*\).*/\1/p" | head -n 1
}

scan_one() {
  f="$1"
  [ -f "$f" ] || return 0
  case "$f" in
    *.om) ;;
    *) return 0 ;;
  esac
  if [ "$MODE" = "--repo" ] || [ "$MODE" = "--staged" ]; then
    case "$f" in
      */tests/fixtures/*|*/mutant/*|*/mutant-fuse/*|*/build/*|*/examples/*) return 0 ;;
    esac
  fi

  SCAN_TOTAL=$((SCAN_TOTAL + 1))
  subject="$f"
  if [ "${OMEGA_INSPECTOR_OM2:-0}" = "1" ] && [ "$(head -n 1 -- "$f")" != "om2" ]; then
    subject="$(mktemp /tmp/oh_oi_om2.XXXXXX)"
    { printf 'om2\n'; cat -- "$f"; } > "$subject"
  fi
  set +e
  out="$("$INSP" scan "$subject" --strict --json 2>/dev/null)"
  rc=$?
  set -e
  [ "$subject" = "$f" ] || rm -f -- "$subject"

  if [ "$rc" -eq 0 ]; then
    SCAN_CLEAN=$((SCAN_CLEAN + 1))
    return 0
  fi

  zeon="$(extract_num "$out" zeon_retry_trap)"; zeon="${zeon:-0}"
  unb="$(extract_num "$out" unbounded_while)"; unb="${unb:-0}"
  nnew="$(extract_num "$out" nested_new)"; nnew="${nnew:-0}"
  lident="$(extract_num "$out" long_ident)"; lident="${lident:-0}"
  regov="$(extract_num "$out" reg_over)"; regov="${regov:-0}"
  pover="$(extract_num "$out" param_over6)"; pover="${pover:-0}"
  ebnd="$(extract_num "$out" eager_bounds)"; ebnd="${ebnd:-0}"
  witt="$(extract_num "$out" witt_xor_guard)"; witt="${witt:-0}"
  cycs="$(extract_num "$out" call_cycles)"; cycs="${cycs:-0}"
  daf="$(extract_num "$out" decl_after_fn)"; daf="${daf:-0}"

  if [ "$zeon" -gt 0 ] || [ "$unb" -gt 0 ] || [ "$nnew" -gt 0 ] || [ "$lident" -gt 0 ]; then
    SCAN_BLOCKED=$((SCAN_BLOCKED + 1))
    echo "[omega-inspector] BLOCK $f: zeon_retry_trap=$zeon unbounded_while=$unb nested_new=$nnew long_ident=$lident" >&2
    return 0
  fi

  if [ "$STRICT" = "1" ]; then
    SCAN_BLOCKED=$((SCAN_BLOCKED + 1))
    echo "[omega-inspector] BLOCK(strict) $f: rc=$rc reg_over=$regov param_over6=$pover eager_bounds=$ebnd witt_xor=$witt cycles=$cycs decl_after_fn=$daf" >&2
    return 0
  fi

  SCAN_ADVISORY=$((SCAN_ADVISORY + 1))
  if [ "${OMEGA_INSPECTOR_VERBOSE:-0}" = "1" ]; then
    echo "[omega-inspector] NOTE $f: reg_over=$regov param_over6=$pover eager_bounds=$ebnd witt_xor=$witt cycles=$cycs decl_after_fn=$daf" >&2
  fi
  return 0
}

if [ "$MODE" = "--staged" ]; then
  FILES="$(git diff --cached --name-only --diff-filter=ACMR -- '*.om' 2>/dev/null || true)"
  [ -z "$FILES" ] && exit 0
  OLD_IFS="$IFS"
  IFS='
'
  for f in $FILES; do
    IFS="$OLD_IFS"
    scan_one "$f"
    IFS='
'
  done
  IFS="$OLD_IFS"
elif [ "$MODE" = "--repo" ]; then
  TARGET="${2:-.}"
  LIST_FILE="$(mktemp /tmp/oh_oi_scan.XXXXXX)"
  trap 'rm -f "$LIST_FILE"' EXIT
  find "$TARGET" -maxdepth 4 -name '*.om' ! -path '*/.git/*' ! -path '*/build/*' ! -path '*/tests/fixtures/*' ! -path '*/examples/*' | sort > "$LIST_FILE"
  while IFS= read -r f; do
    [ -n "$f" ] && scan_one "$f"
  done < "$LIST_FILE"
else
  for f in "$@"; do
    scan_one "$f"
  done
fi

echo "[omega-inspector] scanned=$SCAN_TOTAL clean=$SCAN_CLEAN advisory=$SCAN_ADVISORY blocked=$SCAN_BLOCKED"
if [ "$SCAN_BLOCKED" -gt 0 ]; then
  echo "[omega-inspector] FAIL: fix blocked .om hazards above (or set OMEGA_INSPECTOR_SKIP=1 for WIP bypass)." >&2
  exit 1
fi
exit 0
