#!/bin/sh
# SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
# Live end-to-end integration test suite for pure seeded-Omega omega CLI against Spark :18090 (Qwen4-35B-A3B).
set -eu

SCRIPT_DIR="$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)"
OM_ROOT="$(CDPATH= cd -- "$SCRIPT_DIR/.." && pwd)"

OMEGA_BIN="${OMEGA_BIN:-${Q36_BIN:-$HOME/.local/bin/omega}}"
if [ ! -x "$OMEGA_BIN" ] && [ -x "$OM_ROOT/bin/omega" ]; then
  OMEGA_BIN="$OM_ROOT/bin/omega"
fi
BASE_URL="${OMEGA_ROUTER_URL:-${Q36_URL:-http://127.0.0.1:18090}}"
REALIZER_URL="${OMEGA_REALIZER_URL:-http://127.0.0.1:18080}"
SPARK_HOST="${OMEGA_SPARK_HOST:-spark}"

PASS_CNT=0
TMP_DIR="$(mktemp -d /tmp/omega_live_e2e.XXXXXX)"
NEG_CLAIMED=0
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
  for cand in "$SPARK_HOST" ${OMEGA_SPARK_FALLBACK:-}; do
    if [ -n "$cand" ] && ssh -o BatchMode=yes -o ConnectTimeout=6 -o ServerAliveInterval=15 -o ServerAliveCountMax=3 "$cand" 'true' >/dev/null 2>&1; then
      SPARK_TARGET="$cand"
      return 0
    fi
  done
  fail "Cannot reach DGX Spark via '$SPARK_HOST'"
}

spark_ssh() {
  ssh -o BatchMode=yes -o ConnectTimeout=8 -o ServerAliveInterval=15 -o ServerAliveCountMax=3 "$SPARK_TARGET" "$@"
}

cleanup() {
  rc=$?
  if [ "$NEG_CLAIMED" -eq 1 ] && [ -n "$SPARK_TARGET" ]; then
    spark_ssh "curl -fsS -X POST -H 'Content-Type: application/json' -d '{\"holder\":\"omega-live-e2e-negctrl\",\"lane_job\":\"board-503-negctrl\",\"reason\":\"Released BOARD.md 503 negative-control claim (rc=$rc)\"}' '$REALIZER_URL/api/realizer/lease/release'" >/dev/null 2>&1 || true
    NEG_CLAIMED=0
  fi
  rm -rf "$TMP_DIR"
  exit "$rc"
}
trap cleanup EXIT INT TERM

[ -x "$OMEGA_BIN" ] || fail "omega binary not executable at $OMEGA_BIN (run sh om/build.sh && sh om/install.sh)"

echo "=== 0. Spark Pre-Flight & Zero Active BOARD.md Claim Check ==="
pick_spark_target
echo "Using Spark SSH target: $SPARK_TARGET"

BOARD_TAIL="$(spark_ssh 'tail -n 15 ~/handoffs/BOARD.md')"
printf '%s\n' "$BOARD_TAIL"

LAST_ACTION="$(printf '%s\n' "$BOARD_TAIL" | grep -E '(\| (CLAIM|RELEASE|DONE) \|)|([0-9]Z (CLAIM|RELEASE|DONE) )' | tail -n 1 || true)"
case "$LAST_ACTION" in
  *"| CLAIM |"*|*"Z CLAIM "*)
    fail "Active GPU CLAIM found on Spark BOARD.md: $LAST_ACTION"
    ;;
esac

PRE_INFO="$(spark_ssh '
  if lsmod | grep -qi "^nvidia"; then echo "NVIDIA_LOADED=1"; else echo "NVIDIA_MODS=0"; fi
  DMESG_RAW="$(sudo -n dmesg 2>/dev/null || dmesg 2>/dev/null || true)"
  DMESG_BASE="$(printf "%s\n" "$DMESG_RAW" | grep -c . || true)"
  echo "DMESG_BASE=$DMESG_BASE"
  XID="$(printf "%s\n" "$DMESG_RAW" | grep -c "NVRM: Xid" || true)"
  echo "XID_BEFORE=$XID"
  HPID=$(pgrep -x omega-vfio-comp | head -n 1 || true)
  echo "HOLDER_PID=$HPID"
