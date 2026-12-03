#!/bin/sh
# SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
# Live end-to-end integration test suite for pure seeded-Omega q36-chat against Spark :18090.
set -eu

SCRIPT_DIR="$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)"
OM_ROOT="$(CDPATH= cd -- "$SCRIPT_DIR/.." && pwd)"
REPO_ROOT="$(CDPATH= cd -- "$OM_ROOT/.." && pwd)"

Q36_BIN="${Q36_BIN:-$HOME/.local/bin/q36-chat}"
if [ ! -x "$Q36_BIN" ] && [ -x "$OM_ROOT/bin/q36-chat" ]; then
  Q36_BIN="$OM_ROOT/bin/q36-chat"
fi
BASE_URL="${Q36_URL:-http://127.0.0.1:18090}"
SPARK_HOST="${OMEGA_SPARK_HOST:-spark}"

PASS_CNT=0
TMP_DIR="$(mktemp -d /tmp/q36_live_e2e.XXXXXX)"
CLAIMED=0
RELEASED=0
SPARK_TARGET=""
XID_BEFORE=0
HOLDER_PID_BEFORE=""

fail() {
  echo "FAIL: $*" >&2
  exit 1
}

pass() {
  PASS_CNT=$((PASS_CNT + 1))
  echo "PASS: $*"
}

assert_contains() {
  hay="$1"
  pat="$2"
  label="$3"
  if ! printf '%s' "$hay" | grep -F -q -- "$pat"; then
    echo "--- OUTPUT ($label) ---" >&2
    printf '%s\n' "$hay" >&2
    fail "$label: missing expected substring: $pat"
  fi
}

pick_spark_target() {
  for cand in "$SPARK_HOST" "drakestapleton@192.168.1.108"; do
    if ssh -o BatchMode=yes -o ConnectTimeout=6 -o ServerAliveInterval=15 -o ServerAliveCountMax=3 "$cand" 'true' >/dev/null 2>&1; then
      SPARK_TARGET="$cand"
      return 0
    fi
  done
  fail "Cannot reach DGX Spark via '$SPARK_HOST' or 'drakestapleton@192.168.1.108'"
}

spark_ssh() {
  ssh -o BatchMode=yes -o ConnectTimeout=8 -o ServerAliveInterval=15 -o ServerAliveCountMax=3 "$SPARK_TARGET" "$@"
}

cleanup() {
  rc=$?
  if [ "$CLAIMED" -eq 1 ] && [ "$RELEASED" -eq 0 ] && [ -n "$SPARK_TARGET" ]; then
    REL_STATUS="PASS"
    if [ "$rc" -ne 0 ]; then
      REL_STATUS="FAIL(rc=$rc)"
    fi
    spark_ssh "echo \"\$(date -u +%FT%TZ) | RELEASE | q36-chat-live-e2e | MacBook q36-chat live :18090 E2E finished ($REL_STATUS, PID ${HOLDER_PID_BEFORE:-0} untouched)\" >> ~/handoffs/BOARD.md" >/dev/null 2>&1 || true
    RELEASED=1
  fi
  rm -rf "$TMP_DIR"
  exit "$rc"
}
trap cleanup EXIT INT TERM

[ -x "$Q36_BIN" ] || fail "q36-chat binary not executable at $Q36_BIN (run sh om/build.sh && sh om/install.sh)"

echo "=== 0. Spark Pre-Flight & BOARD.md CLAIM ==="
pick_spark_target
echo "Using Spark SSH target: $SPARK_TARGET"

BOARD_TAIL="$(spark_ssh 'tail -n 15 ~/handoffs/BOARD.md')"
printf '%s\n' "$BOARD_TAIL"

# Refuse if an open CLAIM currently sits after the latest RELEASE
LAST_ACTION="$(printf '%s\n' "$BOARD_TAIL" | grep -E '\| (CLAIM|RELEASE) \|' | tail -n 1 || true)"
case "$LAST_ACTION" in
  *"| CLAIM |"*)
    fail "Active GPU CLAIM found on Spark BOARD.md: $LAST_ACTION"
    ;;
esac

PRE_INFO="$(spark_ssh '
  if lsmod | grep -qi "^nvidia"; then echo "NVIDIA_LOADED=1"; else echo "NVIDIA_MODS=0"; fi
  XID=$(sudo -n dmesg 2>/dev/null | grep -c "NVRM: Xid" || true)
  echo "XID_BEFORE=$XID"
  HPID=$(pgrep -x omega-vfio-comp | head -n 1 || true)
  echo "HOLDER_PID=$HPID"
