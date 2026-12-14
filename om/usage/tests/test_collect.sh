#!/bin/sh
# SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
# Positive + NC-1..NC-4 test suite for omega-usage-collect (Linux & macOS).
set -eu

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
BIN="$ROOT/bin/omega-usage-collect"
[ -x "$BIN" ] || { echo "FAIL: missing $BIN"; exit 1; }

PASS=0
FAIL=0
ok()  { PASS=$((PASS + 1)); echo "PASS: $1"; }
bad() { FAIL=$((FAIL + 1)); echo "FAIL: $1"; }

TMPD="$(mktemp -d /tmp/omega_usage_test.XXXXXX)"
cleanup() {
  chmod -R u+rwx "$TMPD" 2>/dev/null || true
  rm -rf "$TMPD"
}
trap cleanup EXIT INT TERM

# 1. Self-check
if "$BIN" check | grep -q "^OMEGA_USAGE_CHECK PASS"; then
  ok "T1: check self-test"
else
  bad "T1: check self-test"
fi

# 2. Multi-harness positive fixture + NC-1 (Claude 4x streaming dup) + NC-2 (Codex 1B fork) + NC-4 (chmod 000 + symlink)
H_MAC="$TMPD/home_mac"
mkdir -p "$H_MAC/.claude/projects/projA" \
         "$H_MAC/.codex/sessions/2026/12/14" \
         "$H_MAC/.omp/agent/sessions" \
         "$H_MAC/.gemini/antigravity/brain/conv1" \
         "$H_MAC/.gemini/antigravity-cli/brain/conv2" \
         "$H_MAC/.pi/agent/sessions" \
         "$H_MAC/.grok/sessions/s1"

# Claude: 4 streaming chunks with SAME (id=msg_1, requestId=req_1) -> must count ONCE (100 + 1000 + 50 + 20 = 1170)
cat << "EOC" > "$H_MAC/.claude/projects/projA/sess1.jsonl"
{"timestamp":"2026-12-14T01:00:00Z","cwd":"/Users/drake/projA","sessionId":"cl-s1","requestId":"req_1","message":{"id":"msg_1","model":"claude-opus-5-5","usage":{"input_tokens":10,"cache_read_input_tokens":1000,"cache_creation_input_tokens":50,"output_tokens":5}}}
{"timestamp":"2026-12-14T01:00:01Z","cwd":"/Users/drake/projA","sessionId":"cl-s1","requestId":"req_1","message":{"id":"msg_1","model":"claude-opus-5-5","usage":{"input_tokens":100,"cache_read_input_tokens":1000,"cache_creation_input_tokens":50,"output_tokens":20}}}
{"timestamp":"2026-12-14T01:00:02Z","cwd":"/Users/drake/projA","sessionId":"cl-s1","requestId":"req_1","message":{"id":"msg_1","model":"claude-opus-5-5","usage":{"input_tokens":100,"cache_read_input_tokens":1000,"cache_creation_input_tokens":50,"output_tokens":20}}}
{"timestamp":"2026-12-14T01:00:03Z","cwd":"/Users/drake/projA","sessionId":"cl-s1","requestId":"req_1","message":{"id":"msg_1","model":"claude-opus-5-5","usage":{"input_tokens":100,"cache_read_input_tokens":1000,"cache_creation_input_tokens":50,"output_tokens":20}}}
{"timestamp":"2026-12-14T01:00:04Z","cwd":"/Users/drake/projA","sessionId":"cl-s1","requestId":"req_2","message":{"id":"msg_2","model":"<synthetic>","usage":{"input_tokens":999,"output_tokens":999}}}
EOC

