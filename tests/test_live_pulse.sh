#!/bin/sh
# Pure POSIX sh test gate for om/live_pulse.om (zero Python, zero Node).
set -eu

REPO_ROOT="$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)"
SRC="$REPO_ROOT/om/live_pulse.om"
OMC="${OMC:-$HOME/omega-mv/seed/out/omc}"
INSPECTOR="${OMEGA_INSPECTOR:-$HOME/.local/bin/omega-inspector}"
WANT_OMC_SHA="$(sed -n 's/^omc-sha256 //p' "$REPO_ROOT/PIN")"

TMPDIR_TEST="$(mktemp -d "${TMPDIR:-/tmp}/test-live-pulse.XXXXXX")"
STATE_DIR="$HOME/.local/state/omega-live-pulse"
TEST_CID1="test_lp_dedupe_a_$$"
TEST_CID2="test_lp_dedupe_b_$$"

cleanup() {
    rm -rf "$TMPDIR_TEST"
    rm -f "$STATE_DIR/seen_$TEST_CID1" "$STATE_DIR/seen_$TEST_CID2"
}
trap cleanup EXIT HUP INT TERM

fail() {
    echo "FAIL: $1" >&2
    exit 1
}

echo "=== [1/8] Verify pinned omc SHA-256 ==="
GOT_OMC_SHA="$(sha256sum "$OMC" | cut -d' ' -f1)"
[ "$GOT_OMC_SHA" = "$WANT_OMC_SHA" ] || fail "omc sha256 mismatch: got=$GOT_OMC_SHA want=$WANT_OMC_SHA"
echo "PASS: pinned omc sha256=$GOT_OMC_SHA"

echo "=== [2/8] omega-inspector scan --strict ==="
INSP_JSON="$(timeout --kill-after=10s 60s "$INSPECTOR" scan --strict --json "$SRC")"
echo "$INSP_JSON"
echo "$INSP_JSON" | jq -e '
  .rc == 0 and
  .verdict == "CLEAN" and
  .reg_over == 0 and
  .decl_after_fn == 0 and
  .eager_bounds == 0 and
  .err16_syntax == 0 and
  .call_cycles == 0 and
  .unbounded_while == 0 and
  .nested_new == 0
' >/dev/null || fail "omega-inspector --strict failed"
echo "PASS: omega-inspector --strict CLEAN"

echo "=== [3/8] Compile om/live_pulse.om via pinned omc ==="
BIN="$TMPDIR_TEST/omega-live-pulse"
timeout --kill-after=10s 60s "$OMC" < "$SRC" > "$BIN" || fail "omc compilation failed"
chmod +x "$BIN"
echo "PASS: compiled $BIN ($(wc -c < "$BIN") bytes)"

echo "=== [4/8] Positive Control 1: --raw speed, size, and live truth ==="
T0="$(date +%s%3N)"
RAW_OUT="$TMPDIR_TEST/raw.txt"
timeout --kill-after=10s 30s "$BIN" --raw > "$RAW_OUT" || fail "--raw non-zero exit"
T1="$(date +%s%3N)"
ELAPSED_MS=$((T1 - T0))
RAW_BYTES="$(wc -c < "$RAW_OUT")"
[ "$ELAPSED_MS" -lt 250 ] || fail "--raw too slow: ${ELAPSED_MS}ms >= 250ms"
[ "$RAW_BYTES" -le 2500 ] || fail "--raw too large: ${RAW_BYTES}B > 2500B"
[ "$RAW_BYTES" -gt 200 ] || fail "--raw unexpectedly short: ${RAW_BYTES}B"
grep -q "omega-mind4d" "$RAW_OUT" || fail "--raw missing omega-mind4d"
grep -q "7b79c57" "$RAW_OUT" || fail "--raw missing omega-mind4d head 7b79c57"
grep -q "omega-verdant" "$RAW_OUT" || fail "--raw missing omega-verdant"
grep -q "BARE-ONLY" "$RAW_OUT" || fail "--raw missing BARE-ONLY tag"
grep -q ":18140.*UP" "$RAW_OUT" || fail "--raw missing :18140 UP"
grep -q ":18080.*UP" "$RAW_OUT" || fail "--raw missing :18080 UP"
grep -q "DISC-20261213-018" "$RAW_OUT" || fail "--raw missing DISC-20261213-018"
echo "PASS: POS-1 --raw elapsed_ms=${ELAPSED_MS} bytes=${RAW_BYTES}"

echo "=== [5/8] Positive Control 2: --codex-hook JSON schema ==="
CODEX_OUT="$TMPDIR_TEST/codex.json"
printf '{}' | timeout --kill-after=10s 30s "$BIN" --codex-hook > "$CODEX_OUT" || fail "--codex-hook non-zero exit"
jq -e '
  type == "object" and
  .hookSpecificOutput.hookEventName == "SessionStart" and
  (.hookSpecificOutput.additionalContext | type == "string") and
  (.hookSpecificOutput.additionalContext | contains("omega-mind4d")) and
  (.hookSpecificOutput.additionalContext | contains("omega-verdant")) and
  (.hookSpecificOutput.additionalContext | contains("18140"))
