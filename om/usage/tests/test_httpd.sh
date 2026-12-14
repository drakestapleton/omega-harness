#!/bin/sh
# SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
# test_httpd.sh: Verification suite for omega-usage-httpd + AienOS UI (H1..H6, NC-5..NC-7).
set -eu

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
COLLECT="$ROOT/bin/omega-usage-collect"
HTTPD="$ROOT/bin/omega-usage-httpd"
PORT="${OMEGA_USAGE_TEST_PORT:-18295}"

[ -x "$COLLECT" ] || { echo "FAIL: missing $COLLECT (run build.sh first)" >&2; exit 2; }
[ -x "$HTTPD" ] || { echo "FAIL: missing $HTTPD (run build.sh first)" >&2; exit 2; }

TMP="$(mktemp -d)"
PID=""
cleanup() {
  if [ -n "$PID" ]; then
    kill "$PID" 2>/dev/null || true
    wait "$PID" 2>/dev/null || true
  fi
  rm -rf "$TMP"
}
trap cleanup EXIT INT TERM

PASS=0
FAIL=0
pass() { PASS=$((PASS + 1)); printf 'PASS: %s\n' "$1"; }
fail() { FAIL=$((FAIL + 1)); printf 'FAIL: %s\n' "$1" >&2; }

# H1: check self-test
if "$HTTPD" check | grep -q "OMEGA_USAGE_HTTPD_CHECK PASS"; then
  pass "H1: omega-usage-httpd check self-test"
else
  fail "H1: omega-usage-httpd check failed"
fi

# Build verified fixture ledger
FIX="$TMP/fixture"
OUT="$TMP/ledger"
mkdir -p "$FIX/.claude/projects/p1" "$OUT"
cat > "$FIX/.claude/projects/p1/s1.jsonl" << 'EOF'
{"type":"assistant","timestamp":"2026-12-10T10:00:00Z","cwd":"/home/u/demo","sessionId":"s1","requestId":"r1","message":{"id":"m1","model":"claude-opus-4-6","usage":{"input_tokens":100,"cache_creation_input_tokens":50,"cache_read_input_tokens":200,"output_tokens":30}}}
EOF
"$COLLECT" scan --host macbook --root "$FIX" --out "$OUT"

# Start loopback httpd
"$HTTPD" --port "$PORT" --ledger "$OUT" --ui "$ROOT/ui" --pricing "$ROOT/specs/pricing.tsv" > "$TMP/httpd.log" 2>&1 &
PID="$!"

# Wait up to 3s for listener
i=0
while [ "$i" -lt 30 ]; do
  if curl -fsS "http://127.0.0.1:$PORT/api/health" > "$TMP/health.json" 2>/dev/null; then
    break
  fi
  sleep 0.1
  i=$((i + 1))
done

# H2: All valid GET/HEAD routes + security headers
H2_OK=1
curl -fsSI "http://127.0.0.1:$PORT/" > "$TMP/hdr.txt" 2>/dev/null || H2_OK=0
grep -qi "X-Content-Type-Options: nosniff" "$TMP/hdr.txt" || H2_OK=0
grep -qi "Content-Security-Policy:" "$TMP/hdr.txt" || H2_OK=0
curl -fsS "http://127.0.0.1:$PORT/" | grep -q "usage-lockup.svg" || H2_OK=0
curl -fsS "http://127.0.0.1:$PORT/assets/tokens.css" | grep -q "\-\-bg-primary" || H2_OK=0
curl -fsS "http://127.0.0.1:$PORT/assets/components.css" | grep -q "\.si-stat" || H2_OK=0
curl -fsS "http://127.0.0.1:$PORT/assets/aienos-lockup.svg" | grep -q "<svg" || H2_OK=0
curl -fsS "http://127.0.0.1:$PORT/assets/aienos-lockup-on-light.svg" | grep -q "<svg" || H2_OK=0
curl -fsS "http://127.0.0.1:$PORT/assets/usage-lockup.svg" | grep -q "<svg" || H2_OK=0
curl -fsS "http://127.0.0.1:$PORT/assets/usage-lockup-on-light.svg" | grep -q "<svg" || H2_OK=0
curl -fsS "http://127.0.0.1:$PORT/api/health" | grep -q '"verified":true' || H2_OK=0
curl -fsS "http://127.0.0.1:$PORT/api/daily.tsv" | grep -q "claude-opus-4-6" || H2_OK=0
curl -fsS "http://127.0.0.1:$PORT/api/sessions.tsv" | grep -q "session_id" || H2_OK=0
curl -fsS "http://127.0.0.1:$PORT/api/serving.tsv" | grep -q "model" || H2_OK=0
curl -fsS "http://127.0.0.1:$PORT/api/manifest.tsv" | grep -q "macbook" || H2_OK=0
curl -fsS "http://127.0.0.1:$PORT/api/pricing.tsv" | grep -q "model_prefix" || H2_OK=0
HEAD_LEN="$(curl -fsS --head "http://127.0.0.1:$PORT/api/health" | grep -i "^HTTP/" | head -n 1 || true)"
case "$HEAD_LEN" in *"200 OK"*) ;; *) H2_OK=0 ;; esac
if [ "$H2_OK" -eq 1 ]; then
  pass "H2: GET/HEAD routes, security headers, SVG assets, and TSV APIs return 200"