# Codex: NC-2 forked thread inheriting 1,000,000,000 parent tokens on turn 1 (last=50000), then +80000 -> total=130000 (uncached=10000, cached=100000, out=20000)
cat << "EOX" > "$H_MAC/.codex/sessions/2026/12/14/rollout-1.jsonl"
{"timestamp":"2026-12-14T02:00:00Z","type":"session_meta","payload":{"id":"cx-s1","cwd":"/Users/drake/projB"}}
{"timestamp":"2026-12-14T02:00:01Z","type":"turn_context","payload":{"model":"gpt-6.3-astra"}}
{"timestamp":"2026-12-14T02:00:02Z","type":"event_msg","payload":{"type":"token_count","info":{"total_token_usage":{"input_tokens":900040000,"cached_input_tokens":900000000,"output_tokens":100010000,"reasoning_output_tokens":5000,"total_tokens":1000000000},"last_token_usage":{"input_tokens":45000,"cached_input_tokens":40000,"output_tokens":5000,"reasoning_output_tokens":1000,"total_tokens":50000}}}}
{"timestamp":"2026-12-14T02:00:05Z","type":"event_msg","payload":{"type":"token_count","info":{"total_token_usage":{"input_tokens":900105000,"cached_input_tokens":900060000,"output_tokens":100025000,"reasoning_output_tokens":7000,"total_tokens":1000080000},"last_token_usage":{"input_tokens":65000,"cached_input_tokens":60000,"output_tokens":15000,"reasoning_output_tokens":2000,"total_tokens":80000}}}}
EOX

# OMP + Pi + Antigravity IDE + Antigravity CLI + Grok
cat << "EOO" > "$H_MAC/.omp/agent/sessions/omp1.jsonl"
{"type":"message","id":"omp_1","timestamp":"2026-12-14T03:00:00Z","cwd":"/Users/drake/projC","message":{"model":"claude-sonnet-5-5","usage":{"input":10,"cacheRead":200,"cacheWrite":30,"output":40,"totalTokens":280}}}
EOO
cat << "EOA" > "$H_MAC/.gemini/antigravity/brain/conv1/transcript.jsonl"
{"step_index":1,"created_at":"2026-12-14T04:00:00Z","model":"gemini-4-neon-high","input_tokens":50,"cache_read_tokens":500,"output_tokens":25}
{"step_index":1,"created_at":"2026-12-14T04:00:00Z","model":"gemini-4-neon-high","input_tokens":50,"cache_read_tokens":500,"output_tokens":25}
EOA
cat << "EOCLI" > "$H_MAC/.gemini/antigravity-cli/brain/conv2/transcript.jsonl"
{"step_index":2,"created_at":"2026-12-14T04:05:00Z","model":"gemini-4-neon","input_tokens":20,"cache_read_tokens":100,"output_tokens":10}
EOCLI
cat << "EOP" > "$H_MAC/.pi/agent/sessions/pi1.jsonl"
{"type":"message","id":"pi_1","timestamp":"2026-12-14T04:10:00Z","cwd":"/Users/drake/projP","message":{"model":"gemini-4-neon","usage":{"input":5,"cacheRead":90,"cacheWrite":0,"output":5,"totalTokens":100}}}
EOP
cat << "EOG" > "$H_MAC/.grok/sessions/s1/updates.jsonl"
{"type":"turn_completed","id":"gr_1","timestamp":"2026-12-14T04:15:00Z","model":"grok-4.7-build","usage":{"input_tokens":10,"cache_read_input_tokens":40,"cache_creation_input_tokens":0,"output_tokens":10}}
EOG

# NC-4: chmod 000 dir + symlink loop inside scan root
mkdir -p "$H_MAC/.claude/projects/locked_dir"
echo "{\"broken\":true}" > "$H_MAC/.claude/projects/locked_dir/bad.jsonl"
chmod 000 "$H_MAC/.claude/projects/locked_dir"
ln -s "$H_MAC/.claude/projects" "$H_MAC/.claude/projects/self_loop"

OUT_MAC="$TMPD/out_mac"
"$BIN" scan --host macbook --root "$H_MAC" --out "$OUT_MAC"
if "$BIN" verify "$OUT_MAC" | grep -q "^OMEGA_USAGE_VERIFY PASS"; then
  ok "T2: macbook fixture scan + verify PASS (NC-4 chmod 000 & symlink skipped)"