')"
printf '%s\n' "$PRE_INFO"
assert_contains "$PRE_INFO" "NVIDIA_MODS=0" "pre-flight NVIDIA_MODS=0"
XID_BEFORE="$(printf '%s\n' "$PRE_INFO" | sed -n 's/^XID_BEFORE=//p' | head -n 1)"
HOLDER_PID_BEFORE="$(printf '%s\n' "$PRE_INFO" | sed -n 's/^HOLDER_PID=//p' | head -n 1)"
[ -n "$HOLDER_PID_BEFORE" ] || fail "No active omega-vfio-compute holder found on Spark"

spark_ssh "echo \"\$(date -u +%FT%TZ) | CLAIM | q36-chat-live-e2e | MacBook q36-chat live :18090 E2E suite (status/models, think/no-think, tool_calls, --math Inspector/Lean, swarm-4, <=180s, PID $HOLDER_PID_BEFORE untouched)\" >> ~/handoffs/BOARD.md"
CLAIMED=1
pass "Spark pre-flight (NVIDIA_MODS=0, XID_BEFORE=$XID_BEFORE, holder PID=$HOLDER_PID_BEFORE) & BOARD.md CLAIM"

echo "=== 1. q36-chat --status & --models ==="
ST_OUT="$("$Q36_BIN" --url "$BASE_URL" --status)"
printf '%s\n' "$ST_OUT"
assert_contains "$ST_OUT" '"status":"ok"' "q36-chat --status"
assert_contains "$ST_OUT" '"engine":"omega-router"' "q36-chat --status engine"

MOD_OUT="$("$Q36_BIN" --url "$BASE_URL" --models)"
printf '%s\n' "$MOD_OUT"
assert_contains "$MOD_OUT" "qwen3.6-35b-a3b-w4-mtp" "q36-chat --models w4-mtp"
assert_contains "$MOD_OUT" "qwen3.6-35b-a3b-swarm-4" "q36-chat --models swarm-4"
assert_contains "$MOD_OUT" "qwen3.6-35b-a3b-swarm-8" "q36-chat --models swarm-8"
pass "q36-chat --status and --models"

echo "=== 2. Streaming Turn (w4-mtp, --no-think) ==="
NT_OUT="$("$Q36_BIN" --url "$BASE_URL" --model qwen3.6-35b-a3b-w4-mtp --no-think -p "Reply with exactly: OMEGA_OK")"
printf '%s\n' "$NT_OUT"
assert_contains "$NT_OUT" "OMEGA_OK" "w4-mtp --no-think"
pass "w4-mtp --no-think streaming turn"

echo "=== 3. Streaming Turn (w4-mtp, --think) ==="
TH_OUT="$("$Q36_BIN" --url "$BASE_URL" --model qwen3.6-35b-a3b-w4-mtp --think --max-tokens 1024 -p "What is 17 * 23? Reply concisely with the final integer.")"
printf '%s\n' "$TH_OUT"
assert_contains "$TH_OUT" "[thinking]" "w4-mtp --think header"
assert_contains "$TH_OUT" "[/thinking]" "w4-mtp --think close"
assert_contains "$TH_OUT" "391" "w4-mtp --think answer 391"
pass "w4-mtp --think reasoning & answer separation"

echo "=== 4. Native tool_calls Coding Turn (--yolo) ==="
SANDBOX_CODE="$TMP_DIR/code_ws"
mkdir -p "$SANDBOX_CODE"
CODE_PROMPT="Do these 3 steps using your tools, then reply with CODE_E2E_OK: 1) Call write_file with path=\"probe.txt\" and content=\"VFIO_CODE_PASS_42\". 2) Call read_file on \"probe.txt\". 3) Call run_shell with command=\"wc -c probe.txt\"."
CODE_OUT="$(cd "$SANDBOX_CODE" && "$Q36_BIN" --url "$BASE_URL" --model qwen3.6-35b-a3b-w4-mtp --no-think --yolo --max-tokens 1024 -p "$CODE_PROMPT")"
printf '%s\n' "$CODE_OUT"
[ -f "$SANDBOX_CODE/probe.txt" ] || fail "coding tool_calls did not write probe.txt"
assert_contains "$(cat "$SANDBOX_CODE/probe.txt")" "VFIO_CODE_PASS_42" "probe.txt contents"
assert_contains "$CODE_OUT" "[tool] write_file" "coding turn write_file"
assert_contains "$CODE_OUT" "[tool] read_file" "coding turn read_file"
assert_contains "$CODE_OUT" "[tool] run_shell" "coding turn run_shell"
assert_contains "$CODE_OUT" "CODE_E2E_OK" "coding turn final confirmation"
pass "native tool_calls coding round-trip (write_file + read_file + run_shell)"