')"
printf '%s\n' "$PRE_INFO"
assert_contains "$PRE_INFO" "NVIDIA_MODS=0" "pre-flight NVIDIA_MODS=0"
DMESG_BASE_PRE="$(printf '%s\n' "$PRE_INFO" | sed -n 's/^DMESG_BASE=//p' | head -n 1)"
[ -n "$DMESG_BASE_PRE" ] && [ "$DMESG_BASE_PRE" -gt 0 ] || fail "fail-closed dmesg check: unreadable kernel ring buffer (DMESG_BASE=${DMESG_BASE_PRE:-0})"
XID_BEFORE="$(printf '%s\n' "$PRE_INFO" | sed -n 's/^XID_BEFORE=//p' | head -n 1)"
HOLDER_PID_BEFORE="$(printf '%s\n' "$PRE_INFO" | sed -n 's/^HOLDER_PID=//p' | head -n 1)"
[ -n "$HOLDER_PID_BEFORE" ] || fail "No active omega-vfio-compute holder found on Spark"
pass "Spark pre-flight (NVIDIA_MODS=0, XID_BEFORE=$XID_BEFORE, holder PID=$HOLDER_PID_BEFORE)"

echo "=== 1. omega --status & --models ==="
ST_OUT="$("$OMEGA_BIN" --url "$BASE_URL" --status)"
printf '%s\n' "$ST_OUT"
assert_contains "$ST_OUT" '"status":"ok"' "omega --status"
assert_contains "$ST_OUT" '"engine":"omega-router"' "omega --status engine"
assert_contains "$ST_OUT" '"mode":"b8-mux"' "omega --status b8-mux"

MOD_OUT="$("$OMEGA_BIN" --url "$BASE_URL" --models)"
printf '%s\n' "$MOD_OUT"
assert_contains "$MOD_OUT" "qwen4-35b-a3b-nvfp4" "omega --models qwen4-35b-a3b-nvfp4"
assert_contains "$MOD_OUT" "omega-llm-15.8m-om2" "omega --models omega-llm-15.8m-om2"
pass "omega --status and --models"

echo "=== 2. Streaming Turn (qwen4-35b-a3b-nvfp4, --no-think) ==="
NT_OUT="$("$OMEGA_BIN" --no-session --url "$BASE_URL" --model qwen4-35b-a3b-nvfp4 --no-think -p "Reply with exactly: OMEGA_OK")"
printf '%s\n' "$NT_OUT"
assert_contains "$NT_OUT" "OMEGA_OK" "qwen4 --no-think"
pass "qwen4-35b-a3b-nvfp4 --no-think streaming turn"

echo "=== 3. Streaming Turn (qwen4-35b-a3b-nvfp4, default --think ON) ==="
TH_OUT="$("$OMEGA_BIN" --no-session --url "$BASE_URL" --max-tokens 1024 -p "What is 17 * 23? Reply concisely with the final integer.")"
printf '%s\n' "$TH_OUT"
assert_contains "$TH_OUT" "[thinking]" "qwen4 --think header"
assert_contains "$TH_OUT" "[/thinking]" "qwen4 --think close"
assert_contains "$TH_OUT" "391" "qwen4 --think answer 391"
pass "qwen4-35b-a3b-nvfp4 --think reasoning & answer separation"

echo "=== 4. Native Qwen4 Tool-Calling Coding Turn (-c Operator Contract) ==="
SANDBOX_CODE="$TMP_DIR/code_ws"
mkdir -p "$SANDBOX_CODE"
CODE_PROMPT="Do these 3 steps using your tools, then reply with CODE_E2E_OK: 1) Call write_file with path=\"probe.txt\" and content=\"VFIO_QWEN4_PASS_42\". 2) Call read_file on \"probe.txt\". 3) Call run_shell with command=\"wc -c probe.txt\"."
CODE_OUT="$(cd "$SANDBOX_CODE" && "$OMEGA_BIN" --no-session --url "$BASE_URL" -c --max-tokens 1024 -p "$CODE_PROMPT")"
printf '%s\n' "$CODE_OUT"
[ -f "$SANDBOX_CODE/probe.txt" ] || fail "coding tool_calls did not write probe.txt"
assert_contains "$(cat "$SANDBOX_CODE/probe.txt")" "VFIO_QWEN4_PASS_42" "probe.txt contents"
assert_contains "$CODE_OUT" "[tool] write_file" "coding turn write_file"
assert_contains "$CODE_OUT" "[tool] read_file" "coding turn read_file"
assert_contains "$CODE_OUT" "[tool] run_shell" "coding turn run_shell"
assert_contains "$CODE_OUT" "CODE_E2E_OK" "coding turn final confirmation"
pass "native Qwen4 tool_calls coding round-trip under -c contract autonomy"

echo "=== 5. Realizer Lease CLAIM (BOARD.md mirror) -> HTTP 503 Negative Control & Recovery ==="
YIELD_OUT="$(curl -s -X POST "$BASE_URL/v1/gpu/yield")"
assert_contains "$YIELD_OUT" '"yielded":true' "POST /v1/gpu/yield idle"