else
  bad "T2: macbook fixture scan + verify"
fi

# Assert NC-1: Claude total = 1170 (not 4x)
if grep -q "claude	claude-opus-5-5	projA	1	1	100	1000	50	20	0	1170$" "$OUT_MAC/daily.tsv"; then
  ok "NC-1: Claude streaming 4x dedup + <synthetic> excluded (total=1170)"
else
  bad "NC-1: Claude streaming dedup failed: $(grep claude "$OUT_MAC/daily.tsv" || true)"
fi

# Assert NC-2: Codex forked total = 130000 (not 1B+)
if grep -q "codex	gpt-6.3-astra	projB	1	2	10000	100000	0	20000	3000	130000$" "$OUT_MAC/daily.tsv"; then
  ok "NC-2: Codex forked-thread 1B inheritance prevented (total=130000)"
else
  bad "NC-2: Codex forked-thread check failed: $(grep codex "$OUT_MAC/daily.tsv" || true)"
fi

# Assert Antigravity step_index dedup (575 not 1150)
if grep -q "antigravity-ide	gemini-4-neon-high	-	1	1	50	500	0	25	0	575$" "$OUT_MAC/daily.tsv"; then
  ok "T3: Antigravity step_index dedup PASS (total=575)"
else
  bad "T3: Antigravity step_index dedup failed"
fi

# 3. Idempotency check
M1_SUM="$(cat "$OUT_MAC/manifest.tsv" | cut -f8-10)"
"$BIN" scan --host macbook --root "$H_MAC" --out "$OUT_MAC"
M2_SUM="$(cat "$OUT_MAC/manifest.tsv" | cut -f8-10)"
if [ "$M1_SUM" = "$M2_SUM" ]; then
  ok "T4: Idempotent re-scan preserves exact FNV-64 digests"
else
  bad "T4: Idempotent re-scan mismatch ($M1_SUM vs $M2_SUM)"
fi

# 4. Spark fixture (with excluded macbook mirror + serving log) + multi-host merge
H_SPK="$TMPD/home_spk"
mkdir -p "$H_SPK/.local/state/aien-q36" \
         "$H_SPK/archive/agent-chats/raw/claude/macbook/projX" \
         "$H_SPK/archive/agent-chats/raw/muse/spark"
cat << "EOM" > "$H_SPK/archive/agent-chats/raw/claude/macbook/projX/mirror.jsonl"
{"timestamp":"2026-12-14T05:00:00Z","cwd":"/Users/drake/projX","sessionId":"mir","requestId":"r1","message":{"id":"m1","model":"claude-opus-5-5","usage":{"input_tokens":999999,"output_tokens":999999}}}
EOM
cat << "EOMS" > "$H_SPK/archive/agent-chats/raw/muse/spark/m1.jsonl"
{"timestamp":"2026-12-14T05:01:00Z","cwd":"/home/drake/projM","id":"mu1","model":"muse-1","usage":{"input":10,"cacheRead":20,"cacheWrite":0,"output":5,"totalTokens":35}}
EOMS
cat << "EOSRV" > "$H_SPK/.local/state/aien-q36/q36.log"
2026-12-14T05:02:00Z chatcmpl-abc1 prompt 500 tok, reply 40 tok
2026-12-14T05:02:00Z chatcmpl-abc1 prompt 500 tok, reply 40 tok
EOSRV

OUT_SPK="$TMPD/out_spk"
OUT_MRG="$TMPD/out_mrg"
"$BIN" scan --host spark --root "$H_SPK" --out "$OUT_SPK"
if ! grep -q "projX" "$OUT_SPK/daily.tsv" && grep -q "q36-35b	q36-35b	1	500	40	540$" "$OUT_SPK/serving_daily.tsv"; then
  ok "T5: Spark mirror excluded & q36 serving deduped (500+40=540)"
else
  bad "T5: Spark mirror or serving failed"
fi

