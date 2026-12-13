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

echo "=== [1/11] Verify pinned omc SHA-256 ==="
GOT_OMC_SHA="$(sha256sum "$OMC" | cut -d' ' -f1)"
[ "$GOT_OMC_SHA" = "$WANT_OMC_SHA" ] || fail "omc sha256 mismatch: got=$GOT_OMC_SHA want=$WANT_OMC_SHA"
echo "PASS: pinned omc sha256=$GOT_OMC_SHA"

echo "=== [2/11] omega-inspector scan --strict ==="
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

echo "=== [3/11] Compile om/live_pulse.om via pinned omc ==="
BIN="$TMPDIR_TEST/omega-live-pulse"
timeout --kill-after=10s 60s "$OMC" < "$SRC" > "$BIN" || fail "omc compilation failed"
chmod +x "$BIN"
echo "PASS: compiled $BIN ($(wc -c < "$BIN") bytes)"

echo "=== [4/11] POS-1: --raw speed, ultra-compact size (<= 900B), and math breadcrumbs ==="
T0="$(date +%s%3N)"
RAW_OUT="$TMPDIR_TEST/raw.txt"
timeout --kill-after=10s 30s "$BIN" --raw > "$RAW_OUT" || fail "--raw non-zero exit"
T1="$(date +%s%3N)"
ELAPSED_MS=$((T1 - T0))
RAW_BYTES="$(wc -c < "$RAW_OUT")"
[ "$ELAPSED_MS" -lt 200 ] || fail "--raw too slow: ${ELAPSED_MS}ms >= 200ms"
[ "$RAW_BYTES" -le 900 ] || fail "--raw too large: ${RAW_BYTES}B > 900B"
[ "$RAW_BYTES" -gt 200 ] || fail "--raw unexpectedly short: ${RAW_BYTES}B"
grep -qE 'belief_hash=0x[0-9a-f]{16}' "$RAW_OUT" || fail "--raw missing FNV-64 belief_hash"
grep -qE 'root=0x[0-9a-f]{16}' "$RAW_OUT" || fail "--raw missing FNV-64 repo root"
grep -qE 'bare_mask=0x[0-9a-f]{2}' "$RAW_OUT" || fail "--raw missing bare_mask"
grep -qE 'port_mask=0x[0-9a-f]' "$RAW_OUT" || fail "--raw missing port_mask"
grep -q "CORE_BELIEFS.md" "$RAW_OUT" || fail "--raw missing CORE_BELIEFS.md"
grep -q "cortex:core-beliefs" "$RAW_OUT" || fail "--raw missing cortex:core-beliefs"
grep -q "omega-mind4d" "$RAW_OUT" || fail "--raw missing omega-mind4d"
grep -q "omega-verdant" "$RAW_OUT" || fail "--raw missing omega-verdant"
grep -q "BARE:~/git/omega-verdant.git" "$RAW_OUT" || fail "--raw missing BARE tag"
grep -q ":18140(Mind4D/Artisan)=UP" "$RAW_OUT" || fail "--raw missing :18140 UP"
grep -q ":18080(Cortex)=UP" "$RAW_OUT" || fail "--raw missing :18080 UP"
grep -q "DISC-20261213-018" "$RAW_OUT" || fail "--raw missing DISC-20261213-018"
echo "PASS: POS-1 --raw elapsed_ms=${ELAPSED_MS} bytes=${RAW_BYTES}"

echo "=== [5/11] POS-2: --claude-hook and --codex-hook SessionStart JSON ==="
CLAUDE_OUT="$TMPDIR_TEST/claude.json"
CODEX_OUT="$TMPDIR_TEST/codex.json"
printf '{}' | timeout --kill-after=10s 30s "$BIN" --claude-hook > "$CLAUDE_OUT" || fail "--claude-hook non-zero exit"
printf '{}' | timeout --kill-after=10s 30s "$BIN" --codex-hook > "$CODEX_OUT" || fail "--codex-hook non-zero exit"
for jout in "$CLAUDE_OUT" "$CODEX_OUT"; do
    jq -e '
      type == "object" and
      .hookSpecificOutput.hookEventName == "SessionStart" and
      (.hookSpecificOutput.additionalContext | type == "string") and
      (.hookSpecificOutput.additionalContext | contains("belief_hash=0x")) and
      (.hookSpecificOutput.additionalContext | contains("omega-mind4d")) and
      (.hookSpecificOutput.additionalContext | contains("omega-verdant")) and
      (.hookSpecificOutput.additionalContext | contains("18140"))
    ' "$jout" >/dev/null || fail "$jout invalid JSON or missing live fields"
