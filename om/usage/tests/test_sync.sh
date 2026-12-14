#!/bin/sh
# SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
# test_sync.sh: Verify omega-usage-sync.sh local scan, offline peer resilience (NC-8),
# tampered peer refusal (NC-9), and verified multi-host merge.
set -eu

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
COLLECT="$ROOT/bin/omega-usage-collect"
SYNC="$ROOT/deploy/omega-usage-sync.sh"

[ -x "$COLLECT" ] || { echo "FAIL: missing $COLLECT" >&2; exit 2; }
[ -x "$SYNC" ] || { echo "FAIL: missing $SYNC" >&2; exit 2; }

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT INT TERM

PASS=0
FAIL=0
pass() { PASS=$((PASS + 1)); printf 'PASS: %s\n' "$1"; }
fail() { FAIL=$((FAIL + 1)); printf 'FAIL: %s\n' "$1" >&2; }

H1="$TMP/home_mac"
S1="$TMP/state_mac"
mkdir -p "$H1/.claude/projects/p1" "$S1"
cat > "$H1/.claude/projects/p1/m1.jsonl" << 'EOF'
{"type":"assistant","timestamp":"2026-12-10T10:00:00Z","cwd":"/home/u/demo","sessionId":"ms1","requestId":"mr1","message":{"id":"mm1","model":"claude-opus-4-6","usage":{"input_tokens":100,"cache_creation_input_tokens":0,"cache_read_input_tokens":0,"output_tokens":50}}}
EOF

# S1: Local-only sync
if OMEGA_USAGE_HOST=macbook OMEGA_USAGE_HOME="$H1" OMEGA_USAGE_STATE="$S1" OMEGA_USAGE_COLLECT="$COLLECT" OMEGA_USAGE_PEER_NAME=spark OMEGA_USAGE_PEER_SSH="" sh "$SYNC" macbook && "$COLLECT" verify "$S1/merged" >/dev/null && grep -q "macbook" "$S1/merged/daily.tsv"; then
  pass "S1: local-only sync creates verified local and merged ledgers"
else
  fail "S1: local-only sync failed"
fi

# S2 (NC-8): Offline peer SSH does not fail sync or corrupt merged ledger
if OMEGA_USAGE_HOST=macbook OMEGA_USAGE_HOME="$H1" OMEGA_USAGE_STATE="$S1" OMEGA_USAGE_COLLECT="$COLLECT" OMEGA_USAGE_PEER_NAME=spark OMEGA_USAGE_PEER_SSH=192.0.2.1 OMEGA_USAGE_SSH_TIMEOUT=1 sh "$SYNC" macbook 2>"$TMP/s2.err" && "$COLLECT" verify "$S1/merged" >/dev/null && grep -qi "WARN:" "$TMP/s2.err"; then
  pass "S2 (NC-8): offline peer unreachable degrades cleanly with rc=0 and verified merged ledger"
else
  fail "S2 (NC-8): offline peer broke sync"
fi

# S3 (NC-9): Tampered peer ledger in peers/spark is refused fail-closed
H2="$TMP/home_spark"
mkdir -p "$H2/.claude/projects/p2" "$S1/peers/spark"
cat > "$H2/.claude/projects/p2/sp1.jsonl" << 'EOF'
{"type":"assistant","timestamp":"2026-12-10T11:00:00Z","cwd":"/home/u/sp","sessionId":"ss1","requestId":"sr1","message":{"id":"sm1","model":"claude-opus-4-6","usage":{"input_tokens":200,"cache_creation_input_tokens":0,"cache_read_input_tokens":0,"output_tokens":100}}}
EOF
"$COLLECT" scan --host spark --root "$H2" --out "$S1/peers/spark"
printf 'Z' >> "$S1/peers/spark/daily.tsv"
if OMEGA_USAGE_HOST=macbook OMEGA_USAGE_HOME="$H1" OMEGA_USAGE_STATE="$S1" OMEGA_USAGE_COLLECT="$COLLECT" OMEGA_USAGE_PEER_NAME=spark OMEGA_USAGE_PEER_SSH="" sh "$SYNC" macbook 2>"$TMP/s3.err" && "$COLLECT" verify "$S1/merged" >/dev/null && grep -qi "refusing unverified peer" "$TMP/s3.err" && ! grep -q "spark" "$S1/merged/daily.tsv"; then
  pass "S3 (NC-9): tampered peer ledger refused fail-closed; merged keeps verified local only"
else
  fail "S3 (NC-9): tampered peer was not refused cleanly"
fi

# S4: Verified peer ledger merges cleanly into multi-host merged ledger
"$COLLECT" scan --host spark --root "$H2" --out "$S1/peers/spark"
if OMEGA_USAGE_HOST=macbook OMEGA_USAGE_HOME="$H1" OMEGA_USAGE_STATE="$S1" OMEGA_USAGE_COLLECT="$COLLECT" OMEGA_USAGE_PEER_NAME=spark OMEGA_USAGE_PEER_SSH="" sh "$SYNC" macbook && "$COLLECT" verify "$S1/merged" >/dev/null && grep -q "macbook" "$S1/merged/daily.tsv" && grep -q "spark" "$S1/merged/daily.tsv"; then
  pass "S4: verified peer + local merge produces verified dual-host ledger"
else
  fail "S4: verified dual-host merge failed"
fi

printf 'SUMMARY: pass=%s fail=%s\n' "$PASS" "$FAIL"
[ "$FAIL" -eq 0 ]