"$BIN" merge "$OUT_MAC" "$OUT_SPK" "$OUT_MRG"
if "$BIN" verify "$OUT_MRG" | grep -q "^OMEGA_USAGE_VERIFY PASS" && grep -q "macbook" "$OUT_MRG/daily.tsv" && grep -q "spark" "$OUT_MRG/daily.tsv"; then
  ok "T6: Multi-host merge + verify PASS"
else
  bad "T6: Multi-host merge + verify"
fi

# 5. NC-3: 1-byte tamper refused fail-closed (rc=65)
printf "X" >> "$OUT_MAC/daily.tsv"
set +e
"$BIN" verify "$OUT_MAC" >/dev/null 2>&1
RC_VFY=$?
"$BIN" merge "$OUT_MAC" "$OUT_SPK" "$TMPD/out_bad" >/dev/null 2>&1
RC_MRG=$?
set -e
if [ "$RC_VFY" -eq 65 ] && [ "$RC_MRG" -eq 65 ]; then
  ok "NC-3: 1-byte tamper refused fail-closed (verify rc=$RC_VFY, merge rc=$RC_MRG)"
else
  bad "NC-3: tamper check expected rc=65, got verify=$RC_VFY merge=$RC_MRG"
fi

# 6. T7 (NC-10): Archive-mirror 2x dedup on Spark + T8 (NC-11): >128 KB long-line tail preservation
FIX_M4="$TMPD/home_m4"
OUT_M4="$TMPD/out_m4"
mkdir -p "$FIX_M4/.omp/agent/sessions/p1" "$FIX_M4/archive/agent-chats/raw/omp/spark/p1" "$OUT_M4"
cat > "$FIX_M4/.omp/agent/sessions/p1/s_dup.jsonl" << 'EOF'
{"type":"message","id":"dup1","timestamp":"2026-12-10T10:00:00Z","message":{"role":"assistant","model":"claude-opus-4-6","usage":{"input":10,"cacheRead":20,"cacheWrite":30,"output":40,"totalTokens":100}}}
EOF
cp "$FIX_M4/.omp/agent/sessions/p1/s_dup.jsonl" "$FIX_M4/archive/agent-chats/raw/omp/spark/p1/s_dup.jsonl"

# >128 KB synthetic OMP line (head timestamp + 145 KB padding + tail usage)
PAD="$(printf '%0145000d' 0 | tr '0' 'A')"
printf '{"type":"message","id":"long1","timestamp":"2026-12-11T10:00:00Z","message":{"role":"assistant","content":[{"type":"thinking","thinkingSignature":"%s"}],"model":"claude-opus-4-6","usage":{"input":10,"cacheRead":20,"cacheWrite":30,"output":40,"totalTokens":100}}}\n' "$PAD" > "$FIX_M4/.omp/agent/sessions/p1/s_long.jsonl"

"$BIN" scan --host spark --root "$FIX_M4" --out "$OUT_M4"
DUP_TOT="$(awk -F'\t' 'NR>1 && $1=="2026-12-10"{s+=$13} END{print s+0}' "$OUT_M4/daily.tsv")"
LONG_TOT="$(awk -F'\t' 'NR>1 && $1=="2026-12-11"{s+=$13} END{print s+0}' "$OUT_M4/daily.tsv")"
if [ "$DUP_TOT" -eq 100 ]; then
  ok "T7 (NC-10): archive-mirror 2x dedup keeps exact 1x total (total=$DUP_TOT)"
else
  bad "T7 (NC-10): expected 100 for duplicated archive file, got $DUP_TOT"
fi
if [ "$LONG_TOT" -eq 100 ]; then
  ok "T8 (NC-11): >128 KB long-line tail preservation extracts usage (total=$LONG_TOT)"
else
  bad "T8 (NC-11): expected 100 from 145 KB line tail, got $LONG_TOT"
fi

echo "SUMMARY: pass=$PASS fail=$FAIL"
[ "$FAIL" -eq 0 ]