done
echo "PASS: POS-2 --claude-hook=$(wc -c < "$CLAUDE_OUT")B --codex-hook=$(wc -c < "$CODEX_OUT")B"

echo "=== [6/11] POS-3: --agy-hook per-conversation dedupe ==="
rm -f "$STATE_DIR/seen_$TEST_CID1" "$STATE_DIR/seen_$TEST_CID2"
AGY1="$TMPDIR_TEST/agy1.json"
AGY2="$TMPDIR_TEST/agy2.json"
AGY3="$TMPDIR_TEST/agy3.json"
printf '{"conversationId":"%s"}' "$TEST_CID1" | timeout --kill-after=10s 30s "$BIN" --agy-hook > "$AGY1" || fail "--agy-hook turn1 failed"
jq -e '
  (.injectSteps | type == "array" and length == 1) and
  (.injectSteps[0].systemMessage.systemMessage | contains("belief_hash=0x")) and
  (.injectSteps[0].systemMessage.systemMessage | contains("omega-mind4d")) and
  (.injectSteps[0].systemMessage.systemMessage | contains("omega-verdant"))
' "$AGY1" >/dev/null || fail "--agy-hook turn1 invalid JSON"

printf '{"conversationId":"%s"}' "$TEST_CID1" | timeout --kill-after=10s 30s "$BIN" --agy-hook > "$AGY2" || fail "--agy-hook turn2 failed"
AGY2_BYTES="$(wc -c < "$AGY2")"
[ "$AGY2_BYTES" -eq 0 ] || fail "--agy-hook turn2 expected 0 bytes, got $AGY2_BYTES"

printf '{"conversation_id":"%s"}' "$TEST_CID2" | timeout --kill-after=10s 30s "$BIN" --agy-hook > "$AGY3" || fail "--agy-hook new cid failed"
jq -e '(.injectSteps[0].systemMessage.systemMessage | contains("omega-verdant"))' "$AGY3" >/dev/null || fail "--agy-hook new cid invalid JSON"
echo "PASS: POS-3 --agy-hook turn1=$(wc -c < "$AGY1")B turn2=${AGY2_BYTES}B new_cid=$(wc -c < "$AGY3")B"

echo "=== [7/11] POS-4: --stamp and --audit-file positive controls ==="
STAMP_LINE="$(timeout --kill-after=10s 30s "$BIN" --stamp)" || fail "--stamp failed"
echo "$STAMP_LINE" | grep -qE '^\[BREADCRUMB belief_hash=0x[0-9a-f]{16} ' || fail "bad --stamp format: $STAMP_LINE"
for cleanf in \
    "$REPO_ROOT/rules/CORE_BELIEFS.md" \
    "$REPO_ROOT/rules/rules.txt" \
    "$REPO_ROOT/skills/aien-repositories/SKILL.md"; do
    OUT="$(timeout --kill-after=10s 30s "$BIN" --audit-file "$cleanf")" || fail "POS-4 clean file flagged: $cleanf"
    echo "$OUT" | grep -q "^BELIEF_AUDIT_CLEAN " || fail "POS-4 unexpected output: $OUT"
done
for memf in \
    "$HOME/.claude/projects/-home-drakestapleton-aien-dev/memory/"*.md \
    "$HOME/.claude/projects/-home-drakestapleton/memory/"*.md \
    "$HOME/.codex/memories_v2/memory_summary.md"; do
    if [ -f "$memf" ]; then
        OUT="$(timeout --kill-after=10s 30s "$BIN" --audit-file "$memf")" || fail "POS-4 Spark memory drifted: $memf"
        echo "$OUT" | grep -q "^BELIEF_AUDIT_CLEAN " || fail "POS-4 memory unexpected output: $OUT"
    fi
done
echo "PASS: POS-4 all rules, skills, and Spark memories BELIEF_AUDIT_CLEAN"

echo "=== [8/11] NEG-1: --audit-file legacy retired-belief drift (rc=75) ==="
DRIFT_LEG="$TMPDIR_TEST/drift_legacy.md"
printf 'Old rule: Never push to a GitHub remote.\n' > "$DRIFT_LEG"
RC=0
OUT="$(timeout --kill-after=10s 30s "$BIN" --audit-file "$DRIFT_LEG")" || RC=$?
[ "$RC" -eq 75 ] || fail "NEG-1 expected rc=75, got rc=$RC ($OUT)"
echo "$OUT" | grep -q "^BELIEF_AUDIT_DRIFT_LEGACY " || fail "NEG-1 expected BELIEF_AUDIT_DRIFT_LEGACY, got: $OUT"
echo "PASS: NEG-1 legacy drift caught -> $OUT (rc=$RC)"