' "$CODEX_OUT" >/dev/null || fail "--codex-hook invalid JSON or missing live fields"
echo "PASS: POS-2 --codex-hook valid SessionStart JSON ($(wc -c < "$CODEX_OUT") bytes)"

echo "=== [6/8] Positive Control 3: --agy-hook per-conversation dedupe ==="
rm -f "$STATE_DIR/seen_$TEST_CID1" "$STATE_DIR/seen_$TEST_CID2"
AGY1="$TMPDIR_TEST/agy1.json"
AGY2="$TMPDIR_TEST/agy2.json"
AGY3="$TMPDIR_TEST/agy3.json"
printf '{"conversationId":"%s"}' "$TEST_CID1" | timeout --kill-after=10s 30s "$BIN" --agy-hook > "$AGY1" || fail "--agy-hook turn1 failed"
jq -e '
  (.injectSteps | type == "array" and length == 1) and
  (.injectSteps[0].systemMessage.systemMessage | contains("omega-mind4d")) and
  (.injectSteps[0].systemMessage.systemMessage | contains("omega-verdant"))
' "$AGY1" >/dev/null || fail "--agy-hook turn1 invalid JSON"

printf '{"conversationId":"%s"}' "$TEST_CID1" | timeout --kill-after=10s 30s "$BIN" --agy-hook > "$AGY2" || fail "--agy-hook turn2 failed"
AGY2_BYTES="$(wc -c < "$AGY2")"
[ "$AGY2_BYTES" -eq 0 ] || fail "--agy-hook turn2 expected 0 bytes, got $AGY2_BYTES"

printf '{"conversation_id":"%s"}' "$TEST_CID2" | timeout --kill-after=10s 30s "$BIN" --agy-hook > "$AGY3" || fail "--agy-hook new cid failed"
jq -e '(.injectSteps[0].systemMessage.systemMessage | contains("omega-verdant"))' "$AGY3" >/dev/null || fail "--agy-hook new cid invalid JSON"
echo "PASS: POS-3 --agy-hook turn1=$(wc -c < "$AGY1")B turn2=${AGY2_BYTES}B new_cid=$(wc -c < "$AGY3")B"

echo "=== [7/8] Negative Controls 1 & 2: closed port + missing boards ==="
PROBE_CLOSED="$(timeout --kill-after=10s 30s "$BIN" --probe-port 19999)" || fail "--probe-port 19999 non-zero exit"
echo "$PROBE_CLOSED" | grep -q "DOWN" || fail "NEG-1 expected DOWN for 19999, got: $PROBE_CLOSED"
echo "$PROBE_CLOSED" | grep -vq "UP" || fail "NEG-1 falsely reported UP for 19999: $PROBE_CLOSED"
echo "PASS: NEG-1 --probe-port 19999 -> $PROBE_CLOSED"

MISS_OUT="$TMPDIR_TEST/missing.json"
printf '' | OMEGA_PULSE_BOARD=/nonexistent/board.md OMEGA_PULSE_DISCOVERY=/nonexistent/disc.md \
    timeout --kill-after=10s 30s "$BIN" --codex-hook > "$MISS_OUT" || fail "NEG-2 missing boards crashed"
jq -e '
  .hookSpecificOutput.hookEventName == "SessionStart" and
  (.hookSpecificOutput.additionalContext | contains("UNAVAILABLE"))
' "$MISS_OUT" >/dev/null || fail "NEG-2 missing boards invalid JSON or missing UNAVAILABLE"
echo "PASS: NEG-2 missing boards -> rc=0, valid JSON with UNAVAILABLE"

echo "=== [8/8] Negative Control 3: JSON escaping of quotes and backslashes ==="
ESC_DISC="$TMPDIR_TEST/esc_disc.md"
printf '2026-12-13T14:25:00Z | NEW | DISC-TEST-ESC | tester | foundations | esc_probe | quote="hello" slash=C:\\tmp\\x\n' > "$ESC_DISC"
ESC_OUT="$TMPDIR_TEST/esc.json"
printf '{}' | OMEGA_PULSE_DISCOVERY="$ESC_DISC" \
    timeout --kill-after=10s 30s "$BIN" --codex-hook > "$ESC_OUT" || fail "NEG-3 escaping run failed"
jq -e '
  .hookSpecificOutput.hookEventName == "SessionStart" and
  (.hookSpecificOutput.additionalContext | contains("quote=\"hello\"")) and
  (.hookSpecificOutput.additionalContext | contains("slash=C:\\tmp\\x"))
' "$ESC_OUT" >/dev/null || fail "NEG-3 JSON escaping round-trip failed"
echo "PASS: NEG-3 JSON escaping valid and round-trips quotes + backslashes"

echo "LIVE_PULSE_GATE PASS (elapsed_ms=${ELAPSED_MS}, raw_bytes=${RAW_BYTES}, pos=3/3, neg=3/3)"