echo "=== 5. Live --math --yolo Principia / Inspector / Lean 4 Turn ==="
SANDBOX_MATH="$TMP_DIR/math_ws"
mkdir -p "$SANDBOX_MATH"
MATH_PROMPT="Run this local verification using your tools, then reply with MATH_E2E_OK: 1) Call write_file to create \"witness.om\" with exact content:
fn main to int
  s = ulong 0
  for i ulong 4
    s = add s i
  end
  ret int s
end
2) Call omega_inspector_scan on \"witness.om\". 3) Call write_file to create \"thm.lean\" with exact content:
theorem ok_add : 2 + 3 = 5 := by rfl
4) Call lean_verify on \"thm.lean\"."
MATH_OUT="$(cd "$SANDBOX_MATH" && "$Q36_BIN" --url "$BASE_URL" --model qwen3.6-35b-a3b-w4-mtp --no-think --math --yolo --max-tokens 1536 -p "$MATH_PROMPT")"
printf '%s\n' "$MATH_OUT"
[ -f "$SANDBOX_MATH/witness.om" ] || fail "--math turn did not create witness.om"
[ -f "$SANDBOX_MATH/thm.lean" ] || fail "--math turn did not create thm.lean"
assert_contains "$MATH_OUT" "[tool] omega_inspector_scan" "--math omega_inspector_scan"
assert_contains "$MATH_OUT" "[tool] lean_verify" "--math lean_verify"
assert_contains "$MATH_OUT" '"ok":true' "--math tool ok:true"
assert_contains "$MATH_OUT" "MATH_E2E_OK" "--math final confirmation"
pass "live --math --yolo Inspector + Lean 4 tool-calling turn"

echo "=== 6. Live Hardware-Parallel Swarm-4 Turn ==="
SW_OUT="$("$Q36_BIN" --url "$BASE_URL" --model qwen3.6-35b-a3b-swarm-4 --max-tokens 1024 -p "Compare static arrays vs arenas in 2 sentences.")"
printf '%s\n' "$SW_OUT"
assert_contains "$SW_OUT" "Round 1" "swarm-4 Round 1"
assert_contains "$SW_OUT" "Round 2" "swarm-4 Round 2"
assert_contains "$SW_OUT" "Final Converged Verdict" "swarm-4 Coordinator verdict"
pass "live qwen3.6-35b-a3b-swarm-4 2-round debate + Coordinator"

echo "=== 7. Post-Test Spark Invariants ==="
POST_INFO="$(spark_ssh '
  if lsmod | grep -qi "^nvidia"; then echo "NVIDIA_LOADED=1"; else echo "NVIDIA_MODS=0"; fi
  XID=$(sudo -n dmesg 2>/dev/null | grep -c "NVRM: Xid" || true)
  echo "XID_AFTER=$XID"
  HPID=$(pgrep -x omega-vfio-comp | head -n 1 || true)
  echo "HOLDER_PID_AFTER=$HPID"
  curl -sf http://127.0.0.1:18090/health
  echo ""
  grep -n "idleLim" ~/work/q36-vfio-1pflop/omega_router_swarm.om
')"
printf '%s\n' "$POST_INFO"
assert_contains "$POST_INFO" "NVIDIA_MODS=0" "post-test NVIDIA_MODS=0"
XID_AFTER="$(printf '%s\n' "$POST_INFO" | sed -n 's/^XID_AFTER=//p' | head -n 1)"
[ "$XID_AFTER" = "$XID_BEFORE" ] || fail "XID_DELTA nonzero: before=$XID_BEFORE after=$XID_AFTER"
HOLDER_PID_AFTER="$(printf '%s\n' "$POST_INFO" | sed -n 's/^HOLDER_PID_AFTER=//p' | head -n 1)"
[ "$HOLDER_PID_AFTER" = "$HOLDER_PID_BEFORE" ] || fail "VFIO holder PID changed: before=$HOLDER_PID_BEFORE after=$HOLDER_PID_AFTER"
assert_contains "$POST_INFO" '"active_gpu_model":"qwen3.6-35b-a3b-w4-mtp"' "q36-serve remains warm on :18091"
assert_contains "$POST_INFO" 'idleLim = ulong 1200000000000' "omega_router 20m idle auto-unload intact"
pass "Spark invariants (NVIDIA_MODS=0, XID_DELTA=0, holder PID=$HOLDER_PID_AFTER intact, :18091 warm, 1200s idleLim intact)"

spark_ssh "echo \"\$(date -u +%FT%TZ) | RELEASE | q36-chat-live-e2e | MacBook q36-chat live :18090 E2E PASS ($PASS_CNT checks, NVIDIA_MODS=0, XID_DELTA=0, PID $HOLDER_PID_AFTER untouched)\" >> ~/handoffs/BOARD.md"
RELEASED=1

echo "LIVE_E2E_PASS ($PASS_CNT checks)"