CLAIM_CODE="$(spark_ssh "curl -s -o /dev/null -w '%{http_code}' -X POST -H 'Content-Type: application/json' -d '{\"holder\":\"omega-live-e2e-negctrl\",\"lane_job\":\"board-503-negctrl\",\"mode\":\"exclusive\",\"ttl_sec\":60,\"pid\":0,\"reason\":\"Temporary negative-control CLAIM verifying omega-router HTTP 503 refusal\"}' '$REALIZER_URL/api/realizer/lease/claim'")"
[ "$CLAIM_CODE" = "200" ] || [ "$CLAIM_CODE" = "201" ] || fail "expected HTTP 200/201 from POST $REALIZER_URL/api/realizer/lease/claim, got $CLAIM_CODE"
NEG_CLAIMED=1

NEG_CODE="$(curl -s -o "$TMP_DIR/neg503.json" -w '%{http_code}' -H 'Content-Type: application/json' -d '{"model":"qwen4-35b-a3b-nvfp4","messages":[{"role":"user","content":"ping"}],"max_tokens":4}' "$BASE_URL/v1/chat/completions")"
[ "$NEG_CODE" = "503" ] || fail "expected HTTP 503 while BOARD.md CLAIM active, got $NEG_CODE ($(cat "$TMP_DIR/neg503.json"))"

REL_CODE="$(spark_ssh "curl -s -o /dev/null -w '%{http_code}' -X POST -H 'Content-Type: application/json' -d '{\"holder\":\"omega-live-e2e-negctrl\",\"lane_job\":\"board-503-negctrl\",\"reason\":\"Released negative-control CLAIM after verifying HTTP 503\"}' '$REALIZER_URL/api/realizer/lease/release'")"
[ "$REL_CODE" = "200" ] || fail "expected HTTP 200 from POST $REALIZER_URL/api/realizer/lease/release, got $REL_CODE"
NEG_CLAIMED=0

REC_OUT="$("$OMEGA_BIN" --no-session --url "$BASE_URL" --no-think -p "Reply with exactly: OMEGA_RECOVERED_OK")"
assert_contains "$REC_OUT" "OMEGA_RECOVERED_OK" "post-RELEASE cold-boot recovery"
pass "BOARD.md active CLAIM -> HTTP 503 negative control + post-RELEASE cold-boot recovery"

echo "=== 6. Post-Test Spark Invariants ==="
POST_INFO="$(spark_ssh '
  if lsmod | grep -qi "^nvidia"; then echo "NVIDIA_LOADED=1"; else echo "NVIDIA_MODS=0"; fi
  DMESG_RAW="$(sudo -n dmesg 2>/dev/null || dmesg 2>/dev/null || true)"
  DMESG_BASE="$(printf "%s\n" "$DMESG_RAW" | grep -c . || true)"
  echo "DMESG_BASE=$DMESG_BASE"
  XID="$(printf "%s\n" "$DMESG_RAW" | grep -c "NVRM: Xid" || true)"
  echo "XID_AFTER=$XID"
  HPID=$(pgrep -x omega-vfio-comp | head -n 1 || true)
  echo "HOLDER_PID_AFTER=$HPID"
  curl -sf http://127.0.0.1:18090/health
  echo ""
')"
printf '%s\n' "$POST_INFO"
assert_contains "$POST_INFO" "NVIDIA_MODS=0" "post-test NVIDIA_MODS=0"
DMESG_BASE_POST="$(printf '%s\n' "$POST_INFO" | sed -n 's/^DMESG_BASE=//p' | head -n 1)"
[ -n "$DMESG_BASE_POST" ] && [ "$DMESG_BASE_POST" -gt 0 ] || fail "fail-closed post-test dmesg check: unreadable kernel ring buffer (DMESG_BASE=${DMESG_BASE_POST:-0})"
XID_AFTER="$(printf '%s\n' "$POST_INFO" | sed -n 's/^XID_AFTER=//p' | head -n 1)"
[ "$XID_AFTER" = "$XID_BEFORE" ] || fail "XID_DELTA nonzero: before=$XID_BEFORE after=$XID_AFTER"
HOLDER_PID_AFTER="$(printf '%s\n' "$POST_INFO" | sed -n 's/^HOLDER_PID_AFTER=//p' | head -n 1)"
[ "$HOLDER_PID_AFTER" = "$HOLDER_PID_BEFORE" ] || fail "VFIO holder PID changed: before=$HOLDER_PID_BEFORE after=$HOLDER_PID_AFTER"
assert_contains "$POST_INFO" '"active_gpu_model":"qwen4-35b-a3b-nvfp4"' "qwen4-35b-vfio remains warm on :18091"
pass "Spark invariants (NVIDIA_MODS=0, XID_DELTA=0, holder PID=$HOLDER_PID_AFTER intact, :18091 warm)"

echo "LIVE_E2E_PASS ($PASS_CNT checks)"