else
  fail "H2: route or security header check failed"
fi

# H3 (NC-6): POST refused with 405
CODE_POST="$(curl -s -o /dev/null -w '%{http_code}' -X POST "http://127.0.0.1:$PORT/api/health" || true)"
if [ "$CODE_POST" = "405" ]; then
  pass "H3 (NC-6): POST /api/health refused with 405 Method Not Allowed"
else
  fail "H3 (NC-6): expected 405 on POST, got $CODE_POST"
fi

# H4 (NC-7): traversal and missing route return 404
CODE_TRAV="$(curl -s --path-as-is -o /dev/null -w '%{http_code}' "http://127.0.0.1:$PORT/../etc/passwd" || true)"
CODE_MISS="$(curl -s -o /dev/null -w '%{http_code}' "http://127.0.0.1:$PORT/api/nonexistent" || true)"
if [ "$CODE_TRAV" = "404" ] && [ "$CODE_MISS" = "404" ]; then
  pass "H4 (NC-7): traversal /../etc/passwd and missing routes return 404"
else
  fail "H4 (NC-7): expected 404/404, got trav=$CODE_TRAV miss=$CODE_MISS"
fi

# H5 (NC-5): 1-byte tamper triggers 503 fail-closed on health & TSV APIs
printf 'X' >> "$OUT/daily.tsv"
CODE_H_BAD="$(curl -s -o "$TMP/hbad.json" -w '%{http_code}' "http://127.0.0.1:$PORT/api/health" || true)"
CODE_D_BAD="$(curl -s -o /dev/null -w '%{http_code}' "http://127.0.0.1:$PORT/api/daily.tsv" || true)"
if [ "$CODE_H_BAD" = "503" ] && [ "$CODE_D_BAD" = "503" ] && grep -q '"verified":false' "$TMP/hbad.json"; then
  pass "H5 (NC-5): 1-byte tamper rejected fail-closed with 503 on /api/health and /api/daily.tsv"
else
  fail "H5 (NC-5): expected 503/503 verified=false, got health=$CODE_H_BAD daily=$CODE_D_BAD"
fi

# H6: Zero external URLs in ui/index.html (excluding SVG xmlns) and components.css
EXT_UI="$(grep -nE "https?://" "$ROOT/ui/index.html" | grep -v "http://www\.w3\.org/2000/svg" || true)"
EXT_CSS="$(grep -nE "https?://|fonts\.googleapis" "$ROOT/ui/assets/components.css" || true)"
if [ -z "$EXT_UI" ] && [ -z "$EXT_CSS" ]; then
  pass "H6: zero external network URLs in ui/index.html and ui/assets/components.css"
else
  fail "H6: found external URLs in UI"
fi

# H7 (NC-12): POST /api/agent oversized body -> 413, unreachable router -> 502, server stays healthy
kill "$PID" 2>/dev/null || true
wait "$PID" 2>/dev/null || true
PORT2=$((PORT + 2))
"$HTTPD" --port "$PORT2" --router-port 18299 --ledger "$OUT" --ui "$ROOT/ui" --pricing "$ROOT/specs/pricing.tsv" > "$TMP/httpd2.log" 2>&1 &
PID="$!"
i=0
while [ "$i" -lt 30 ]; do
  if curl -s -o /dev/null "http://127.0.0.1:$PORT2/api/pricing.tsv" 2>/dev/null; then
    break
  fi
  sleep 0.1
  i=$((i + 1))
done
BIG_BODY="$(printf '%017000d' 0 | tr '0' 'a')"
CODE_413="$(curl -s -o /dev/null -w '%{http_code}' -X POST -H "Expect:" -H "Content-Type: application/json" -d "$BIG_BODY" "http://127.0.0.1:$PORT2/api/agent" || true)"
CODE_502="$(curl -s -o "$TMP/b502.json" -w '%{http_code}' -X POST -H "Content-Type: application/json" -d '{"messages":[{"role":"user","content":"hi"}]}' "http://127.0.0.1:$PORT2/api/agent" || true)"
CODE_AFTER="$(curl -s -o /dev/null -w '%{http_code}' "http://127.0.0.1:$PORT2/api/pricing.tsv" || true)"
if [ "$CODE_413" = "413" ] && [ "$CODE_502" = "502" ] && grep -q "router_unavailable" "$TMP/b502.json" && [ "$CODE_AFTER" = "200" ]; then
  pass "H7 (NC-12): POST /api/agent 413 oversized & 502 unreachable router handled cleanly"
else
  fail "H7 (NC-12): expected 413/502/200, got 413=$CODE_413 502=$CODE_502 after=$CODE_AFTER"
fi

printf 'SUMMARY: pass=%s fail=%s\n' "$PASS" "$FAIL"
[ "$FAIL" -eq 0 ]