echo "=== [9/11] NEG-2: --audit-file mathematical FNV-64 hash drift (rc=75) ==="
DRIFT_HASH="$TMPDIR_TEST/drift_hash.md"
printf '%s\nSome doc.\n' "$STAMP_LINE" > "$DRIFT_HASH"
OUT_OK="$(timeout --kill-after=10s 30s "$BIN" --audit-file "$DRIFT_HASH")" || fail "NEG-2 baseline stamped file failed"
echo "$OUT_OK" | grep -q "^BELIEF_AUDIT_CLEAN " || fail "NEG-2 baseline expected CLEAN: $OUT_OK"
MUT_BELIEFS="$TMPDIR_TEST/mutated_beliefs.md"
cp "$REPO_ROOT/rules/CORE_BELIEFS.md" "$MUT_BELIEFS"
printf '\nIntent changed.\n' >> "$MUT_BELIEFS"
RC=0
OUT_MUT="$(OMEGA_PULSE_BELIEFS="$MUT_BELIEFS" timeout --kill-after=10s 30s "$BIN" --audit-file "$DRIFT_HASH")" || RC=$?
[ "$RC" -eq 75 ] || fail "NEG-2 expected rc=75 on mutated CORE_BELIEFS, got rc=$RC ($OUT_MUT)"
echo "$OUT_MUT" | grep -q "^BELIEF_AUDIT_DRIFT_HASH " || fail "NEG-2 expected BELIEF_AUDIT_DRIFT_HASH, got: $OUT_MUT"
echo "PASS: NEG-2 mutated CORE_BELIEFS auto-caught stale stamp -> $OUT_MUT (rc=$RC)"

echo "=== [10/11] NEG-3 & NEG-4: closed port + missing beliefs/boards ==="
PROBE_CLOSED="$(timeout --kill-after=10s 30s "$BIN" --probe-port 19999)" || fail "--probe-port 19999 non-zero exit"
echo "$PROBE_CLOSED" | grep -q "DOWN" || fail "NEG-3 expected DOWN for 19999, got: $PROBE_CLOSED"
echo "$PROBE_CLOSED" | grep -vq "UP" || fail "NEG-3 falsely reported UP for 19999: $PROBE_CLOSED"
echo "PASS: NEG-3 --probe-port 19999 -> $PROBE_CLOSED"

MISS_OUT="$TMPDIR_TEST/missing.json"
printf '' | OMEGA_PULSE_BELIEFS=/nonexistent/beliefs.md OMEGA_PULSE_BOARD=/nonexistent/board.md OMEGA_PULSE_DISCOVERY=/nonexistent/disc.md \
    timeout --kill-after=10s 30s "$BIN" --claude-hook > "$MISS_OUT" || fail "NEG-4 missing files crashed"
jq -e '
  .hookSpecificOutput.hookEventName == "SessionStart" and
  (.hookSpecificOutput.additionalContext | contains("BELIEFS: UNAVAILABLE")) and
  (.hookSpecificOutput.additionalContext | contains("board=\"UNAVAILABLE\"")) and
  (.hookSpecificOutput.additionalContext | contains("disc=UNAVAILABLE"))
' "$MISS_OUT" >/dev/null || fail "NEG-4 missing files invalid JSON or missing UNAVAILABLE"
echo "PASS: NEG-4 missing beliefs/boards -> rc=0, valid JSON with UNAVAILABLE"

echo "=== [11/11] NEG-5: JSON escaping of quotes and backslashes ==="
ESC_DISC="$TMPDIR_TEST/esc_disc.md"
printf '2026-12-13T14:25:00Z | NEW | DISC-TEST-ESC | tester | foundations | esc_probe | quote="hello" slash=C:\\tmp\\x\n' > "$ESC_DISC"
ESC_OUT="$TMPDIR_TEST/esc.json"
printf '{}' | OMEGA_PULSE_DISCOVERY="$ESC_DISC" \
    timeout --kill-after=10s 30s "$BIN" --claude-hook > "$ESC_OUT" || fail "NEG-5 escaping run failed"
jq -e '
  .hookSpecificOutput.hookEventName == "SessionStart" and
  (.hookSpecificOutput.additionalContext | contains("quote=\"hello\"")) and
  (.hookSpecificOutput.additionalContext | contains("slash=C:\\tmp\\x"))
' "$ESC_OUT" >/dev/null || fail "NEG-5 JSON escaping round-trip failed"
echo "PASS: NEG-5 JSON escaping valid and round-trips quotes + backslashes"

echo "LIVE_PULSE_GATE PASS (elapsed_ms=${ELAPSED_MS}, raw_bytes=${RAW_BYTES}, pos=4/4, neg=5/5)"
