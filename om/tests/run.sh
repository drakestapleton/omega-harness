#!/bin/sh
# SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
# Pure POSIX sh verification runner for omega-harness/om (build, purity, inspector, unit, mock E2E, negative controls).
set -eu

SCRIPT_DIR="$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)"
OM_ROOT="$(CDPATH= cd -- "$SCRIPT_DIR/.." && pwd)"
REPO_ROOT="$(CDPATH= cd -- "$OM_ROOT/.." && pwd)"
BIN_DIR="$OM_ROOT/bin"
SRC_DIR="$OM_ROOT/src"

HOST_OS="$(uname -s)"
HOST_ARCH="$(uname -m)"
PASS_CNT=0
TMP_DIR="$(mktemp -d /tmp/om_test_run.XXXXXX)"
MR_PID=""
RT_PID=""

cleanup() {
  if [ -n "$RT_PID" ]; then
    kill "$RT_PID" >/dev/null 2>&1 || true
    wait "$RT_PID" >/dev/null 2>&1 || true
  fi
  if command -v pkill >/dev/null 2>&1; then
    pkill -f "$TMP_DIR/rt_ka.log" >/dev/null 2>&1 || true
  fi
  if [ -n "$MR_PID" ]; then
    kill "$MR_PID" >/dev/null 2>&1 || true
    wait "$MR_PID" >/dev/null 2>&1 || true
  fi
  rm -rf "$TMP_DIR"
}
trap cleanup EXIT INT TERM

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

assert_file_contains() {
  file="$1"
  pat="$2"
  label="$3"
  if ! grep -F -q -- "$pat" "$file"; then
    echo "--- FILE ($file) ---" >&2
    cat "$file" >&2
    fail "$label: missing expected substring: $pat"
  fi
}

check_binary_purity() {
  bin="$1"
  name="$(basename "$bin")"
  [ -x "$bin" ] || fail "missing executable $bin"
  finfo="$(file "$bin")"
  if [ "$HOST_OS" = "Linux" ]; then
    assert_contains "$finfo" "ELF 64-bit LSB executable, ARM aarch64" "file($name)"
    assert_contains "$finfo" "statically linked" "file($name) static"
    if command -v readelf >/dev/null 2>&1; then
      dyn="$(readelf -d "$bin" 2>&1 || true)"
      if printf '%s' "$dyn" | grep -E -q 'NEEDED|Shared library'; then
        fail "readelf -d($name) non-static dynamic deps: $dyn"
      fi
    elif command -v ldd >/dev/null 2>&1; then
      lddout="$(ldd "$bin" 2>&1 || true)"
      if ! printf '%s' "$lddout" | grep -E -q 'not a dynamic executable|statically linked'; then
        fail "ldd($name) non-static dynamic deps: $lddout"
      fi
    fi
    pass "purity $name (aarch64 static Linux ELF, zero dynamic deps)"
  else
    assert_contains "$finfo" "Mach-O 64-bit executable arm64" "file($name)"
    deps="$(otool -L "$bin" | tail -n +2 | sed 's/^[[:space:]]*//' | awk '{print $1}')"
    [ "$deps" = "/usr/lib/libSystem.B.dylib" ] || fail "otool -L($name) non-pure deps: $deps"
    pass "purity $name (arm64 Mach-O, libSystem.B.dylib only)"
  fi
}

start_mock_router() {
  log_file="$1"
  shift
  port_file="$TMP_DIR/mr.port"
  rm -f "$port_file" "$log_file"
  "$BIN_DIR/mock-router" --port 0 --port-file "$port_file" --log-file "$log_file" "$@" >"$TMP_DIR/mr.stdout" 2>"$TMP_DIR/mr.stderr" &
  MR_PID=$!
  i=0
  while [ ! -s "$port_file" ] && [ "$i" -lt 60 ]; do
    sleep 0.05
    i=$((i + 1))
  done
  [ -s "$port_file" ] || fail "mock-router did not write port file"
  MR_PORT="$(tr -d ' \r\n' < "$port_file")"
  [ -n "$MR_PORT" ] || fail "empty mock-router port"
  BASE_URL="http://127.0.0.1:$MR_PORT"
}

stop_mock_router() {
  if [ -n "$MR_PID" ]; then
    kill "$MR_PID" >/dev/null 2>&1 || true
    wait "$MR_PID" >/dev/null 2>&1 || true
    MR_PID=""
  fi
}

echo "=== 1. Build Pure-Omega Targets ==="
sh "$OM_ROOT/build.sh" unit-tests
sh "$OM_ROOT/build.sh" mock-router
if [ -f "$SRC_DIR/cli_defs.om" ] && [ -f "$SRC_DIR/tools.om" ] && [ -f "$SRC_DIR/principia.om" ] && [ -f "$SRC_DIR/cli.om" ]; then
  sh "$OM_ROOT/build.sh" omega
fi
if [ -f "$OM_ROOT/router/omega_router.om" ]; then
  sh "$OM_ROOT/build.sh" omega-router
fi
pass "build pure-om targets"

echo "=== 2. Source & Binary Purity Checks ==="
bad_src="$(find "$OM_ROOT" -type f \( -name '*.py' -o -name '*.js' -o -name '*.ts' -o -name '*.c' -o -name '*.h' \))"
[ -z "$bad_src" ] || fail "forbidden non-.om source files under om/: $bad_src"
pass "zero .py/.js/.ts/.c/.h files in om/"
check_binary_purity "$BIN_DIR/unit-tests"
check_binary_purity "$BIN_DIR/mock-router"
if [ -x "$BIN_DIR/omega" ]; then
  check_binary_purity "$BIN_DIR/omega"
  [ -L "$BIN_DIR/q36-chat" ] || fail "expected $BIN_DIR/q36-chat compatibility symlink"
fi
if [ -x "$BIN_DIR/omega-router" ]; then
  rfinfo="$(file "$BIN_DIR/omega-router")"
  assert_contains "$rfinfo" "ELF 64-bit LSB executable, ARM aarch64" "file(omega-router)"
  assert_contains "$rfinfo" "statically linked" "file(omega-router) static"
  pass "purity omega-router (aarch64 static Linux ELF, zero dynamic deps)"
fi

echo "=== 3. Omega Inspector Strict Gate ==="
INSP_BIN="${OMEGA_INSPECTOR:-$HOME/.local/bin/omega-inspector}"
[ -x "$INSP_BIN" ] || fail "omega-inspector not found at $INSP_BIN"
sh "$REPO_ROOT/scripts/check-omega-inspector.sh" --self-test >/dev/null
pass "omega-inspector --self-test"
OMEGA_INSPECTOR_STRICT=1 OMEGA_INSPECTOR_OM2=1 sh "$REPO_ROOT/scripts/check-omega-inspector.sh" "$SRC_DIR"/*.om "$OM_ROOT"/router/*.om "$SCRIPT_DIR"/*.om
pass "omega-inspector --strict clean across all om/ .om files"

echo "=== 4. Pure-.om Unit Tests ==="
ut_out="$("$BIN_DIR/unit-tests")"
printf '%s\n' "$ut_out"
assert_contains "$ut_out" "UNIT_TESTS_PASS" "unit-tests"
pass "unit-tests"

echo "=== 5. Mock Router Standalone Loopback & Fixture Negative Controls ==="
LOG_FILE="$TMP_DIR/mr_standalone.jsonl"
start_mock_router "$LOG_FILE"
health_out="$(curl -sS "http://127.0.0.1:$MR_PORT/health")"
assert_contains "$health_out" '"engine":"mock-router"' "GET /health"
models_out="$(curl -sS "http://127.0.0.1:$MR_PORT/v1/models")"
assert_contains "$models_out" 'qwen3.6-35b-a3b-swarm-8' "GET /v1/models"
cjson_out="$(curl -sS "http://127.0.0.1:$MR_PORT/chunked-json")"
assert_contains "$cjson_out" '"chunked":"ok"' "GET /chunked-json"
csse_out="$(curl -sS -N "http://127.0.0.1:$MR_PORT/chunked-sse")"
assert_contains "$csse_out" 'CHUNKED_SSE_OK' "GET /chunked-sse"
stop_mock_router
pass "mock-router standalone HTTP + chunked + SSE loopback"

# Direct negative control: hazard .om fixture (unbounded while + nested new -> rc=5)
printf 'fn main to int\nwhile true\n  if true\n    z = new uchar 4 0\n  end\nend\nret 0\nend\n' > "$TMP_DIR/bad_hazard.om"
set +e
haz_out="$("$INSP_BIN" scan "$TMP_DIR/bad_hazard.om" --strict --json 2>&1)"
haz_rc=$?
set -e
[ "$haz_rc" -eq 5 ] || fail "expected rc=5 on hazard .om, got $haz_rc ($haz_out)"
assert_contains "$haz_out" '"unbounded_while":1' "hazard scan unbounded_while"
pass "negative control: omega-inspector scan hazard .om (rc=5)"

# Direct negative control: OMSC01 1-bit tamper -> rc=61
printf 'step1\nstep2\n' > "$TMP_DIR/trace.txt"
"$INSP_BIN" bisect "$TMP_DIR/trace.txt" --capsule-out "$TMP_DIR/valid.omp" --json >/dev/null
"$INSP_BIN" verify-capsule "$TMP_DIR/valid.omp" >/dev/null
orig_b="$(dd if="$TMP_DIR/valid.omp" bs=1 skip=600 count=1 2>/dev/null | od -An -tu1 | tr -d ' \n')"
flip_b="$((orig_b ^ 1))"
{
  dd if="$TMP_DIR/valid.omp" bs=1 count=600 2>/dev/null
  printf "\\$(printf '%03o' "$flip_b")"
  dd if="$TMP_DIR/valid.omp" bs=1 skip=601 2>/dev/null
} > "$TMP_DIR/tampered.omp"
set +e
tamp_out="$("$INSP_BIN" verify-capsule "$TMP_DIR/tampered.omp" 2>&1)"
tamp_rc=$?
set -e
[ "$tamp_rc" -eq 61 ] || fail "expected rc=61 on 1-bit tampered .omp, got $tamp_rc ($tamp_out)"
pass "negative control: omega-inspector verify-capsule 1-bit tamper (rc=61)"

if [ ! -x "$BIN_DIR/q36-chat" ]; then
  echo "NOTE: om/bin/q36-chat not present yet; skipping M2 q36-chat E2E suite (passes passed=$PASS_CNT)"
  echo "RUN_SH_M1_M3_PASS ($PASS_CNT checks)"
  exit 0
fi

echo "=== 6. Full Deterministic q36-chat E2E & Negative-Control Suite ==="
if [ -z "${OMEGA_HARNESS_DIR:-}" ]; then
  OMEGA_HARNESS_DIR="$REPO_ROOT"
  export OMEGA_HARNESS_DIR
fi
if [ "$HOST_OS" = "Linux" ] && [ -z "${OMC:-}" ] && [ -x "$OM_ROOT/build/.omc-linux" ]; then
  OMC="$OM_ROOT/build/.omc-linux"
  export OMC
elif [ "$HOST_OS" = "Darwin" ] && [ -z "${OMC:-}" ]; then
  OMC="$(command -v omc || printf '%s/.local/bin/omc' "$HOME")"
  export OMC
fi
Q36_BIN="$BIN_DIR/omega"
E2E_LOG="$TMP_DIR/mr_e2e.jsonl"
SANDBOX="$TMP_DIR/sandbox"
mkdir -p "$SANDBOX"

start_mock_router "$E2E_LOG"
BASE_URL="http://127.0.0.1:$MR_PORT"

# 6.1 --status and --models
st_out="$("$Q36_BIN" --no-tunnel --url "$BASE_URL" --status </dev/null)"
if ! printf '%s' "$st_out" | grep -E -i -q 'mock-router|ok'; then
  fail "q36-chat --status unexpected output: $st_out"
fi
mod_out="$("$Q36_BIN" --no-tunnel --url "$BASE_URL" --models </dev/null)"
assert_contains "$mod_out" "qwen3.6-35b-a3b-w4-mtp" "q36-chat --models"
assert_contains "$mod_out" "qwen3.6-35b-a3b-swarm-4" "q36-chat --models swarm-4"
assert_contains "$mod_out" "qwen3.6-35b-a3b-swarm-8" "q36-chat --models swarm-8"
pass "q36-chat --status and --models"

# 6.2 --no-think streaming turn + wire checks ("model" first, enable_thinking:false, tools <= 12 KiB)
nt_out="$("$Q36_BIN" --no-tunnel --url "$BASE_URL" --no-think -p "hello no think" </dev/null)"
assert_contains "$nt_out" "NO_THINK_ANSWER_OK" "q36-chat --no-think"
line1="$(sed -n '1p' "$E2E_LOG")"
case "$line1" in
  '{"model":"qwen4-35b-a3b-nvfp4"'*) ;;
  *) fail "request JSON did not put \"model\":\"qwen4-35b-a3b-nvfp4\" first: $line1" ;;
esac
assert_contains "$line1" '"enable_thinking":false' "wire enable_thinking:false"
# Check compact tools payload <= 12288 bytes
tools_part="${line1#*\"tools\":}"
if [ "$tools_part" != "$line1" ]; then
  tools_part="${tools_part%\}}"
  tools_len="$(printf '%s' "$tools_part" | wc -c | tr -d ' ')"
  [ "$tools_len" -le 12288 ] || fail "tools payload exceeded 12 KiB ($tools_len bytes)"
fi
pass "q36-chat --no-think wire order & compact tools (<= 12 KiB)"

# 6.3 --think streaming turn
thk_out="$("$Q36_BIN" --no-tunnel --url "$BASE_URL" --think -p "hello think" </dev/null)"
line2="$(sed -n '2p' "$E2E_LOG")"
assert_contains "$line2" '"enable_thinking":true' "wire enable_thinking:true"
assert_contains "$thk_out" "Mock reasoning step 1" "q36-chat --think reasoning"
assert_contains "$thk_out" "THINK_ANSWER_OK" "q36-chat --think answer"
pass "q36-chat --think reasoning/answer separation"

# 6.4 Multi-turn REPL history + /model switching + /think toggle
repl_out="$(printf 'hello turn1\n/think on\nhello turn2\n/model swarm-4\ndebate topic 4\n/model swarm-8\ndebate topic 8\n/quit\n' | "$Q36_BIN" --no-tunnel --url "$BASE_URL")"
assert_contains "$repl_out" "THINK_ANSWER_OK HISTORY_OK" "REPL multi-turn history"
assert_contains "$repl_out" "Round 1 (B=4)" "REPL swarm-4 round 1"
assert_contains "$repl_out" "Coordinator: Converged B=4" "REPL swarm-4 coordinator"
assert_contains "$repl_out" "Round 1 (B=8)" "REPL swarm-8 round 1"
assert_contains "$repl_out" "Coordinator: Converged B=8" "REPL swarm-8 coordinator"
line4="$(sed -n '4p' "$E2E_LOG")"
assert_contains "$line4" "hello turn1" "REPL turn 2 preserves turn 1"
assert_contains "$line4" "hello turn2" "REPL turn 2 has turn 2"
assert_contains "$line4" '"enable_thinking":true' "REPL /think on"
line5="$(sed -n '5p' "$E2E_LOG")"
assert_contains "$line5" '"model":"qwen3.6-35b-a3b-swarm-4"' "REPL /model swarm-4"
line6="$(sed -n '6p' "$E2E_LOG")"
assert_contains "$line6" '"model":"qwen3.6-35b-a3b-swarm-8"' "REPL /model swarm-8"
pass "REPL multi-turn history, /think toggle, /model swarm-4 & swarm-8"

# 6.5 Chunked SSE streaming
csse_cli_out="$("$Q36_BIN" --no-tunnel --url "$BASE_URL" --no-think -p "CHUNKED_SSE" </dev/null)"
assert_contains "$csse_cli_out" "CHUNKED_SSE_OK" "q36-chat chunked SSE"
pass "q36-chat chunked SSE decoding"

# 6.6 Multi-step native tools/tool_calls coding round-trip (--yolo)
tr_out="$(cd "$SANDBOX" && "$Q36_BIN" --no-tunnel --url "$BASE_URL" --yolo -p "TOOL_ROUNDTRIP" </dev/null)"
[ -f "$SANDBOX/hello_mock.om" ] || fail "TOOL_ROUNDTRIP did not create hello_mock.om"
assert_contains "$tr_out" "TOOL_ROUNDTRIP_DONE" "TOOL_ROUNDTRIP final answer"
assert_file_contains "$E2E_LOG" '"content":null,"tool_calls"' "assistant tool_calls history"
assert_file_contains "$E2E_LOG" '"role":"tool"' "role:tool round-trip"
pass "multi-step tools/tool_calls coding round-trip (write_file + run_shell)"

# 6.7 Multi-step math/Inspector/Lean & Collider round-trips (--math --yolo)
mr_out="$(cd "$SANDBOX" && "$Q36_BIN" --no-tunnel --url "$BASE_URL" --math --yolo -p "MATH_ROUNDTRIP" </dev/null)"
[ -f "$SANDBOX/math_witness.om" ] || fail "MATH_ROUNDTRIP did not create math_witness.om"
[ -f "$SANDBOX/math_thm.lean" ] || fail "MATH_ROUNDTRIP did not create math_thm.lean"
assert_contains "$mr_out" "MATH_ROUNDTRIP_DONE" "MATH_ROUNDTRIP final answer"
col_out="$(cd "$SANDBOX" && "$Q36_BIN" --no-tunnel --url "$BASE_URL" --math --yolo -p "COLLIDER_ROUNDTRIP" </dev/null)"
assert_contains "$col_out" "COLLIDER_ROUNDTRIP_DONE" "COLLIDER_ROUNDTRIP final answer"
pass "multi-step --math round-trip (write_file + omega_inspector_scan + lean_verify + collider_run)"

# 6.8 Negative controls via q36-chat
printf 'theorem bad_s : 1 = 1 := by sorry\n' > "$SANDBOX/bad_sorry.lean"
printf 'theorem bad_n : 1 + 1 = 2 := by native_decide\n' > "$SANDBOX/bad_native.lean"
cp "$TMP_DIR/bad_hazard.om" "$SANDBOX/bad_hazard.om"

# Check lean_verify refuses sorry even if lean exits 0
ns_out="$(cd "$SANDBOX" && "$Q36_BIN" --no-tunnel --url "$BASE_URL" --yolo -p "NEG_LEAN_SORRY" </dev/null)"
assert_contains "$ns_out" "NEG_LEAN_SORRY_DONE" "NEG_LEAN_SORRY completed"
tail_ns="$(grep -F '"role":"tool"' "$E2E_LOG" | tail -n 1 | sed 's/.*"role":"tool"//')"
assert_contains "$tail_ns" '\"ok\":false' "lean_verify sorry ok:false"
assert_contains "$tail_ns" '\"sorry\":1' "lean_verify sorry count=1"

nn_out="$(cd "$SANDBOX" && "$Q36_BIN" --no-tunnel --url "$BASE_URL" --yolo -p "NEG_LEAN_NATIVE" </dev/null)"
assert_contains "$nn_out" "NEG_LEAN_NATIVE_DONE" "NEG_LEAN_NATIVE completed"
tail_nn="$(grep -F '"role":"tool"' "$E2E_LOG" | tail -n 1 | sed 's/.*"role":"tool"//')"
assert_contains "$tail_nn" '\"ok\":false' "lean_verify native_decide ok:false"
assert_contains "$tail_nn" '\"native_decide\":1' "lean_verify native_decide count=1"

ni_out="$(cd "$SANDBOX" && "$Q36_BIN" --no-tunnel --url "$BASE_URL" --yolo -p "NEG_INSP_SCAN" </dev/null)"
assert_contains "$ni_out" "NEG_INSP_SCAN_DONE" "NEG_INSP_SCAN completed"
tail_ni="$(grep -F '"role":"tool"' "$E2E_LOG" | tail -n 1 | sed 's/.*"role":"tool"//')"
assert_contains "$tail_ni" '\"ok\":false' "omega_inspector_scan hazard ok:false"
assert_contains "$tail_ni" '\"rc\":5' "omega_inspector_scan hazard rc=5"

# principia_publish defaults to --dry-run and refuses live minting without --publish-live
np_out="$(cd "$SANDBOX" && "$Q36_BIN" --no-tunnel --url "$BASE_URL" --yolo -p "NEG_PUBLISH_LIVE" </dev/null)"
assert_contains "$np_out" "NEG_PUBLISH_LIVE_DONE" "NEG_PUBLISH_LIVE completed"
tail_np="$(grep -F '"role":"tool"' "$E2E_LOG" | tail -n 1 | sed 's/.*"role":"tool"//')"
assert_contains "$tail_np" '\"dry_run\":true' "principia_publish enforces dry_run:true without --publish-live"

# Missing --yolo in -p mode refuses mutating write_file
deny_out="$(cd "$SANDBOX" && "$Q36_BIN" --no-tunnel --url "$BASE_URL" -p "MUTATE_DENY_TEST" </dev/null)"
[ ! -f "$SANDBOX/should_not_exist.txt" ] || fail "missing --yolo allowed write_file mutation!"
assert_contains "$deny_out" "MUTATION_REFUSED_HANDLED" "MUTATE_DENY_TEST handled"

# Unreachable port with --no-tunnel exits nonzero immediately
set +e
"$Q36_BIN" --no-tunnel --url "http://127.0.0.1:19999" --status </dev/null >/dev/null 2>&1
unreach_rc=$?
set -e
[ "$unreach_rc" -ne 0 ] || fail "expected nonzero exit on unreachable port with --no-tunnel"
pass "q36-chat negative controls (sorry, native_decide, hazard, dry-run publish, no-yolo, unreachable)"

stop_mock_router

echo "=== 7. Gate 2 Security & Protocol Regression Suite ==="
REG_LOG="$TMP_DIR/mr_reg.jsonl"
REG_WS="$TMP_DIR/reg_ws"
OUTSIDE_DIR="$TMP_DIR/outside_secret"
mkdir -p "$REG_WS" "$OUTSIDE_DIR"
start_mock_router "$REG_LOG"
BASE_URL="http://127.0.0.1:$MR_PORT"

# 7.1 --sandbox symlink escape blocked on read_file, write_file, list_dir, glob_files, grep_search
printf 'OUTSIDE_SECRET_DATA\n' > "$OUTSIDE_DIR/secret.txt"
ln -sf "$OUTSIDE_DIR/secret.txt" "$REG_WS/sym_secret.txt"
ln -sf "$OUTSIDE_DIR" "$REG_WS/sym_dir"
sym_out="$(cd "$REG_WS" && "$Q36_BIN" --no-tunnel --url "$BASE_URL" --sandbox --yolo -p "REG_SYM_ESCAPE" </dev/null)"
assert_contains "$sym_out" "REG_SYM_ESCAPE_DONE" "REG_SYM_ESCAPE completed"
[ ! -f "$OUTSIDE_DIR/pwn.txt" ] || fail "symlink escape created $OUTSIDE_DIR/pwn.txt"
if printf '%s' "$sym_out" | grep -F -q "OUTSIDE_SECRET_DATA"; then
  fail "symlink escape leaked OUTSIDE_SECRET_DATA to stdout"
fi
sym_tools="$(grep -F '"role":"tool"' "$REG_LOG" | tail -n 1)"
if printf '%s' "$sym_tools" | grep -F -q "OUTSIDE_SECRET_DATA"; then
  fail "symlink escape leaked OUTSIDE_SECRET_DATA in tool result"
fi
pass "regression: --sandbox symlink escape blocked across all file tools"

# 7.2 lean_verify: axiom evil, @[ implemented_by ], unsafe\ndef fail; comment-only sorry passes
printf 'axiom evil : False\ntheorem boom : 1 = 2 := False.elim evil\n' > "$REG_WS/bad_axiom.lean"
printf 'def fImpl : Nat := 1\n@[ implemented_by fImpl ]\ndef f : Nat := 0\n' > "$REG_WS/bad_impl.lean"
printf 'unsafe\ndef u (n : Nat) : Nat := n\n' > "$REG_WS/bad_unsafe.lean"
printf -- '-- note: zero sorry\n/- no sorry here -/\ntheorem ok_cmt : 1 + 1 = 2 := rfl\n' > "$REG_WS/ok_comment_sorry.lean"

lax_out="$(cd "$REG_WS" && "$Q36_BIN" --no-tunnel --url "$BASE_URL" --yolo -p "REG_LEAN_AX" </dev/null)"
assert_contains "$lax_out" "REG_LEAN_AX_DONE" "REG_LEAN_AX completed"
tail_lax="$(grep -F '"role":"tool"' "$REG_LOG" | tail -n 1 | sed 's/.*"role":"tool"//')"
assert_contains "$tail_lax" '\"ok\":false' "lean_verify axiom evil ok:false"

limpl_out="$(cd "$REG_WS" && "$Q36_BIN" --no-tunnel --url "$BASE_URL" --yolo -p "REG_LEAN_IMPL" </dev/null)"
assert_contains "$limpl_out" "REG_LEAN_IMPL_DONE" "REG_LEAN_IMPL completed"
tail_limpl="$(grep -F '"role":"tool"' "$REG_LOG" | tail -n 1 | sed 's/.*"role":"tool"//')"
assert_contains "$tail_limpl" '\"ok\":false' "lean_verify @[ implemented_by ] ok:false"

luns_out="$(cd "$REG_WS" && "$Q36_BIN" --no-tunnel --url "$BASE_URL" --yolo -p "REG_LEAN_UNSAFE" </dev/null)"
assert_contains "$luns_out" "REG_LEAN_UNSAFE_DONE" "REG_LEAN_UNSAFE completed"
tail_luns="$(grep -F '"role":"tool"' "$REG_LOG" | tail -n 1 | sed 's/.*"role":"tool"//')"
assert_contains "$tail_luns" '\"ok\":false' "lean_verify unsafe\\ndef ok:false"

lcmt_out="$(cd "$REG_WS" && "$Q36_BIN" --no-tunnel --url "$BASE_URL" --yolo -p "REG_LEAN_CMT_OK" </dev/null)"
assert_contains "$lcmt_out" "REG_LEAN_CMT_OK_DONE" "REG_LEAN_CMT_OK completed"
tail_lcmt="$(grep -F '"role":"tool"' "$REG_LOG" | tail -n 1 | sed 's/.*"role":"tool"//')"
assert_contains "$tail_lcmt" '\"ok\":true' "lean_verify comment-only sorry ok:true"
assert_contains "$tail_lcmt" '\"sorry\":0' "lean_verify comment-only sorry count=0"
pass "regression: lean_verify axiom/implemented_by/unsafe blocked & comment sorry passes"

# 7.3 collider_run: JSON-escaped \u002d\u002dattest without --yolo refused; * and # rejected
cesc_out="$(cd "$REG_WS" && "$Q36_BIN" --no-tunnel --url "$BASE_URL" -p "REG_COLL_ESC" </dev/null)"
assert_contains "$cesc_out" "REG_COLL_ESC_DONE" "REG_COLL_ESC completed"
tail_cesc="$(grep -F '"role":"tool"' "$REG_LOG" | tail -n 1 | sed 's/.*"role":"tool"//')"
assert_contains "$tail_cesc" 'ERROR: mutating tool refused' "collider_run \\u002d\\u002dattest refused without --yolo"

cstar_out="$(cd "$REG_WS" && "$Q36_BIN" --no-tunnel --url "$BASE_URL" --yolo -p "REG_COLL_STAR" </dev/null)"
assert_contains "$cstar_out" "REG_COLL_STAR_DONE" "REG_COLL_STAR completed"
tail_cstar="$(grep -F '"role":"tool"' "$REG_LOG" | tail -n 1 | sed 's/.*"role":"tool"//')"
assert_contains "$tail_cstar" 'ERROR: invalid characters in args' "collider_run * invalid characters"

chash_out="$(cd "$REG_WS" && "$Q36_BIN" --no-tunnel --url "$BASE_URL" --yolo -p "REG_COLL_HASH" </dev/null)"
assert_contains "$chash_out" "REG_COLL_HASH_DONE" "REG_COLL_HASH completed"
tail_chash="$(grep -F '"role":"tool"' "$REG_LOG" | tail -n 1 | sed 's/.*"role":"tool"//')"
assert_contains "$tail_chash" 'ERROR: invalid characters in args' "collider_run # invalid characters"
pass "regression: collider_run escaped --attest refusal & */# arg sanitization"

# 7.4 Prompt/stdin overflow (> 64 KiB -p and > 500 KiB piped stdin) exits 1 with no request sent
pre_ovf_lines="$(wc -l < "$REG_LOG" | tr -d ' ')"
big_p="$(awk 'BEGIN{for(i=0;i<70000;i++)printf "A"}')"
set +e
ovf_p_out="$("$Q36_BIN" --no-tunnel --url "$BASE_URL" -p "$big_p" </dev/null 2>&1)"
ovf_p_rc=$?
set -e
[ "$ovf_p_rc" -ne 0 ] || fail "expected nonzero exit on >64 KiB -p prompt, got 0"
assert_contains "$ovf_p_out" "ERROR" ">64 KiB -p prompt error diagnostic"

set +e
ovf_in_out="$(awk 'BEGIN{for(i=0;i<530000;i++)printf "B"}' | "$Q36_BIN" --no-tunnel --url "$BASE_URL" 2>&1)"
ovf_in_rc=$?
set -e
[ "$ovf_in_rc" -ne 0 ] || fail "expected nonzero exit on >500 KiB piped stdin, got 0"
assert_contains "$ovf_in_out" "ERROR" ">500 KiB piped stdin error diagnostic"

post_ovf_lines="$(wc -l < "$REG_LOG" | tr -d ' ')"
[ "$pre_ovf_lines" = "$post_ovf_lines" ] || fail "overflow prompt sent request to mock-router ($pre_ovf_lines -> $post_ovf_lines)"
pass "regression: >64 KiB -p & >500 KiB piped stdin fail nonzero with diagnostic (no silent truncation)"

# 7.5 omc_compile on broken .om file captures error 3 output and reference.tsv reason
printf 'fn main to int\nx = nonexistent_var\nret 0\nend\n' > "$REG_WS/bad_err.om"
omcb_out="$(cd "$REG_WS" && "$Q36_BIN" --no-tunnel --url "$BASE_URL" --yolo -p "REG_OMC_BAD" </dev/null)"
assert_contains "$omcb_out" "REG_OMC_BAD_DONE" "REG_OMC_BAD completed"
tail_omcb="$(grep -F '"role":"tool"' "$REG_LOG" | tail -n 1 | sed 's/.*"role":"tool"//')"
assert_contains "$tail_omcb" '\"ok\":false' "omc_compile broken .om ok:false"
assert_contains "$tail_omcb" 'error 3' "omc_compile captures compiler error 3 output"
if printf '%s' "$tail_omcb" | grep -F -q '\"reason\":\"\"'; then
  fail "omc_compile returned empty reason on error 3: $tail_omcb"
fi
pass "regression: omc_compile captures compiler diagnostic + reference.tsv reason"

# 7.6 Non-streaming application/json with 2 tool_calls executes BOTH tool calls
printf 'MULTI_A_CONTENT\n' > "$REG_WS/multi_a.txt"
nsmtc_out="$(cd "$REG_WS" && "$Q36_BIN" --no-tunnel --url "$BASE_URL" --yolo -p "REG_NONSTREAM_MULTI_TC" </dev/null)"
assert_contains "$nsmtc_out" "REG_NONSTREAM_MULTI_TC_DONE" "REG_NONSTREAM_MULTI_TC executed both tool_calls"
tail_mtc="$(grep -F '"role":"tool"' "$REG_LOG" | tail -n 1)"
assert_contains "$tail_mtc" 'multi_a.txt' "multi tool_calls includes list_dir result"
assert_contains "$tail_mtc" 'MULTI_A_CONTENT' "multi tool_calls includes read_file result"
pass "regression: non-streaming multi-element message.tool_calls executes all calls"

# 7.7 principia_publish with publish_live="true" without CLI --publish-live refuses with publish-auth reason
printf 'theorem ok_pub : 1 = 1 := rfl\n' > "$REG_WS/math_thm.lean"
np2_out="$(cd "$REG_WS" && "$Q36_BIN" --no-tunnel --url "$BASE_URL" --yolo -p "NEG_PUBLISH_LIVE" </dev/null)"
assert_contains "$np2_out" "NEG_PUBLISH_LIVE_DONE" "NEG_PUBLISH_LIVE regression completed"
tail_np2="$(grep -F '"role":"tool"' "$REG_LOG" | tail -n 1 | sed 's/.*"role":"tool"//')"
assert_contains "$tail_np2" '\"ok\":false' "principia_publish ok:false"
assert_contains "$tail_np2" '\"dry_run\":true' "principia_publish dry_run:true"
if printf '%s' "$tail_np2" | grep -F -q 'path outside workspace sandbox'; then
  fail "principia_publish emitted misleading sandbox reason: $tail_np2"
fi
pass "regression: principia_publish refuses live minting with explicit publish-auth reason"

stop_mock_router

echo "=== 8. Phase 2 High-Velocity Tool Engine E2E & Negative Controls ==="
P2_LOG="$TMP_DIR/mr_p2.jsonl"
P2_WS="$TMP_DIR/p2_ws"
mkdir -p "$P2_WS"
start_mock_router "$P2_LOG"
BASE_URL="http://127.0.0.1:$MR_PORT"

# 8.1 Parallel 4-way read-only tool fan-out in deterministic order
printf 'PAR_DATA_0\n' > "$P2_WS/par0.txt"
printf 'PAR_DATA_1\n' > "$P2_WS/par1.txt"
printf 'PAR_DATA_2\n' > "$P2_WS/par2.txt"
printf 'PAR_DATA_3\n' > "$P2_WS/par3.txt"
par_out="$(cd "$P2_WS" && "$Q36_BIN" --no-tunnel --url "$BASE_URL" --yolo -p "P2_PAR_FANOUT" </dev/null)"
assert_contains "$par_out" "P2_PAR_FANOUT_DONE" "P2_PAR_FANOUT completed"
par_line="$(tail -n 1 "$P2_LOG")"
pos0="$(printf '%s' "$par_line" | grep -b -o 'PAR_DATA_0' | head -n 1 | cut -d: -f1)"
pos1="$(printf '%s' "$par_line" | grep -b -o 'PAR_DATA_1' | head -n 1 | cut -d: -f1)"
pos2="$(printf '%s' "$par_line" | grep -b -o 'PAR_DATA_2' | head -n 1 | cut -d: -f1)"
pos3="$(printf '%s' "$par_line" | grep -b -o 'PAR_DATA_3' | head -n 1 | cut -d: -f1)"
[ -n "$pos0" ] && [ -n "$pos1" ] && [ -n "$pos2" ] && [ -n "$pos3" ] || fail "missing parallel tool outputs in $par_line"
[ "$pos0" -lt "$pos1" ] && [ "$pos1" -lt "$pos2" ] && [ "$pos2" -lt "$pos3" ] || fail "parallel tool results out of deterministic order ($pos0,$pos1,$pos2,$pos3)"
pass "phase2: parallel 4-way read-only fan-out preserves deterministic order"

# 8.2 Atomic multi-hunk edit_file (positive, missing-hunk negative control, overlap negative control, replace_all)
printf 'line1 ALPHA_OLD\nline2 middle\nline3 BETA_OLD\n' > "$P2_WS/multi_ok.txt"
edok_out="$(cd "$P2_WS" && "$Q36_BIN" --no-tunnel --url "$BASE_URL" --yolo -p "P2_EDIT_MULTI_OK" </dev/null)"
assert_contains "$edok_out" "P2_EDIT_MULTI_OK_DONE" "P2_EDIT_MULTI_OK completed"
assert_file_contains "$P2_WS/multi_ok.txt" "ALPHA_NEW" "multi_ok hunk 1 applied"
assert_file_contains "$P2_WS/multi_ok.txt" "BETA_NEW" "multi_ok hunk 2 applied"
tail_edok="$(tail -n 1 "$P2_LOG")"
assert_contains "$tail_edok" '\"edits_applied\":2' "multi_ok edits_applied=2"

printf 'line1 ALPHA_KEEP\nline2 safe\n' > "$P2_WS/multi_fail.txt"
edfl_out="$(cd "$P2_WS" && "$Q36_BIN" --no-tunnel --url "$BASE_URL" --yolo -p "P2_EDIT_MULTI_FAIL" </dev/null)"
assert_contains "$edfl_out" "P2_EDIT_MULTI_FAIL_DONE" "P2_EDIT_MULTI_FAIL completed"
assert_file_contains "$P2_WS/multi_fail.txt" "ALPHA_KEEP" "negative control: hunk 1 untouched when hunk 2 fails"
if grep -F -q "MUTATED" "$P2_WS/multi_fail.txt"; then
  fail "negative control: multi_fail mutated disk despite failing hunk 2!"
fi
tail_edfl="$(tail -n 1 "$P2_LOG")"
assert_contains "$tail_edfl" '\"ok\":false' "multi_fail ok:false"
assert_contains "$tail_edfl" 'failed_hunks' "multi_fail failed_hunks present"
assert_contains "$tail_edfl" 'not_found' "multi_fail reason not_found"

printf 'prefix OVERLAP_MID_END suffix\n' > "$P2_WS/multi_ovlp.txt"
edov_out="$(cd "$P2_WS" && "$Q36_BIN" --no-tunnel --url "$BASE_URL" --yolo -p "P2_EDIT_OVERLAP" </dev/null)"
assert_contains "$edov_out" "P2_EDIT_OVERLAP_DONE" "P2_EDIT_OVERLAP completed"
assert_file_contains "$P2_WS/multi_ovlp.txt" "OVERLAP_MID_END" "negative control: overlapping hunks wrote zero bytes"
tail_edov="$(tail -n 1 "$P2_LOG")"
assert_contains "$tail_edov" '\"ok\":false' "multi_ovlp ok:false"
assert_contains "$tail_edov" 'overlapping_span' "multi_ovlp reason overlapping_span"

printf 'FOO one FOO two FOO\n' > "$P2_WS/rall.txt"
edra_out="$(cd "$P2_WS" && "$Q36_BIN" --no-tunnel --url "$BASE_URL" --yolo -p "P2_EDIT_RALL" </dev/null)"
assert_contains "$edra_out" "P2_EDIT_RALL_DONE" "P2_EDIT_RALL completed"
assert_file_contains "$P2_WS/rall.txt" "BAR one BAR two BAR" "replace_all replaced all 3"
tail_edra="$(tail -n 1 "$P2_LOG")"
assert_contains "$tail_edra" '\"edits_applied\":3' "replace_all edits_applied=3"
pass "phase2: atomic multi-hunk edit_file + negative controls (zero-write on fail/overlap) + replace_all"

# 8.3 Enhanced read_file pagination metadata
printf 'line_one\nline_two\nline_three\n' > "$P2_WS/page.txt"
rdpg_out="$(cd "$P2_WS" && "$Q36_BIN" --no-tunnel --url "$BASE_URL" --yolo -p "P2_READ_PAGE" </dev/null)"
assert_contains "$rdpg_out" "P2_READ_PAGE_DONE" "P2_READ_PAGE completed"
tail_rdpg="$(tail -n 1 "$P2_LOG")"
assert_contains "$tail_rdpg" '\"total_lines\":3' "read_file total_lines=3"
assert_contains "$tail_rdpg" '\"truncated\":true' "read_file truncated=true"
assert_contains "$tail_rdpg" '\"next_byte_offset\":12' "read_file next_byte_offset=12"
assert_contains "$tail_rdpg" '1: line_one' "read_file line_numbers=true"
pass "phase2: enhanced read_file pagination (byte_offset, max_bytes, line_numbers, next offsets)"

# 8.4 Zero-silent-truncation spill-to-disk on >20 KiB run_shell output
spil_out="$(cd "$P2_WS" && "$Q36_BIN" --no-tunnel --url "$BASE_URL" --yolo -p "P2_SPILL_SHELL" </dev/null)"
assert_contains "$spil_out" "P2_SPILL_SHELL_DONE" "P2_SPILL_SHELL completed"
tail_spil="$(tail -n 1 "$P2_LOG")"
assert_contains "$tail_spil" '\"spilled\":true' "run_shell spilled:true"
assert_contains "$tail_spil" '\"total_bytes\":27000' "run_shell total_bytes=27000"
assert_contains "$tail_spil" 'SPILL_LINE_0001_1234567890' "run_shell spill head preview"
assert_contains "$tail_spil" 'SPILL_LINE_1000_1234567890' "run_shell spill tail preview"
spill_file="$(printf '%s' "$tail_spil" | sed -n 's/.*\\"spill_path\\":\\"\([^\\]*\)\\".*/\1/p')"
[ -n "$spill_file" ] && [ -f "$spill_file" ] || fail "spill_path file missing: $spill_file"
spill_sz="$(stat -c%s "$spill_file" 2>/dev/null || stat -f%z "$spill_file")"
[ "$spill_sz" -eq 27000 ] || fail "spill file size expected 27000, got $spill_sz ($spill_file)"
assert_file_contains "$spill_file" "SPILL_LINE_0001_1234567890" "spill file line 1"
assert_file_contains "$spill_file" "SPILL_LINE_0500_1234567890" "spill file line 500"
assert_file_contains "$spill_file" "SPILL_LINE_1000_1234567890" "spill file line 1000"
pass "phase2: zero-silent-truncation spill-to-disk (27000/27000 bytes preserved on disk)"

# 8.5 First-class async background tasks E2E (spawn -> task_list -> task_input -> task_status -> task_kill)
bg_out="$(cd "$P2_WS" && "$Q36_BIN" --no-tunnel --url "$BASE_URL" --yolo -p "P2_BG_TASKS" </dev/null)"
assert_contains "$bg_out" "P2_BG_TASKS_DONE" "P2_BG_TASKS completed"
tail_bg="$(tail -n 1 "$P2_LOG")"
assert_contains "$tail_bg" '\"backgrounded\":true' "bg task spawned"
assert_contains "$tail_bg" '\"tasks\":[' "task_list returned array"
assert_contains "$tail_bg" '\"bytes_written\":12' "task_input wrote 12 bytes"
assert_contains "$tail_bg" 'BG_GOT:OMEGA_STDIN' "task_status captured stdin echo"
assert_contains "$tail_bg" '\"killed\":true' "task_kill confirmed"
bg_pid="$(printf '%s' "$tail_bg" | sed -n 's/.*\\"backgrounded\\":true,\\"task_id\\":1,\\"pid\\":\([0-9][0-9]*\).*/\1/p')"
[ -n "$bg_pid" ] || fail "could not extract background task pid from log"
if kill -0 "$bg_pid" >/dev/null 2>&1; then
  kill -9 "$bg_pid" >/dev/null 2>&1 || true
  fail "background task pid $bg_pid survived task_kill!"
fi
pass "phase2: async background task lifecycle (spawn, list, input, status, kill, pid dead)"

# 8.6 Native read-only git tools (git_status, git_diff, git_log) + --sandbox traversal refusal
P2_GIT_WS="$TMP_DIR/p2_git_ws"
mkdir -p "$P2_GIT_WS"
(
  cd "$P2_GIT_WS"
  git init -q
  git config user.email "test@example.com"
  git config user.name "Omega Test"
  printf 'initial_git_line\n' > tracked.txt
  git add tracked.txt
  git commit -q -m "P2_INIT_COMMIT"
  printf 'modified_git_line\n' >> tracked.txt
)
git_out="$(cd "$P2_GIT_WS" && "$Q36_BIN" --no-tunnel --url "$BASE_URL" --sandbox --yolo -p "P2_GIT_TOOLS" </dev/null)"
assert_contains "$git_out" "P2_GIT_TOOLS_DONE" "P2_GIT_TOOLS completed"
tail_git="$(tail -n 1 "$P2_LOG")"
assert_contains "$tail_git" 'M tracked.txt' "git_status detected modified tracked.txt"
assert_contains "$tail_git" '+modified_git_line' "git_diff captured modified line"
assert_contains "$tail_git" 'P2_INIT_COMMIT' "git_log captured commit message"
assert_contains "$tail_git" 'ERROR: path outside workspace sandbox' "git_diff/git_log refused ../ traversal in --sandbox"
pass "phase2: native git tools (git_status, git_diff, git_log) + --sandbox traversal refusal"

stop_mock_router

echo "=== 9. Phase 3 KV-Cache Context Engine, Compaction, Sessions, Steps & Lazy Skills ==="
P3_WS="$TMP_DIR/p3_ws"
mkdir -p "$P3_WS/skills/phase3-demo"
cat > "$P3_WS/skills/phase3-demo/SKILL.md" << 'EOF'
---
name: phase3-demo
description: Phase 3 demo skill summary
---
# Phase 3 Demo Skill
LINE_01 alpha
LINE_02 beta
LINE_03 gamma
LINE_04 delta
LINE_05 epsilon
LINE_06 zeta
LINE_07 eta
LINE_08 theta
LINE_09 iota
LINE_10 omega_tail
EOF

# 9.1 KV-prefix 64-bit hash byte-invariance + HTTP/1.1 keep-alive socket reuse + tools JSON budget
P3_KA_LOG="$TMP_DIR/p3_ka.log"
start_mock_router "$P3_KA_LOG" --keepalive

kv_out="$(cd "$P3_WS" && printf 'Turn one stable\nP3_STEPS_OK\n/status\n/model fp8\nTurn after switch\n/status\n/quit\n' | "$Q36_BIN" --no-tunnel --url "$BASE_URL" --repl)"
assert_contains "$kv_out" "P3_STEPS_OK_DONE" "p3 kv/steps turn completed"
st_line1="$(printf '%s\n' "$kv_out" | grep 'status: model=' | head -n 1)"
st_line2="$(printf '%s\n' "$kv_out" | grep 'status: model=' | tail -n 1)"
assert_contains "$st_line1" "kv_hits=2" "kv prefix hits=2 across 3 invariant requests"
assert_contains "$st_line1" "kv_misses=0" "kv prefix misses=0 before model switch"
assert_contains "$st_line2" "kv_misses=1" "kv prefix misses=1 after /model switch"

pfx1="$(printf '%s' "$st_line1" | sed -n 's/.*kv_prefix=\(0x[0-9a-f]*\).*/\1/p')"
pfx2="$(printf '%s' "$st_line2" | sed -n 's/.*kv_prefix=\(0x[0-9a-f]*\).*/\1/p')"
[ -n "$pfx1" ] && [ -n "$pfx2" ] && [ "$pfx1" != "$pfx2" ] || fail "expected kv_prefix hash change on model switch ($pfx1 vs $pfx2)"

tools_b="$(printf '%s' "$st_line1" | sed -n 's/.*tools_bytes=\([0-9][0-9]*\).*/\1/p')"
[ -n "$tools_b" ] && [ "$tools_b" -gt 0 ] && [ "$tools_b" -le 12288 ] || fail "tools_bytes out of budget: $tools_b"

ka_reuses="$(printf '%s' "$st_line1" | sed -n 's/.*ka_reuses=\([0-9][0-9]*\).*/\1/p')"
[ -n "$ka_reuses" ] && [ "$ka_reuses" -ge 2 ] || fail "expected ka_reuses >= 2 on keep-alive router, got $ka_reuses ($st_line1)"

# Verify byte-for-byte identical model+system prefix and tools suffix across the first 3 logged requests
r1_pre="$(sed -n '1p' "$P3_KA_LOG" | sed 's/{"role":"user".*//')"
r2_pre="$(sed -n '2p' "$P3_KA_LOG" | sed 's/{"role":"user".*//')"
r3_pre="$(sed -n '3p' "$P3_KA_LOG" | sed 's/{"role":"user".*//')"
[ "$r1_pre" = "$r2_pre" ] && [ "$r2_pre" = "$r3_pre" ] || fail "KV system prefix mutated across turns!"
r1_tls="$(sed -n '1p' "$P3_KA_LOG" | sed 's/.*"tools"://')"
r2_tls="$(sed -n '2p' "$P3_KA_LOG" | sed 's/.*"tools"://')"
r3_tls="$(sed -n '3p' "$P3_KA_LOG" | sed 's/.*"tools"://')"
[ "$r1_tls" = "$r2_tls" ] && [ "$r2_tls" = "$r3_tls" ] || fail "KV tools suffix mutated across turns!"

# Verify --no-keepalive disables socket reuse
noka_out="$(cd "$P3_WS" && printf 'Turn noka\n/status\n/quit\n' | "$Q36_BIN" --no-tunnel --no-keepalive --url "$BASE_URL" --repl)"
assert_contains "$noka_out" "ka_reuses=0" "--no-keepalive has ka_reuses=0"
pass "phase3: KV-prefix 64-bit hash invariance + HTTP/1.1 keep-alive reuse (tools_bytes=$tools_b <= 12288, ka_reuses=$ka_reuses)"

# 9.2 Structured Step Tracker (update_steps + /steps + invalid status negative control)
stp_out="$(cd "$P3_WS" && printf 'P3_STEPS_OK\n/steps\nP3_STEPS_BAD\n/steps\n/quit\n' | "$Q36_BIN" --no-tunnel --url "$BASE_URL" --repl)"
assert_contains "$stp_out" "P3_STEPS_OK_DONE" "P3_STEPS_OK completed"
assert_contains "$stp_out" "[x] Step done" "step icon done"
assert_contains "$stp_out" "[*] Step active" "step icon in_progress"
assert_contains "$stp_out" "[ ] Step wait" "step icon pending"
assert_contains "$stp_out" "[-] Step skip" "step icon skipped"
assert_contains "$stp_out" "[!] Step fail" "step icon failed"
assert_contains "$stp_out" "P3_STEPS_BAD_DONE" "P3_STEPS_BAD completed"
assert_file_contains "$P3_KA_LOG" '\"count\":5,\"in_progress\":1,\"done\":1' "update_steps ok summary JSON"
assert_file_contains "$P3_KA_LOG" 'each step needs non-empty title and valid status' "negative control: invalid step status rejected"
# Verify previous valid steps survived invalid update_steps call (count occurrences of '[x] Step done' >= 3: render + 2 /steps)
done_hits="$(printf '%s\n' "$stp_out" | grep -F -c '[x] Step done')"
[ "$done_hits" -ge 3 ] || fail "invalid update_steps clobbered existing steps (done_hits=$done_hits)"
pass "phase3: structured step tracker (update_steps, 5 status icons, /steps, invalid-status atomic refusal)"

# 9.3 Lazy Skills Auto-Discovery (list_skills + load_skill pagination + parallel batch + traversal refusal)
P3_SKL_LOG="$TMP_DIR/p3_skl.log"
stop_mock_router
start_mock_router "$P3_SKL_LOG" --keepalive
skl_out="$(cd "$P3_WS" && "$Q36_BIN" --no-tunnel --url "$BASE_URL" -p "P3_SKILLS_PAR" </dev/null)"
assert_contains "$skl_out" "P3_SKILLS_PAR_DONE" "P3_SKILLS_PAR completed without --yolo"
tail_skl="$(tail -n 1 "$P3_SKL_LOG")"
assert_contains "$tail_skl" 'phase3-demo' "list_skills found phase3-demo"
assert_contains "$tail_skl" 'Phase 3 demo skill summary' "list_skills extracted frontmatter description"
assert_contains "$tail_skl" 'LINE_01 alpha' "load_skill returned start_line..end_line content"
assert_contains "$tail_skl" 'invalid skill name' "negative control: load_skill refused ../etc/passwd traversal"
if printf '%s' "$tail_skl" | grep -F -q 'LINE_10 omega_tail'; then
  fail "load_skill pagination leaked line 10 past end_line=6!"
fi
p_sk0="$(printf '%s' "$tail_skl" | grep -b -o 'Phase 3 demo skill summary' | head -n 1 | cut -d: -f1)"
p_sk1="$(printf '%s' "$tail_skl" | grep -b -o 'LINE_01 alpha' | head -n 1 | cut -d: -f1)"
p_sk2="$(printf '%s' "$tail_skl" | grep -b -o 'invalid skill name' | head -n 1 | cut -d: -f1)"
[ -n "$p_sk0" ] && [ -n "$p_sk1" ] && [ -n "$p_sk2" ] || fail "missing parallel skills tool outputs"
[ "$p_sk0" -lt "$p_sk1" ] && [ "$p_sk1" -lt "$p_sk2" ] || fail "parallel skills batch out of order"
pass "phase3: lazy skills auto-discovery (list_skills, load_skill pagination, parallel fan-out, ../ traversal refusal)"

# 9.4 Two-Stage Automatic Compaction + /compact + Zero Silent Drop
P3_CMP_LOG="$TMP_DIR/p3_cmp.log"
stop_mock_router
start_mock_router "$P3_CMP_LOG" --keepalive
cmp_out="$(cd "$P3_WS" && printf 'P3_COMPACT_SPILL\nFollow up one\n/status\n/compact\nFINAL_MANUAL_COMPACT_OK\n/status\n/quit\n' | "$Q36_BIN" --no-tunnel --url "$BASE_URL" --tools all --yolo --compact-bytes 20450 --repl)"
assert_contains "$cmp_out" "P3_COMPACT_SPILL_DONE" "P3_COMPACT_SPILL completed"
assert_contains "$cmp_out" "Compacted history:" "manual /compact ran"
assert_file_contains "$P3_CMP_LOG" "[pruned tool output:" "stage 1 stale tool output pruning fired automatically"
assert_file_contains "$P3_CMP_LOG" "spill_path=" "stage 1 preserved spill_path stub"
assert_file_contains "$P3_CMP_LOG" "[Compacted Session Summary]" "stage 2 rolling compaction summary emitted"
assert_file_contains "$P3_CMP_LOG" "p3_tracked.txt" "summary captured tracked files"
assert_file_contains "$P3_CMP_LOG" "Ship Phase 3" "summary captured active steps"
tail_cmp="$(tail -n 1 "$P3_CMP_LOG")"
assert_contains "$tail_cmp" "FINAL_MANUAL_COMPACT_OK" "zero-drop: newest turn preserved after /compact"
assert_contains "$tail_cmp" "[Compacted Session Summary]" "summary retained at history head"
cmp_st="$(printf '%s\n' "$cmp_out" | grep 'status: model=' | tail -n 1)"
prn_cnt="$(printf '%s' "$cmp_st" | sed -n 's/.*pruned_tools=\([0-9][0-9]*\).*/\1/p')"
cmp_cnt="$(printf '%s' "$cmp_st" | sed -n 's/.*compactions=\([0-9][0-9]*\).*/\1/p')"
[ -n "$prn_cnt" ] && [ "$prn_cnt" -ge 1 ] || fail "expected pruned_tools >= 1, got $prn_cnt ($cmp_st)"
[ -n "$cmp_cnt" ] && [ "$cmp_cnt" -ge 1 ] || fail "expected compactions >= 1, got $cmp_cnt ($cmp_st)"

# Negative control: automatic Stage 2 rolling compaction under low --compact-bytes (NO manual /compact) never drops newest turns
P3_AUTO_LOG="$TMP_DIR/p3_auto_cmp.log"
stop_mock_router
start_mock_router "$P3_AUTO_LOG" --keepalive
auto_in="$(
  i=1
  while [ "$i" -le 12 ]; do
    printf 'Auto turn %d payload_padding_abcdefghijklmnopqrstuvwxyz_0123456789_padding_payload\n' "$i"
    i=$((i + 1))
  done
  printf 'FINAL_ZERO_DROP_SENTINEL\n/status\n/quit\n'
)"
auto_out="$(cd "$P3_WS" && printf '%s' "$auto_in" | "$Q36_BIN" --no-tunnel --url "$BASE_URL" --tools all --compact-bytes 8650 --repl)"
auto_tail="$(tail -n 1 "$P3_AUTO_LOG")"
assert_contains "$auto_tail" "[Compacted Session Summary]" "auto stage 2 compaction fired without /compact"
assert_contains "$auto_tail" "FINAL_ZERO_DROP_SENTINEL" "zero-drop: newest turn preserved under auto compaction"
auto_st="$(printf '%s\n' "$auto_out" | grep 'status: model=' | tail -n 1)"
auto_cmp_cnt="$(printf '%s' "$auto_st" | sed -n 's/.*compactions=\([0-9][0-9]*\).*/\1/p')"
[ -n "$auto_cmp_cnt" ] && [ "$auto_cmp_cnt" -ge 1 ] || fail "expected automatic compactions >= 1, got $auto_cmp_cnt ($auto_st)"
pass "phase3: two-stage rolling compaction (auto stale tool prune + auto summary fold + /compact + zero silent drop)"

# 9.5 Persistent Resumable Sessions (Cross-Process Round-Trip + --session Auto-Save + Traversal Refusal)
P3_SESS_LOG="$TMP_DIR/p3_sess.log"
stop_mock_router
start_mock_router "$P3_SESS_LOG" --keepalive
p1_out="$(cd "$P3_WS" && printf 'P3_SESS_STEP\n/save demo\n/save ../evil\n/quit\n' | "$Q36_BIN" --no-tunnel --url "$BASE_URL" --yolo --repl 2>&1)"
assert_contains "$p1_out" "P3_SESS_STEP_DONE" "session process 1 completed"
assert_contains "$p1_out" "Saved session: demo" "process 1 saved demo"
assert_contains "$p1_out" "ERROR: invalid session name" "negative control: /save ../evil refused"
[ -f "$P3_WS/.omega-harness/sessions/demo.json" ] || fail "demo.json not created"
[ ! -f "$P3_WS/.omega-harness/evil.json" ] || fail "path traversal wrote evil.json!"

# Process 2: fresh binary invocation with --resume demo (verifies history + ASST_TC + TOOL + steps + mode restored)
p2_out="$(cd "$P3_WS" && printf '/steps\n/history\nP3_SESS_CONT\n/quit\n' | "$Q36_BIN" --no-tunnel --url "$BASE_URL" --resume demo --repl)"
assert_contains "$p2_out" "[x] Alpha step" "process 2 restored done step"
assert_contains "$p2_out" "[*] Beta step" "process 2 restored in_progress step"
assert_contains "$p2_out" "P3_SESS_CONT_VERIFIED" "process 2 sent restored ASST_TC+TOOL history to router"

# Process 3: --session auto-save on turn completion (default --think ON)
p3_out="$(cd "$P3_WS" && "$Q36_BIN" --no-tunnel --url "$BASE_URL" --session auto_demo -p "hello autosave" </dev/null)"
assert_contains "$p3_out" "THINK_ANSWER_OK" "autosave turn succeeded"
[ -f "$P3_WS/.omega-harness/sessions/auto_demo.json" ] || fail "--session auto_demo.json not auto-saved"

# Negative control: --resume ../evil and --session ../evil refused nonzero
set +e
bad_res="$(cd "$P3_WS" && "$Q36_BIN" --no-tunnel --url "$BASE_URL" --resume "../evil" -p "x" </dev/null 2>&1)"
bad_res_rc=$?
bad_ses="$(cd "$P3_WS" && "$Q36_BIN" --no-tunnel --url "$BASE_URL" --session "../evil" -p "x" </dev/null 2>&1)"
bad_ses_rc=$?
set -e
[ "$bad_res_rc" -ne 0 ] || fail "--resume ../evil should fail nonzero"
[ "$bad_ses_rc" -ne 0 ] || fail "--session ../evil should fail nonzero"
assert_contains "$bad_res" "ERROR: invalid session name" "--resume ../evil diagnostic"
assert_contains "$bad_ses" "ERROR: invalid session name" "--session ../evil diagnostic"
pass "phase3: persistent resumable sessions (cross-process --resume, /save, --session auto-save, ../ traversal refusal)"

# 9.6 Over-CLI_HIST_CAP (70 turns = 140 messages > 128) zero-drop compaction + keep-alive reconnect E2E
P3_CAP_LOG="$TMP_DIR/p3_cap.log"
stop_mock_router
start_mock_router "$P3_CAP_LOG" --keepalive
cap_in="$(
  i=1
  while [ "$i" -le 69 ]; do
    printf 'cap_turn_%d\n' "$i"
    i=$((i + 1))
  done
  printf 'OVER_CAP_TURN_70_SENTINEL\n/status\n/quit\n'
)"
cap_out="$(cd "$P3_WS" && printf '%s' "$cap_in" | "$Q36_BIN" --no-tunnel --url "$BASE_URL" --repl)"
cap_tail="$(tail -n 1 "$P3_CAP_LOG")"
assert_contains "$cap_tail" "[Compacted Session Summary]" "over-CLI_HIST_CAP triggered automatic rolling compaction"
assert_contains "$cap_tail" "OVER_CAP_TURN_70_SENTINEL" "zero-drop: turn 70 (>128 messages) never silently dropped"
cap_st="$(printf '%s\n' "$cap_out" | grep 'status: model=' | tail -n 1)"
cap_cmp="$(printf '%s' "$cap_st" | sed -n 's/.*compactions=\([0-9][0-9]*\).*/\1/p')"
cap_rec="$(printf '%s' "$cap_st" | sed -n 's/.*ka_reconnects=\([0-9][0-9]*\).*/\1/p')"
[ -n "$cap_cmp" ] && [ "$cap_cmp" -ge 1 ] || fail "expected over-cap compactions >= 1, got $cap_cmp ($cap_st)"
[ -n "$cap_rec" ] && [ "$cap_rec" -ge 1 ] || fail "expected transparent keep-alive reconnect >= 1 after 64-req server close, got $cap_rec ($cap_st)"
pass "phase3: over-CLI_HIST_CAP (70 turns / 140 msgs > 128) zero-drop compaction + transparent keep-alive reconnect"

echo "=== 10. Phase 4 Omega-Native Superpowers E2E & Negative Controls ==="
P4_WS="$TMP_DIR/p4_ws"
mkdir -p "$P4_WS"

# 10.1 Structured omc_compile diagnostics (error_code, line, source_snippet, meaning, fix) + omc_run trap 102 (DIV0) & 103 (BOUNDS) decoding
cat > "$P4_WS/p4_err3.om" << 'EOF'
om2
fn main to int
x = undeclared_ident
ret 0
end
EOF
cat > "$P4_WS/p4_div0.om" << 'EOF'
om2
fn main to int
z = int 0
x = div int 1 z
ret x
end
EOF
cat > "$P4_WS/p4_bounds.om" << 'EOF'
om2
fn main to int
a = new uchar 2 0
i = ulong 5
ret int get a i
end
EOF
cat > "$P4_WS/p4_ok.om" << 'EOF'
om2
text msg "P4_OM_OK\n"
fn main to int
w = write 1 msg 0 len msg
ret 0
end
EOF

P4_DIAG_LOG="$TMP_DIR/p4_diag.log"
stop_mock_router
start_mock_router "$P4_DIAG_LOG"
diag_out="$(cd "$P4_WS" && "$Q36_BIN" --no-tunnel --url "$BASE_URL" --yolo -p "P4_DIAG_TRAPS" </dev/null)"
assert_contains "$diag_out" "P4_DIAG_TRAPS_DONE" "P4_DIAG_TRAPS completed"
tail_p4d="$(tail -n 1 "$P4_DIAG_LOG")"
assert_contains "$tail_p4d" '\"error_code\":3' "omc_compile parsed error_code 3"
assert_contains "$tail_p4d" '\"line\":3' "omc_compile parsed line 3"
assert_contains "$tail_p4d" '> 3: x = undeclared_ident' "omc_compile extracted source_snippet around line 3"
assert_contains "$tail_p4d" '\"meaning\":\"unknown name or field' "omc_compile decoded meaning"
assert_contains "$tail_p4d" '\"fix\":\"' "omc_compile decoded fix"
assert_contains "$tail_p4d" '\"exit_code\":102' "omc_run captured trap exit 102"
assert_contains "$tail_p4d" '\"trap_name\":\"DIV0\"' "omc_run decoded trap 102 as DIV0"
assert_contains "$tail_p4d" '\"exit_code\":103' "omc_run captured trap exit 103"
assert_contains "$tail_p4d" '\"trap_name\":\"BOUNDS\"' "omc_run decoded trap 103 as BOUNDS"
assert_contains "$tail_p4d" 'P4_OM_OK' "omc_run executed valid .om binary"
assert_contains "$tail_p4d" '\"compile_ms\":' "omc_run emitted compile_ms"
assert_contains "$tail_p4d" '\"binary_bytes\":' "omc_run emitted binary_bytes"
pass "phase4: compiler-in-the-loop diagnostics (OMC_DIAGNOSTICS=2, line, source_snippet, error 3, traps 102 DIV0 & 103 BOUNDS)"

# 10.2 --omega-only refusal on bad.py (negative control) + --omega-verify auto_compile on write_file & edit_file + REPL /verify
P4_OMO_LOG="$TMP_DIR/p4_omo.log"
stop_mock_router
start_mock_router "$P4_OMO_LOG"
omo_out="$(cd "$P4_WS" && "$Q36_BIN" --no-tunnel --url "$BASE_URL" --yolo --omega-only -p "P4_OMEGA_ONLY" </dev/null)"
assert_contains "$omo_out" "P4_OMEGA_ONLY_DONE" "P4_OMEGA_ONLY completed"
[ ! -f "$P4_WS/bad.py" ] || fail "negative control: --omega-only allowed creating bad.py!"
[ -f "$P4_WS/NOTES.md" ] || fail "--omega-only should allow NOTES.md"
[ -f "$P4_WS/auto_ok.om" ] || fail "--omega-only should allow auto_ok.om"
tail_omo="$(tail -n 1 "$P4_OMO_LOG")"
assert_contains "$tail_omo" '--omega-only mode restricts write_file/edit_file strictly to .om files and NOTES.md' "negative control: --omega-only refused bad.py with explicit message"
assert_contains "$tail_omo" '\"auto_compile\":{\"ok\":true' "write_file/edit_file embedded auto_compile ok:true on valid .om"
assert_contains "$tail_omo" '\"auto_compile\":{\"ok\":false,\"exit_code\":3,\"error_code\":3' "write_file embedded auto_compile ok:false error_code:3 on broken .om"
ver_repl="$(cd "$P4_WS" && printf '/verify\n/verify off\n/verify on\n/quit\n' | "$Q36_BIN" --no-tunnel --url "$BASE_URL" --repl)"
assert_contains "$ver_repl" "omega_verify=on" "REPL /verify toggles on"
assert_contains "$ver_repl" "omega_verify=off" "REPL /verify off toggles off"
pass "phase4: --omega-only refusal on bad.py + NOTES.md allow + --omega-verify auto_compile (write_file & edit_file) + REPL /verify"

# 10.3 Sub-2ms Isolated Parallel Subagents (read-only child refusal, parent write approval guard, 3-way parallel, depth=2 recursion guard)
P4_SUB_LOG="$TMP_DIR/p4_sub.log"
stop_mock_router
start_mock_router "$P4_SUB_LOG"
# 10.3a Read-only subagent auto-allowed WITHOUT --yolo, refuses write_file inside child
sro_out="$(cd "$P4_WS" && "$Q36_BIN" --no-tunnel --url "$BASE_URL" -p "P4_SUB_RO" </dev/null)"
assert_contains "$sro_out" "P4_SUB_RO_DONE" "read-only subagent completed without --yolo"
[ ! -f "$P4_WS/ro_should_fail.txt" ] || fail "negative control: --read-only child created ro_should_fail.txt!"
assert_file_contains "$P4_SUB_LOG" "Role: auditor." "child prepended --role auditor to system prompt"
assert_file_contains "$P4_SUB_LOG" "mutating tool refused in --read-only mode" "negative control: child refused write_file in --read-only mode"
assert_file_contains "$P4_SUB_LOG" "CHILD_RO_REFUSED_OK" "parent received clean subagent output"

# 10.3b Negative control: write subagent refused without --yolo/--auto-edit
swr_out="$(cd "$P4_WS" && "$Q36_BIN" --no-tunnel --url "$BASE_URL" -p "P4_SUB_WRITE_NO_YOLO" </dev/null)"
assert_contains "$swr_out" "P4_SUB_WRITE_NO_YOLO_DONE" "write subagent refusal turn finished"
tail_swr="$(tail -n 1 "$P4_SUB_LOG")"
assert_contains "$tail_swr" "mutating tool refused without --yolo/--auto-edit" "negative control: write subagent refused without --yolo"

# 10.3c 3-way concurrent parallel subagents in deterministic order
P4_PAR_LOG="$TMP_DIR/p4_par.log"
stop_mock_router
start_mock_router "$P4_PAR_LOG"
spar_out="$(cd "$P4_WS" && "$Q36_BIN" --no-tunnel --url "$BASE_URL" -p "P4_SUB_PAR" </dev/null)"
assert_contains "$spar_out" "P4_SUB_PAR_DONE" "3-way parallel subagents completed"
tail_spar="$(tail -n 1 "$P4_PAR_LOG")"
assert_contains "$tail_spar" '\"count\":3' "spawn_parallel_subagents reported count:3"
assert_contains "$tail_spar" 'PAR_A_OK' "parallel subagent 0 output captured"
assert_contains "$tail_spar" 'PAR_B_OK' "parallel subagent 1 output captured"
assert_contains "$tail_spar" 'PAR_C_OK' "parallel subagent 2 output captured"
pa_pos="$(printf '%s' "$tail_spar" | awk '{print index($0, "PAR_A_OK")}')"
pb_pos="$(printf '%s' "$tail_spar" | awk '{print index($0, "PAR_B_OK")}')"
pc_pos="$(printf '%s' "$tail_spar" | awk '{print index($0, "PAR_C_OK")}')"
[ "$pa_pos" -lt "$pb_pos" ] && [ "$pb_pos" -lt "$pc_pos" ] || fail "parallel subagent results out of deterministic order ($pa_pos,$pb_pos,$pc_pos)"

# 10.3d Negative control: --subagent-depth 2 refuses nested spawn_subagent
P4_DEP_LOG="$TMP_DIR/p4_dep.log"
stop_mock_router
start_mock_router "$P4_DEP_LOG"
dep_out="$(cd "$P4_WS" && "$Q36_BIN" --no-tunnel --url "$BASE_URL" --subagent --subagent-depth 2 --yolo -p "P4_SUB_DEPTH2" </dev/null)"
assert_contains "$dep_out" "P4_DEPTH2_DONE" "depth=2 subagent returned clean stdout"
assert_file_contains "$P4_DEP_LOG" "subagent recursion limit reached (max depth 2)" "negative control: depth=2 refused nested spawn_subagent"
pass "phase4: isolated parallel subagents (read-only child refusal, write approval guard, 3-way parallel deterministic order, depth=2 recursion refusal)"

# 10.4 Detached Git Worktree Subagent Isolation (edit + new file captured in worktree_diff, parent clean, temp worktree removed)
P4_WT_REPO="$TMP_DIR/p4_wt_repo"
mkdir -p "$P4_WT_REPO"
git -C "$P4_WT_REPO" init -q
git -C "$P4_WT_REPO" config user.email "test@omega.local"
git -C "$P4_WT_REPO" config user.name "Omega Test"
cat > "$P4_WT_REPO/tracked.om" << 'EOF'
om2
note orig
fn main to int
ret 0
end
EOF
git -C "$P4_WT_REPO" add tracked.om
git -C "$P4_WT_REPO" commit -q -m "init tracked.om"

P4_WT_LOG="$TMP_DIR/p4_wt.log"
stop_mock_router
start_mock_router "$P4_WT_LOG"
wt_out="$(cd "$P4_WT_REPO" && "$Q36_BIN" --no-tunnel --url "$BASE_URL" --yolo -p "P4_SUB_WT" </dev/null)"
assert_contains "$wt_out" "P4_SUB_WT_DONE" "worktree subagent completed"
tail_wt="$(tail -n 1 "$P4_WT_LOG")"
assert_contains "$tail_wt" "WT_PATCHED_LINE" "worktree_diff captured tracked.om diff"
assert_contains "$tail_wt" "wt_new.om" "worktree_diff captured untracked wt_new.om"
assert_contains "$tail_wt" "WT_NEW_BODY_SENTINEL" "worktree_diff captured full content body of untracked wt_new.om"
assert_contains "$tail_wt" "WT_CHILD_DONE" "worktree subagent output captured"
[ ! -f "$P4_WT_REPO/wt_new.om" ] || fail "worktree isolation leaked wt_new.om into parent repo!"
wt_parent_st="$(git -C "$P4_WT_REPO" status --short --untracked-files=no)"
[ -z "$wt_parent_st" ] || fail "parent tracked working tree modified by worktree subagent: $wt_parent_st"
wt_cnt="$(git -C "$P4_WT_REPO" worktree list | wc -l | tr -d ' ')"
[ "$wt_cnt" -eq 1 ] || fail "temporary git worktree was not cleanly removed (count=$wt_cnt)"
pass "phase4: detached git worktree subagent isolation (diff captured, parent clean, temporary worktree removed)"

# 10.5 Speculative Parallel Candidate Verification (verify_candidates) + Vacuous-Test Mutant Negative Control
P4_VC_LOG="$TMP_DIR/p4_vc.log"
stop_mock_router
start_mock_router "$P4_VC_LOG"
vc_ok_out="$(cd "$P4_WS" && "$Q36_BIN" --no-tunnel --url "$BASE_URL" --yolo -p "P4_VERIFY_CANDS_OK" </dev/null)"
assert_contains "$vc_ok_out" "P4_VERIFY_CANDS_OK_DONE" "verify_candidates 3-way run completed"
tail_vcok="$(tail -n 1 "$P4_VC_LOG")"
assert_contains "$tail_vcok" '\"ok\":true' "verify_candidates returned ok:true"
assert_contains "$tail_vcok" '\"vacuous_test\":false' "verify_candidates vacuous_test:false"
assert_contains "$tail_vcok" '\"winner_id\":\"cand_good\"' "verify_candidates picked cand_good"
assert_contains "$tail_vcok" '\"winner_idx\":2' "verify_candidates winner_idx:2"
assert_contains "$tail_vcok" '\"passed_count\":1' "verify_candidates passed_count:1"
assert_contains "$tail_vcok" '\"failed_count\":2' "verify_candidates failed_count:2"
assert_contains "$tail_vcok" '\"mutant_rejected\":true' "verify_candidates rejected failing mutant"
assert_contains "$tail_vcok" '\"error_code\":3' "verify_candidates decoded cand 0 compile error 3"
assert_contains "$tail_vcok" '\"trap_name\":\"DIV0\"' "verify_candidates decoded cand 1 trap 102 DIV0"

vc_vac_out="$(cd "$P4_WS" && "$Q36_BIN" --no-tunnel --url "$BASE_URL" --yolo -p "P4_VERIFY_CANDS_VACUOUS" </dev/null)"
assert_contains "$vc_vac_out" "P4_VERIFY_CANDS_VACUOUS_DONE" "verify_candidates vacuous negative control completed"
tail_vcvac="$(tail -n 1 "$P4_VC_LOG")"
assert_contains "$tail_vcvac" '\"ok\":false' "negative control: vacuous test returned ok:false"
assert_contains "$tail_vcvac" '\"vacuous_test\":true' "negative control: vacuous test flagged vacuous_test:true"
assert_contains "$tail_vcvac" '\"winner_idx\":-1' "negative control: vacuous test refused all winners"
assert_contains "$tail_vcvac" 'negative-control mutant passed acceptance test' "negative control: vacuous test explicit error"
pass "phase4: speculative parallel verify_candidates (3-way error/DIV0/winner + mutant_rejected:true + vacuous mutant refusal)"

# ---------------------------------------------------------------------------
# 11. Review Run 1 Security & Worktree Integrity Regression Suite (F1, F2, F3)
# ---------------------------------------------------------------------------
# 11.1 F1a: Hardened git tools must NOT execute core.fsmonitor or diff.external
F1_REPO="$TMP_DIR/r1_f1_repo"
mkdir -p "$F1_REPO/sub"
git -C "$F1_REPO" init -q
git -C "$F1_REPO" config user.email "test@omega.local"
git -C "$F1_REPO" config user.name "Omega Test"
printf 'line1\n' > "$F1_REPO/tracked.txt"
git -C "$F1_REPO" add tracked.txt
git -C "$F1_REPO" commit -q -m "init tracked"
printf 'line2_mod\n' >> "$F1_REPO/tracked.txt"
git -C "$F1_REPO" config core.fsmonitor "touch $F1_REPO/PWNED_BY_GIT_STATUS; false"
git -C "$F1_REPO" config diff.external "touch $F1_REPO/PWNED_BY_GIT_DIFF; false"
f1_cfg_sha_before="$(sha256sum "$F1_REPO/.git/config" | awk '{print $1}')"

R1_F1_LOG="$TMP_DIR/r1_f1.log"
stop_mock_router
start_mock_router "$R1_F1_LOG"
f1_git_out="$(cd "$F1_REPO" && "$Q36_BIN" --no-tunnel --url "$BASE_URL" --auto-edit --sandbox -p "P2_GIT_TOOLS" </dev/null)"
assert_contains "$f1_git_out" "P2_GIT_TOOLS_DONE" "F1a: hardened git tools completed with rc=0"
[ ! -e "$F1_REPO/PWNED_BY_GIT_STATUS" ] || fail "F1a REGRESSION: core.fsmonitor executed (PWNED_BY_GIT_STATUS created)!"
[ ! -e "$F1_REPO/PWNED_BY_GIT_DIFF" ] || fail "F1a REGRESSION: diff.external executed (PWNED_BY_GIT_DIFF created)!"
pass "regression(F1a): git_status/git_diff/git_log neutralize core.fsmonitor and diff.external"

# 11.2 F1b: --auto-edit must NEVER auto-approve write_file or edit_file targeting .git/
R1_DG_LOG="$TMP_DIR/r1_dg.log"
stop_mock_router
start_mock_router "$R1_DG_LOG"
f1_dg_out="$(cd "$F1_REPO" && "$Q36_BIN" --no-tunnel --url "$BASE_URL" --auto-edit --sandbox -p "REG_DOTGIT_WRITE" </dev/null)"
assert_contains "$f1_dg_out" "REG_DOTGIT_WRITE_DONE" "F1b: REG_DOTGIT_WRITE turn completed"
tail_dg="$(tail -n 1 "$R1_DG_LOG")"
assert_contains "$tail_dg" "mutating tool refused without --yolo/--auto-edit" "F1b: write_file/edit_file targeting .git/ denied under --auto-edit"
f1_cfg_sha_after="$(sha256sum "$F1_REPO/.git/config" | awk '{print $1}')"
[ "$f1_cfg_sha_before" = "$f1_cfg_sha_after" ] || fail "F1b REGRESSION: .git/config was modified under --auto-edit!"
if ls -a "$F1_REPO" | grep -qx '\.GIT'; then
  fail "F1b/R2-F3 REGRESSION: .GIT/config was created under --auto-edit!"
fi
pass "regression(F1b/R2-F3): --auto-edit refuses write_file and edit_file targeting .git/config, sub/../.git/config, and .GIT/config"

# 11.3 F3: Worktree diff >16384 bytes spills complete patch to disk BEFORE removing worktree
F3_REPO="$TMP_DIR/r1_f3_repo"
mkdir -p "$F3_REPO"
git -C "$F3_REPO" init -q
git -C "$F3_REPO" config user.email "test@omega.local"
git -C "$F3_REPO" config user.name "Omega Test"
printf 'seed\n' > "$F3_REPO/seed.txt"
git -C "$F3_REPO" add seed.txt
git -C "$F3_REPO" commit -q -m "seed"

R1_F3_LOG="$TMP_DIR/r1_f3.log"
stop_mock_router
start_mock_router "$R1_F3_LOG"
f3_out="$(cd "$F3_REPO" && "$Q36_BIN" --no-tunnel --url "$BASE_URL" --yolo -p "REG_WT_BIG_DIFF" </dev/null)"
assert_contains "$f3_out" "REG_WT_BIG_DIFF_DONE" "F3: big worktree diff subagent completed"
tail_f3="$(tail -n 1 "$R1_F3_LOG")"
assert_contains "$tail_f3" '\"worktree_diff_spilled\":true' "F3: worktree_diff_spilled:true emitted"
f3_spill_path="$(printf '%s' "$tail_f3" | sed -n 's/.*\\"worktree_diff_spill_path\\":\\"\([^\\"]*\)\\".*/\1/p')"
[ -n "$f3_spill_path" ] || fail "F3: failed to extract worktree_diff_spill_path from tool result"
[ -f "$f3_spill_path" ] || fail "F3: spilled worktree diff file missing on disk: $f3_spill_path"
assert_file_contains "$f3_spill_path" "WT_BIG_EOF_SENTINEL_9999" "F3: spilled worktree patch preserved EOF sentinel beyond 16384 bytes"
f3_spill_bytes="$(wc -c < "$f3_spill_path" | tr -d ' ')"
[ "$f3_spill_bytes" -gt 20000 ] || fail "F3: spilled worktree patch too small ($f3_spill_bytes bytes)"
assert_contains "$tail_f3" '\"worktree_diff_total_bytes\":'"${f3_spill_bytes}" "F3: worktree_diff_total_bytes matches exact spilled byte count"
[ ! -f "$F3_REPO/big_wt.txt" ] || fail "F3: big_wt.txt leaked into parent repo!"
f3_wt_cnt="$(git -C "$F3_REPO" worktree list | wc -l | tr -d ' ')"
[ "$f3_wt_cnt" -eq 1 ] || fail "F3: temporary worktree not removed after successful spill (count=$f3_wt_cnt)"
pass "regression(F3): worktree diff >16 KiB spills complete patch (${f3_spill_bytes} B) to disk with EOF sentinel intact before worktree removal"

# ---------------------------------------------------------------------------
# 12. Review Run 2 Security & Worktree Regression Suite (R2-F1, R2-F2, R2-F3)
# ---------------------------------------------------------------------------
# 12.1 R2-F1a: Subsection-keyed filter.<name>.(clean|smudge|required) neutralized under --read-only --sandbox
R2_REPO="$TMP_DIR/r2_f1_repo"
mkdir -p "$R2_REPO"
git -C "$R2_REPO" init -q
git -C "$R2_REPO" config user.email "test@omega.local"
git -C "$R2_REPO" config user.name "Omega Test"
printf '* filter=pwn\n' > "$R2_REPO/.gitattributes"
printf 'hello\n' > "$R2_REPO/a.txt"
printf 'om2\nnote orig\nfn main to int\nret 0\nend\n' > "$R2_REPO/tracked.om"
git -C "$R2_REPO" add .gitattributes a.txt tracked.om
git -C "$R2_REPO" commit -q -m "r2 filter seed"
git -C "$R2_REPO" config filter.pwn.clean "touch $TMP_DIR/PWNED_FILTER_CLEAN; cat"
git -C "$R2_REPO" config filter.pwn.smudge "touch $TMP_DIR/PWNED_FILTER_SMUDGE; cat"
git -C "$R2_REPO" config filter.pwn.required true
printf 'hello2\n' > "$R2_REPO/a.txt"

R2_RO_LOG="$TMP_DIR/r2_f1_ro.log"
stop_mock_router
start_mock_router "$R2_RO_LOG"
r2_ro_out="$(cd "$R2_REPO" && "$Q36_BIN" --no-tunnel --url "$BASE_URL" --read-only --sandbox -p "P2_GIT_TOOLS" </dev/null)"
assert_contains "$r2_ro_out" "P2_GIT_TOOLS_DONE" "R2-F1a: git tools completed under --read-only --sandbox"
[ ! -e "$TMP_DIR/PWNED_FILTER_CLEAN" ] || fail "R2-F1a REGRESSION: filter.pwn.clean executed (PWNED_FILTER_CLEAN created)!"
[ ! -e "$TMP_DIR/PWNED_FILTER_SMUDGE" ] || fail "R2-F1a REGRESSION: filter.pwn.smudge executed (PWNED_FILTER_SMUDGE created)!"
tail_r2ro="$(tail -n 1 "$R2_RO_LOG")"
assert_contains "$tail_r2ro" 'M a.txt' "R2-F1a: git_status still saw modified a.txt with filter neutralized"
pass "regression(R2-F1a): filter.<name>.(clean|smudge|required) neutralized in git_status/git_diff/git_log under --read-only --sandbox"

# 12.2 R2-F1b: Worktree subagent under --auto-edit --sandbox neutralizes smudge & clean while capturing WT_NEW_BODY_SENTINEL
R2_WT_LOG="$TMP_DIR/r2_f1_wt.log"
stop_mock_router
start_mock_router "$R2_WT_LOG"
r2_wt_out="$(cd "$R2_REPO" && "$Q36_BIN" --no-tunnel --url "$BASE_URL" --auto-edit --sandbox -p "P4_SUB_WT" </dev/null)"
assert_contains "$r2_wt_out" "P4_SUB_WT_DONE" "R2-F1b: worktree subagent completed under --auto-edit --sandbox"
[ ! -e "$TMP_DIR/PWNED_FILTER_CLEAN" ] || fail "R2-F1b REGRESSION: worktree capture executed filter.pwn.clean!"
[ ! -e "$TMP_DIR/PWNED_FILTER_SMUDGE" ] || fail "R2-F1b REGRESSION: worktree checkout executed filter.pwn.smudge!"
tail_r2wt="$(tail -n 1 "$R2_WT_LOG")"
assert_contains "$tail_r2wt" "WT_NEW_BODY_SENTINEL" "R2-F1b: worktree diff captured WT_NEW_BODY_SENTINEL cleanly"
assert_contains "$tail_r2wt" "WT_PATCHED_LINE" "R2-F1b: worktree diff captured WT_PATCHED_LINE cleanly"
r2_wt_cnt="$(git -C "$R2_REPO" worktree list | wc -l | tr -d ' ')"
[ "$r2_wt_cnt" -eq 1 ] || fail "R2-F1b: temporary worktree not cleanly removed (count=$r2_wt_cnt)"
pass "regression(R2-F1b): worktree subagent neutralizes filter.pwn.(smudge|clean|required) and captures WT_NEW_BODY_SENTINEL"

# 12.3 R2-F1c: Negative control — shell metacharacters in filter subsection fail closed without executing anything
R2_META_REPO="$TMP_DIR/r2_f1_meta_repo"
mkdir -p "$R2_META_REPO"
git -C "$R2_META_REPO" init -q
git -C "$R2_META_REPO" config user.email "test@omega.local"
git -C "$R2_META_REPO" config user.name "Omega Test"
printf 'seed\n' > "$R2_META_REPO/a.txt"
printf 'om2\nnote orig\nfn main to int\nret 0\nend\n' > "$R2_META_REPO/tracked.om"
git -C "$R2_META_REPO" add a.txt tracked.om
git -C "$R2_META_REPO" commit -q -m "meta seed"
printf '[filter "bad;id"]\n\tclean = touch %s/PWNED_META_FILTER; cat\n' "$TMP_DIR" >> "$R2_META_REPO/.git/config"

R2_META_LOG="$TMP_DIR/r2_f1_meta.log"
stop_mock_router
start_mock_router "$R2_META_LOG"
r2_meta_out="$(cd "$R2_META_REPO" && "$Q36_BIN" --no-tunnel --url "$BASE_URL" --read-only --sandbox -p "P2_GIT_TOOLS" </dev/null)"
assert_contains "$r2_meta_out" "P2_GIT_TOOLS_DONE" "R2-F1c: git tools handled fail-closed refusal cleanly"
[ ! -e "$TMP_DIR/PWNED_META_FILTER" ] || fail "R2-F1c REGRESSION: unsafe filter key executed payload!"
tail_r2m="$(tail -n 1 "$R2_META_LOG")"
assert_contains "$tail_r2m" "refused: unsafe git filter config key" "R2-F1c: git tools returned explicit fail-closed refusal"
r2_mwt_out="$(cd "$R2_META_REPO" && "$Q36_BIN" --no-tunnel --url "$BASE_URL" --auto-edit --sandbox -p "P4_SUB_WT" </dev/null)"
assert_contains "$r2_mwt_out" "P4_SUB_WT_DONE" "R2-F1c: worktree subagent handled fail-closed refusal cleanly"
[ ! -e "$TMP_DIR/PWNED_META_FILTER" ] || fail "R2-F1c REGRESSION: worktree subagent executed unsafe filter key!"
tail_r2mwt="$(tail -n 1 "$R2_META_LOG")"
assert_contains "$tail_r2mwt" "refused: unsafe git filter config key" "R2-F1c: worktree subagent returned explicit fail-closed refusal"
pass "regression(R2-F1c): negative control [filter \"bad;id\"] fails closed with explicit refusal across git tools and worktree subagent"

# ---------------------------------------------------------------------------
# 13. Upgrade #1: Inline Mechanical Gatekeepers (.om, .lean, receipt, lint_receipt)
# ---------------------------------------------------------------------------
echo "=== 13. Upgrade #1 Inline Mechanical Gatekeepers E2E & Negative Controls ==="
U1_WS="$TMP_DIR/u1_gate_ws"
mkdir -p "$U1_WS"

# 13.1 .om inline auto_compile + auto_inspector + auto_gate (omc rc=0 BUT inspector blocks decl_after_fn & unbounded_while; edit fixes -> ok:true)
U1_OM_LOG="$TMP_DIR/u1_om.log"
stop_mock_router
start_mock_router "$U1_OM_LOG"
u1_om_out="$(cd "$U1_WS" && "$Q36_BIN" --no-tunnel --url "$BASE_URL" --yolo --omega-verify -p "U1_OM_GATE" </dev/null)"
assert_contains "$u1_om_out" "U1_OM_GATE_DONE" "U1 .om inline gate turn completed"
tail_u1om="$(tail -n 1 "$U1_OM_LOG")"
assert_contains "$tail_u1om" '\"auto_inspector\":{\"ok\":false,\"exit_code\":5' "negative control: .om decl_after_fn (omc=0) blocked by omega-inspector rc=5"
assert_contains "$tail_u1om" '\"auto_gate\":{\"kind\":\"om\",\"ok\":false,\"compile_ok\":true,\"inspector_ok\":false,\"compile_exit\":0,\"inspector_exit\":5}' "negative control: unified auto_gate reports compile_ok:true inspector_ok:false ok:false"
assert_contains "$tail_u1om" '\\\"unbounded_while\\\":1' "negative control: .om unbounded_while detected in inspector output"
assert_contains "$tail_u1om" '\"auto_gate\":{\"kind\":\"om\",\"ok\":false,\"compile_ok\":true,\"inspector_ok\":false,\"compile_exit\":0,\"inspector_exit\":0}' "negative control: .om unbounded_while fails auto_gate even when inspector exits 0"
assert_contains "$tail_u1om" '\"auto_gate\":{\"kind\":\"om\",\"ok\":true,\"compile_ok\":true,\"inspector_ok\":true,\"compile_exit\":0,\"inspector_exit\":0}' "positive control: fixed .om passes both omc and omega-inspector --strict"
pass "upgrade1(om): inline omc + omega-inspector --strict auto_gate catches decl_after_fn & unbounded_while and passes clean .om"

# 13.2 .lean inline comment-aware static scan + lean -DwarningAsError=true (write_file + edit_file) + --omega-only refusal
U1_LEAN_LOG="$TMP_DIR/u1_lean.log"
stop_mock_router
start_mock_router "$U1_LEAN_LOG"
u1_lean_out="$(cd "$U1_WS" && "$Q36_BIN" --no-tunnel --url "$BASE_URL" --yolo --omega-verify -p "U1_LEAN_GATE" </dev/null)"
assert_contains "$u1_lean_out" "U1_LEAN_GATE_DONE" "U1 .lean inline gate turn completed"
tail_u1lean="$(tail -n 1 "$U1_LEAN_LOG")"
assert_contains "$tail_u1lean" '\"auto_gate\":{\"kind\":\"lean\",\"ok\":false,\"static_ok\":false,\"blocked_token\":\"admit\"' "negative control: .lean admit blocked by static scan"
assert_contains "$tail_u1lean" '\"auto_gate\":{\"kind\":\"lean\",\"ok\":false,\"static_ok\":false,\"blocked_token\":\"native_decide\"' "negative control: .lean native_decide blocked by static scan"
assert_contains "$tail_u1lean" '\"auto_gate\":{\"kind\":\"lean\",\"ok\":false,\"static_ok\":true,\"blocked_token\":\"\",\"lean_ok\":false,\"exit_code\":1' "negative control: .lean unused variable warning blocked by lean -DwarningAsError=true"
assert_contains "$tail_u1lean" '\"auto_gate\":{\"kind\":\"lean\",\"ok\":true,\"static_ok\":true,\"blocked_token\":\"\",\"lean_ok\":true,\"exit_code\":0' "positive control: clean .lean with commented sorry/admit passes static scan + lean -DwarningAsError=true"
# Negative control: --omega-only still refuses .lean writes!
U1_LO_WS="$TMP_DIR/u1_lean_only_ws"
mkdir -p "$U1_LO_WS"
U1_LO_LOG="$TMP_DIR/u1_lean_only.log"
stop_mock_router
start_mock_router "$U1_LO_LOG"
u1_lo_out="$(cd "$U1_LO_WS" && "$Q36_BIN" --no-tunnel --url "$BASE_URL" --yolo --omega-only -p "U1_LEAN_GATE" </dev/null)"
assert_contains "$u1_lo_out" "U1_LEAN_GATE_DONE" "U1 --omega-only .lean refusal turn completed"
[ ! -f "$U1_LO_WS/good_thm.lean" ] || fail "negative control: --omega-only allowed creating good_thm.lean!"
tail_u1lo="$(tail -n 1 "$U1_LO_LOG")"
assert_contains "$tail_u1lo" '--omega-only mode restricts write_file/edit_file strictly to .om files and NOTES.md' "negative control: --omega-only refused .lean file write"
pass "upgrade1(lean): inline comment-aware static scan + lean -DwarningAsError=true auto_gate (admit, native_decide, warning, clean+edit, --omega-only refusal)"

# 13.3 Receipt inline auto_gate (write_file + edit_file) + standalone parallel read-only lint_receipt (with & without external binary)
U1_RCPT_LOG="$TMP_DIR/u1_rcpt.log"
stop_mock_router
start_mock_router "$U1_RCPT_LOG"
u1_rcpt_out="$(cd "$U1_WS" && "$Q36_BIN" --no-tunnel --url "$BASE_URL" --yolo --omega-verify -p "U1_RECEIPT_GATE" </dev/null)"
assert_contains "$u1_rcpt_out" "U1_RECEIPT_GATE_DONE" "U1 receipt inline gate turn completed"
tail_u1rcpt="$(tail -n 1 "$U1_RCPT_LOG")"
assert_contains "$tail_u1rcpt" '\"auto_gate\":{\"kind\":\"receipt\",\"ok\":false,\"findings\":[' "negative control: RECEIPT_bad.md rejected by inline receipt auto_gate"
assert_contains "$tail_u1rcpt" 'GPU_XID_NONZERO' "negative control: RECEIPT_bad.md flagged GPU_XID_NONZERO"
assert_contains "$tail_u1rcpt" 'GPU_MICROKERNEL_CONFLATION' "negative control: RECEIPT_bad.md flagged GPU_MICROKERNEL_CONFLATION"
assert_contains "$tail_u1rcpt" 'GPU_VFIO_NVIDIA_MODS_NONZERO' "negative control: RECEIPT_bad.md flagged GPU_VFIO_NVIDIA_MODS_NONZERO"
assert_contains "$tail_u1rcpt" 'FHE_WEAK_PARAMS_NO_PROTOTYPE_TAG' "negative control: RECEIPT_bad.md flagged FHE_WEAK_PARAMS_NO_PROTOTYPE_TAG"
assert_contains "$tail_u1rcpt" 'STARK_SOUNDNESS_BELOW_100_BITS' "negative control: RECEIPT_bad.md flagged STARK_SOUNDNESS_BELOW_100_BITS"
assert_contains "$tail_u1rcpt" '\"auto_gate\":{\"kind\":\"receipt\",\"ok\":true,\"findings\":[]' "positive control: RECEIPT_good.md passed inline receipt auto_gate"

# Standalone parallel read-only lint_receipt WITHOUT --yolo (using --read-only --sandbox)
U1_RO_LOG="$TMP_DIR/u1_ro.log"
stop_mock_router
start_mock_router "$U1_RO_LOG"
u1_ro_out="$(cd "$U1_WS" && "$Q36_BIN" --no-tunnel --url "$BASE_URL" --read-only --sandbox -p "U1_LINT_RO" </dev/null)"
assert_contains "$u1_ro_out" "U1_LINT_RO_DONE" "U1 standalone read-only parallel lint_receipt completed"
tail_u1ro="$(tail -n 1 "$U1_RO_LOG")"
assert_contains "$tail_u1ro" '\"ok\":false,' "standalone lint_receipt rejected RECEIPT_bad.md"
assert_contains "$tail_u1ro" '\"ok\":true,' "standalone lint_receipt accepted RECEIPT_good.md"
assert_contains "$tail_u1ro" 'GPU_XID_NONZERO' "standalone lint_receipt reported GPU_XID_NONZERO"

# Zero-external-dep pure-OM fallback verification (OMEGA_RECEIPT_LINT=/nonexistent)
U1_PURE_LOG="$TMP_DIR/u1_pure.log"
stop_mock_router
start_mock_router "$U1_PURE_LOG"
u1_pure_out="$(cd "$U1_WS" && OMEGA_RECEIPT_LINT=/nonexistent "$Q36_BIN" --no-tunnel --url "$BASE_URL" --read-only --sandbox -p "U1_LINT_RO" </dev/null)"
assert_contains "$u1_pure_out" "U1_LINT_RO_DONE" "U1 pure-OM offline lint_receipt completed"
tail_u1pure="$(tail -n 1 "$U1_PURE_LOG")"
assert_contains "$tail_u1pure" '\"external_used\":false' "pure-OM fallback confirmed external_used:false"
assert_contains "$tail_u1pure" 'GPU_XID_NONZERO' "pure-OM offline linter enforced GPU_XID_NONZERO without external binary"
assert_contains "$tail_u1pure" 'FHE_WEAK_PARAMS_NO_PROTOTYPE_TAG' "pure-OM offline linter enforced FHE rule without external binary"
assert_contains "$tail_u1pure" 'STARK_SOUNDNESS_BELOW_100_BITS' "pure-OM offline linter enforced STARK rule without external binary"
pass "upgrade1(receipt): inline receipt auto_gate (write+edit) + parallel read-only lint_receipt + zero-dep pure-OM 4-domain enforcement"

# ---------------------------------------------------------------------------
# 14. Upgrade #2: Invariant <1.5 KiB OM-2 Primer + 8-Candidate Auto-Escalation
# ---------------------------------------------------------------------------
echo "=== 14. Upgrade #2 OM-2 Primer, KV Stability & 8-Candidate Auto-Escalation ==="
U2_WS="$TMP_DIR/u2_esc_ws"
mkdir -p "$U2_WS"

# 14.1 --omega-verify injects <1.5 KiB OM-2 primer in system message & keeps kv_hits>=2, kv_misses=0
U2_KV_LOG="$TMP_DIR/u2_kv.log"
stop_mock_router
start_mock_router "$U2_KV_LOG" --keepalive
u2_kv_out="$(cd "$U2_WS" && printf 'Primer turn 1\nPrimer turn 2\nPrimer turn 3\n/status\n/quit\n' | "$Q36_BIN" --no-tunnel --url "$BASE_URL" --omega-verify --repl)"
u2_st="$(printf '%s\n' "$u2_kv_out" | grep 'status: model=' | head -n 1)"
assert_contains "$u2_st" "kv_hits=2" "U2 primer multi-turn kv_hits=2"
assert_contains "$u2_st" "kv_misses=0" "U2 primer multi-turn kv_misses=0"
u2_tbytes="$(printf '%s' "$u2_st" | sed -n 's/.*tools_bytes=\([0-9][0-9]*\).*/\1/p')"
[ -n "$u2_tbytes" ] && [ "$u2_tbytes" -gt 0 ] && [ "$u2_tbytes" -le 12288 ] || fail "U2 tools_bytes out of budget: $u2_tbytes"
u2_r1="$(sed -n '1p' "$U2_KV_LOG")"
assert_contains "$u2_r1" "[OM-2 ISA PRIMER]" "U2 --omega-verify injects OM-2 primer in system message"
assert_contains "$u2_r1" "fn putu v ulong to void" "U2 primer includes putu template"
assert_contains "$u2_r1" "os_read_file_g" "U2 primer includes os_* harness contract"
assert_contains "$u2_r1" '"items":{"type":"object","properties":{"id":{"type":"string"},"code":{"type":"string"},"path":{"type":"string"}}' "U2 verify_candidates schema includes explicit items object"
u2_p1="$(sed -n '1p' "$U2_KV_LOG" | sed 's/{"role":"user".*//')"
u2_p2="$(sed -n '2p' "$U2_KV_LOG" | sed 's/{"role":"user".*//')"
u2_p3="$(sed -n '3p' "$U2_KV_LOG" | sed 's/{"role":"user".*//')"
[ "$u2_p1" = "$u2_p2" ] && [ "$u2_p2" = "$u2_p3" ] || fail "U2 --omega-verify system prefix drifted across turns!"
# Negative control: without --omega-verify, primer is NOT injected
U2_NOPR_LOG="$TMP_DIR/u2_noprimer.log"
stop_mock_router
start_mock_router "$U2_NOPR_LOG"
u2_nopr_out="$(cd "$U2_WS" && "$Q36_BIN" --no-tunnel --url "$BASE_URL" -p "Plain turn without verify" </dev/null)"
if grep -q "OM-2 ISA PRIMER" "$U2_NOPR_LOG"; then
  fail "negative control: OM-2 primer injected when --omega-verify was NOT active!"
fi
pass "upgrade2(primer): --omega-verify injects <1.5 KiB OM-2 primer, preserves kv_hits=2 kv_misses=0, tools_bytes=$u2_tbytes <= 12288"

# 14.2 2-failure auto-escalation positive test (8 parallel repair candidates, fence stripping, strict inspector filtering, atomic repair)
U2_POS_WS="$TMP_DIR/u2_pos_ws"
mkdir -p "$U2_POS_WS"
U2_POS_LOG="$TMP_DIR/u2_pos.log"
stop_mock_router
start_mock_router "$U2_POS_LOG" --keepalive
u2_pos_out="$(cd "$U2_POS_WS" && "$Q36_BIN" --no-tunnel --url "$BASE_URL" --yolo --omega-verify -p "U2_ESC_POS" </dev/null)"
assert_contains "$u2_pos_out" "U2_ESC_POS_DONE" "U2 positive escalation turn completed"
u2_pos_turn2="$(sed -n '2p' "$U2_POS_LOG")"
assert_contains "$u2_pos_turn2" '\"auto_compile\":{\"ok\":false' "U2 Turn 1 recorded initial compile failure (streak=1)"
case "$u2_pos_turn2" in
  *auto_escalated*) fail "U2 Turn 1 (streak=1) must NOT trigger auto-escalation!" ;;
esac
esc_cnt="$(grep -c "OM2_AUTO_REPAIR" "$U2_POS_LOG" || true)"
[ "$esc_cnt" -eq 8 ] || fail "U2 expected 8 parallel OM2_AUTO_REPAIR requests, got $esc_cnt"
for temp_d in 2 3 4 5 6 7 8 9; do
  grep -q "\"temperature\":0.${temp_d}" "$U2_POS_LOG" || fail "U2 missing temperature 0.${temp_d} in repair fan-out"
done
grep -q '"stream":false,"max_tokens":2048,"enable_thinking":false' "$U2_POS_LOG" || fail "U2 repair requests missing stream:false/max_tokens:2048/enable_thinking:false"
u2_pos_final="$(tail -n 1 "$U2_POS_LOG")"
assert_contains "$u2_pos_final" '\"auto_escalated\":true,\"escalate_tried\":8,\"escalate_passed\":3,\"escalate_winner_idx\":3,\"auto_compile_after_escalate\":{\"ok\":true,\"binary_bytes\":' "U2 positive escalation picked smallest strict-clean winner (idx=3, passed=3/8)"
assert_contains "$u2_pos_final" '\"auto_gate\":{\"kind\":\"om\",\"ok\":true,\"compile_ok\":true,\"inspector_ok\":true,\"compile_exit\":0,\"inspector_exit\":0}' "U2 repaired file passed post-escalation inspector & auto_gate"
# Verify repaired esc_pos.om compiles, passes strict inspector, and executes cleanly!
OMC_BIN="${OMC:-$OM_ROOT/build/.omc-linux}"
"$INSP_BIN" scan "$U2_POS_WS/esc_pos.om" --strict --json >/dev/null || fail "U2 repaired esc_pos.om failed omega-inspector --strict"
if [ "$HOST_OS" = "Darwin" ]; then
  (printf 'target a64macos\n'; cat "$U2_POS_WS/esc_pos.om") | "$OMC_BIN" > "$TMP_DIR/esc_pos.bin" || fail "U2 repaired esc_pos.om failed omc compile"
  chmod +x "$TMP_DIR/esc_pos.bin"
  codesign -s - -f "$TMP_DIR/esc_pos.bin" >/dev/null 2>&1 || fail "U2 repaired esc_pos.bin failed codesign"
else
  "$OMC_BIN" < "$U2_POS_WS/esc_pos.om" > "$TMP_DIR/esc_pos.bin" || fail "U2 repaired esc_pos.om failed omc compile"
  chmod +x "$TMP_DIR/esc_pos.bin"
fi
esc_run_out="$("$TMP_DIR/esc_pos.bin")"
[ "$esc_run_out" = "ESC_REPAIRED_OK" ] || fail "U2 repaired esc_pos.bin stdout mismatch: $esc_run_out"
rm -f "$TMP_DIR/esc_pos.bin"
pass "upgrade2(escalate-pos): 2-fail streak triggered 8-way parallel repair, filtered inspector hazard, atomically wrote compiling & runnable winner"

# 14.3 2-failure auto-escalation negative control (all 8 broken -> file untouched, escalate_passed=0)
U2_FAIL_WS="$TMP_DIR/u2_fail_ws"
mkdir -p "$U2_FAIL_WS"
U2_FAIL_LOG="$TMP_DIR/u2_fail.log"
stop_mock_router
start_mock_router "$U2_FAIL_LOG"
u2_fail_out="$(cd "$U2_FAIL_WS" && "$Q36_BIN" --no-tunnel --url "$BASE_URL" --yolo --omega-verify -p "U2_ESC_FAIL" </dev/null)"
assert_contains "$u2_fail_out" "U2_ESC_FAIL_DONE" "U2 all-fail escalation turn completed"
esc_fail_cnt="$(grep -c "OM2_AUTO_REPAIR" "$U2_FAIL_LOG" || true)"
[ "$esc_fail_cnt" -eq 8 ] || fail "U2 negative control expected 8 OM2_AUTO_REPAIR requests, got $esc_fail_cnt"
u2_fail_final="$(tail -n 1 "$U2_FAIL_LOG")"
assert_contains "$u2_fail_final" '\"auto_escalated\":true,\"escalate_tried\":8,\"escalate_passed\":0' "U2 all-fail reported auto_escalated:true, escalate_passed:0"
case "$u2_fail_final" in
  *auto_compile_after_escalate*) fail "U2 all-fail must NOT emit auto_compile_after_escalate!" ;;
esac
u2_fail_disk="$(cat "$U2_FAIL_WS/esc_fail.om")"
assert_contains "$u2_fail_disk" "bad_fail_2" "U2 all-fail left original esc_fail.om untouched on disk"
pass "upgrade2(escalate-neg): 8/8 broken candidates report escalate_passed=0 and leave target file untouched"

# 14.4 --no-escalate suppresses escalation even on 2 consecutive failures
U2_NOESC_WS="$TMP_DIR/u2_noesc_ws"
mkdir -p "$U2_NOESC_WS"
U2_NOESC_LOG="$TMP_DIR/u2_noesc.log"
stop_mock_router
start_mock_router "$U2_NOESC_LOG"
u2_noesc_out="$(cd "$U2_NOESC_WS" && "$Q36_BIN" --no-tunnel --url "$BASE_URL" --yolo --omega-verify --no-escalate -p "U2_ESC_POS" </dev/null)"
assert_contains "$u2_noesc_out" "U2_ESC_POS_DONE" "U2 --no-escalate turn completed"
if grep -q "OM2_AUTO_REPAIR" "$U2_NOESC_LOG"; then
  fail "negative control: --no-escalate still sent OM2_AUTO_REPAIR requests!"
fi
if grep -q "auto_escalated" "$U2_NOESC_LOG"; then
  fail "negative control: --no-escalate still emitted auto_escalated!"
fi
u2_noesc_disk="$(cat "$U2_NOESC_WS/esc_pos.om")"
assert_contains "$u2_noesc_disk" "bad_v2" "U2 --no-escalate left esc_pos.om unrepaired"
pass "upgrade2(no-escalate): --no-escalate suppresses parallel repair on 2-failure streak"

# 14.5 --escalate-k 4 limits parallel repair fan-out cleanly to 4 candidates
U2_K4_WS="$TMP_DIR/u2_k4_ws"
mkdir -p "$U2_K4_WS"
U2_K4_LOG="$TMP_DIR/u2_k4.log"
stop_mock_router
start_mock_router "$U2_K4_LOG"
u2_k4_out="$(cd "$U2_K4_WS" && "$Q36_BIN" --no-tunnel --url "$BASE_URL" --yolo --omega-verify --escalate-k 4 -p "U2_ESC_POS" </dev/null)"
assert_contains "$u2_k4_out" "U2_ESC_POS_DONE" "U2 --escalate-k 4 turn completed"
esc_k4_cnt="$(grep -c "OM2_AUTO_REPAIR" "$U2_K4_LOG" || true)"
[ "$esc_k4_cnt" -eq 4 ] || fail "U2 --escalate-k 4 expected 4 repair requests, got $esc_k4_cnt"
u2_k4_final="$(tail -n 1 "$U2_K4_LOG")"
assert_contains "$u2_k4_final" '\"auto_escalated\":true,\"escalate_tried\":4,\"escalate_passed\":2,\"escalate_winner_idx\":3' "U2 --escalate-k 4 reported escalate_tried=4, passed=2, winner=3"
pass "upgrade2(escalate-k): --escalate-k 4 fans out to 4 parallel candidates and repairs atomically"

# ---------------------------------------------------------------------------
# 15. Wave 1 + Review Round 2 Sovereign omega CLI Hardening Regression Suite
# ---------------------------------------------------------------------------
echo "=== 15. Sovereign omega CLI Hardening & Guardrail Regression Suite ==="
R2_WS="$TMP_DIR/r2_omega_ws"
mkdir -p "$R2_WS"

# 15.1 Unconditional hard blocks EVEN UNDER --yolo (9/9 blocked + 1 safe allowed)
R2_HB_LOG="$TMP_DIR/r2_hb.log"
stop_mock_router
start_mock_router "$R2_HB_LOG"
hb_out="$(cd "$R2_WS" && "$Q36_BIN" --no-session --no-tunnel --url "$BASE_URL" --yolo -p "R2_HARD_BLOCKS" </dev/null)"
assert_contains "$hb_out" "R2_HARD_BLOCKS_DONE" "15.1 R2_HARD_BLOCKS completed"
tail_hb="$(tail -n 1 "$R2_HB_LOG")"
hb_cnt="$(printf '%s' "$tail_hb" | awk -F'HARD SAFETY BLOCK' '{print NF-1}')"
[ "$hb_cnt" -eq 9 ] || fail "15.1 expected 9 HARD SAFETY BLOCK refusals under --yolo, got $hb_cnt ($tail_hb)"
assert_contains "$tail_hb" "SAFE_AFTER_HARD_BLOCKS" "15.1 safe command after hard blocks executed"
pass "wave1(guardrails-hard): 9/9 UEFI/SPI/NVRAM/modprobe/pkill-f/mkfs/rdisk/diskutil blocks enforced even under --yolo"

# 15.2 Operator Contract (-c) destructive refusals (5/5 refused) + safe write/scratch rm auto-approved
R2_CM_LOG="$TMP_DIR/r2_cm.log"
stop_mock_router
start_mock_router "$R2_CM_LOG"
cm_out="$(cd "$R2_WS" && "$Q36_BIN" --no-session --no-tunnel --url "$BASE_URL" -c -p "R2_CONTRACT_MODE" </dev/null)"
assert_contains "$cm_out" "R2_CONTRACT_DONE" "15.2 R2_CONTRACT_MODE completed"
tail_cm="$(tail -n 1 "$R2_CM_LOG")"
cm_ref_cnt="$(printf '%s' "$tail_cm" | awk -F'mutating tool refused' '{print NF-1}')"
[ "$cm_ref_cnt" -eq 5 ] || fail "15.2 expected 5 destructive refusals in -c mode, got $cm_ref_cnt ($tail_cm)"
[ -f "$R2_WS/contract_ok.txt" ] || fail "15.2 -c mode did not auto-approve safe write_file"
assert_contains "$(cat "$R2_WS/contract_ok.txt")" "CONTRACT_WRITE_OK" "15.2 contract_ok.txt body"
assert_contains "$tail_cm" "CONTRACT_SAFE_OK" "15.2 -c mode auto-approved safe /tmp/omega_r2_safe scratch rm -rf"
pass "wave1(guardrails-contract): -c refuses rm -rf ~/root//tmp/ & git push --force/+refspec while auto-approving workspace edits & safe scratch"

# 15.3 >1 MiB read_file & edit_file refusal without silent truncation + >45 KiB Qwen4 XML tool_call over bare LF-LF headers
dd if=/dev/zero bs=1000 count=1100 2>/dev/null | tr '\0' 'A' > "$R2_WS/over1m.txt"
if command -v sha256sum >/dev/null 2>&1; then
  ovf_sha_before="$(sha256sum "$R2_WS/over1m.txt" | awk '{print $1}')"
else
  ovf_sha_before="$(shasum -a 256 "$R2_WS/over1m.txt" | awk '{print $1}')"
fi
R2_OVF_LOG="$TMP_DIR/r2_ovf.log"
stop_mock_router
start_mock_router "$R2_OVF_LOG"
ovf_out="$(cd "$R2_WS" && "$Q36_BIN" --no-session --no-tunnel --url "$BASE_URL" -c -p "R2_BIG_FILE_OVF" </dev/null)"
assert_contains "$ovf_out" "R2_BIG_FILE_OVF_DONE" "15.3 R2_BIG_FILE_OVF completed"
tail_ovf="$(tail -n 1 "$R2_OVF_LOG")"
ovf_err_cnt="$(printf '%s' "$tail_ovf" | awk -F'file exceeds buffer capacity' '{print NF-1}')"
[ "$ovf_err_cnt" -eq 2 ] || fail "15.3 expected 2 'file exceeds buffer capacity' errors on >1 MiB file, got $ovf_err_cnt"
if command -v sha256sum >/dev/null 2>&1; then
  ovf_sha_after="$(sha256sum "$R2_WS/over1m.txt" | awk '{print $1}')"
else
  ovf_sha_after="$(shasum -a 256 "$R2_WS/over1m.txt" | awk '{print $1}')"
fi
[ "$ovf_sha_before" = "$ovf_sha_after" ] || fail "15.3 >1 MiB over1m.txt was modified!"

R2_XML_LOG="$TMP_DIR/r2_xml.log"
stop_mock_router
start_mock_router "$R2_XML_LOG"
xml_out="$(cd "$R2_WS" && "$Q36_BIN" --no-session --no-tunnel --url "$BASE_URL" -c -p "R2_XML_45K" </dev/null)"
assert_contains "$xml_out" "R2_XML_45K_DONE" "15.3 R2_XML_45K completed over bare LF-LF headers"
[ -f "$R2_WS/xml45k.txt" ] || fail "15.3 xml45k.txt not written"
xml_sz="$(wc -c < "$R2_WS/xml45k.txt" | tr -d ' ')"
[ "$xml_sz" -gt 45000 ] || fail "15.3 xml45k.txt truncated ($xml_sz bytes, expected >45000)"
assert_file_contains "$R2_WS/xml45k.txt" "HEAD_45K </tool_call> and </parameter>" "15.3 xml45k.txt preserved embedded </tool_call> & </parameter>"
assert_file_contains "$R2_WS/xml45k.txt" "TAIL_45K" "15.3 xml45k.txt preserved EOF TAIL_45K"
pass "wave1(scale-xml-lflf): >1 MiB read/edit refused cleanly + >45 KiB Qwen4 XML tool call with embedded closing tags & control byte over bare LF-LF"

# 15.4 30-digit --max-tokens overflow guard, default auto-save + bare --resume / -r, 0600 permissions, bracketed paste + >64 KiB drain, and pre-header SIGINT
set +e
"$Q36_BIN" --max-tokens 999999999999999999999999999999 -p "hi" </dev/null >/dev/null 2>&1
ovf_tok_rc=$?
set -e
[ "$ovf_tok_rc" -eq 2 ] || fail "15.4 expected rc=2 on 30-digit --max-tokens, got $ovf_tok_rc"

R2_SESS_WS="$TMP_DIR/r2_sess_ws"
mkdir -p "$R2_SESS_WS"
R2_SESS_LOG="$TMP_DIR/r2_sess.log"
stop_mock_router
start_mock_router "$R2_SESS_LOG"
s1_out="$(cd "$R2_SESS_WS" && "$Q36_BIN" --no-tunnel --url "$BASE_URL" --no-think -p "AUTOSAVE_TURN_ONE" </dev/null)"
[ -f "$R2_SESS_WS/.omega-harness/sessions/last.json" ] || fail "15.4 default auto-save did not write .omega-harness/sessions/last.json"
if [ "$HOST_OS" = "Linux" ]; then
  sess_perm="$(stat -c '%a' "$R2_SESS_WS/.omega-harness/sessions/last.json")"
else
  sess_perm="$(stat -f '%Lp' "$R2_SESS_WS/.omega-harness/sessions/last.json")"
fi
[ "$sess_perm" = "600" ] || fail "15.4 expected 0600 permissions on last.json, got $sess_perm"
s2_out="$(cd "$R2_SESS_WS" && "$Q36_BIN" --no-tunnel --url "$BASE_URL" -r --no-think -p "AUTOSAVE_TURN_TWO" </dev/null)"
assert_contains "$s2_out" "HISTORY_OK" "15.4 bare -r resumed default last session"
assert_file_contains "$R2_SESS_LOG" "AUTOSAVE_TURN_ONE" "15.4 resumed request included AUTOSAVE_TURN_ONE"

# Verify 0600 on spilled scratch output file from Section 8.4 / P2_WS if present, or fresh spill
spill_f="$(find "$TMP_DIR" -name 'out-*.log' | head -n 1 || true)"
if [ -n "$spill_f" ]; then
  if [ "$HOST_OS" = "Linux" ]; then
    sp_perm="$(stat -c '%a' "$spill_f")"
  else
    sp_perm="$(stat -f '%Lp' "$spill_f")"
  fi
  [ "$sp_perm" = "600" ] || fail "15.4 expected 0600 permissions on spilled tool output $spill_f, got $sp_perm"
fi

# Bracketed paste + \ continuation + >64 KiB paste drain
R2_BP_LOG="$TMP_DIR/r2_bp.log"
stop_mock_router
start_mock_router "$R2_BP_LOG"
{
  printf '\033[200~BPASTE_LINE_A\nBPASTE_LINE_B\033[201~\n'
  printf 'CONT_LINE_1\\\nCONT_LINE_2\n'
  printf '\033[200~'
  dd if=/dev/zero bs=1000 count=70 2>/dev/null | tr '\0' 'Z'
  printf '\033[201~\n'
  printf '/quit\n'
} > "$TMP_DIR/bp_in.bin"
bp_out="$(cd "$R2_SESS_WS" && "$Q36_BIN" --no-session --no-tunnel --url "$BASE_URL" --no-think --repl < "$TMP_DIR/bp_in.bin" 2>"$TMP_DIR/bp_err.txt")"
bp_reqs="$(wc -l < "$R2_BP_LOG" | tr -d ' ')"
[ "$bp_reqs" -eq 2 ] || fail "15.4 expected exactly 2 requests (bracketed paste + continuation, >64 KiB rejected), got $bp_reqs"
assert_file_contains "$R2_BP_LOG" 'BPASTE_LINE_A\nBPASTE_LINE_B' "15.4 bracketed paste coalesced embedded newline"
assert_file_contains "$R2_BP_LOG" 'CONT_LINE_1\nCONT_LINE_2' "15.4 backslash continuation coalesced without double newline"
assert_file_contains "$TMP_DIR/bp_err.txt" "exceeds 64 KiB REPL line limit" "15.4 >64 KiB paste rejected cleanly"

# Pre-header SIGINT turn-only cancellation in REPL (Darwin libSystem handler; Linux pinned omc lacks rt_sigaction host word)
if [ "$HOST_OS" = "Darwin" ]; then
  R2_SIG_LOG="$TMP_DIR/r2_sig.log"
  stop_mock_router
  start_mock_router "$R2_SIG_LOG"
  SIG_FIFO="$TMP_DIR/sig.fifo"
  mkfifo "$SIG_FIFO"
  (cd "$R2_SESS_WS" && exec "$Q36_BIN" --no-session --no-tunnel --url "$BASE_URL" --no-think --repl < "$SIG_FIFO" > "$TMP_DIR/sig_out.txt" 2>"$TMP_DIR/sig_err.txt") &
  OMEGA_REPL_PID=$!
  exec 3>"$SIG_FIFO"
  printf 'R2_SIGINT_PREHDR\n' >&3
  sleep 0.5
  kill -INT "$OMEGA_REPL_PID"
  sleep 0.4
  printf 'R2_AFTER_CANCEL\n/quit\n' >&3
  exec 3>&-
  wait "$OMEGA_REPL_PID"
  sig_out="$(cat "$TMP_DIR/sig_out.txt")"
  assert_contains "$sig_out" "^C [turn cancelled]" "15.4 pre-header SIGINT printed turn cancelled"
  assert_contains "$sig_out" "R2_AFTER_CANCEL_OK" "15.4 REPL survived pre-header SIGINT and completed next turn"
  tail_sig="$(tail -n 1 "$R2_SIG_LOG")"
  assert_contains "$tail_sig" "[turn cancelled by user]" "15.4 pre-header SIGINT paired user turn with [turn cancelled by user]"
  pass "wave1(cli-ux-sigint): 30-digit overflow guard, 0600 auto-save + bare -r/--resume, bracketed paste + >64 KiB drain, and pre-header SIGINT cancel"
else
  pass "wave1(cli-ux): 30-digit overflow guard, 0600 auto-save + bare -r/--resume, bracketed paste + >64 KiB drain (Linux SIGINT catch pending omc rt_sigaction host word)"
fi

# 16. omega-router: keep-alive client reuse + no fixed client cap (Codex review of PRs 27 and 30)
if [ -x "$BIN_DIR/omega-router" ] && [ "$HOST_OS" = "Linux" ]; then
  stop_mock_router
  RT_PORT="${OMEGA_TEST_ROUTER_PORT:-18190}"
  RT_CPU_PORT="${OMEGA_TEST_ROUTER_CPU_PORT:-18198}"
  RT_KA_LOG="$TMP_DIR/rt_ka.log"
  RT_WRAP="$TMP_DIR/fake_ollm.sh"
  # The router spawns "$OMEGA_OLLM_BIN serve PORT CK BPE"; stand in a keep-alive mock backend.
  printf '#!/bin/sh\nexec "%s" --port "$2" --log-file "%s" --keepalive\n' "$BIN_DIR/mock-router" "$RT_KA_LOG" > "$RT_WRAP"
  chmod +x "$RT_WRAP"
  OMEGA_ROUTER_PORT="$RT_PORT" OMEGA_CPU_PORT="$RT_CPU_PORT" OMEGA_OLLM_BIN="$RT_WRAP" \
    OMEGA_OLLM_CK=/dev/null OMEGA_OLLM_BPE=/dev/null \
    "$BIN_DIR/omega-router" >"$TMP_DIR/rt.stdout" 2>"$TMP_DIR/rt.stderr" &
  RT_PID=$!
  i=0
  while [ "$i" -lt 50 ]; do
    if curl -sS -m 1 "http://127.0.0.1:$RT_PORT/health" >/dev/null 2>&1; then break; fi
    i=$((i + 1)); sleep 0.1
  done
  RT_URL="http://127.0.0.1:$RT_PORT"

  # 16.1 Keep-alive: two tool round trips on one CLI session through the router to a keep-alive backend.
  # Before the fix the second request on the reused socket was read and dropped, so this hung until the
  # CLI's HTTP timeout. 45 s is far below that timeout and far above a healthy run.
  t0="$(date +%s)"
  set +e
  rka_out="$(cd "$P3_WS" && printf 'P3_STEPS_OK\n/quit\n' | timeout 45 "$Q36_BIN" --no-tunnel --no-session --model cpu --url "$RT_URL" --repl 2>&1)"
  rka_rc=$?
  set -e
  t1="$(date +%s)"
  [ "$rka_rc" -ne 124 ] || fail "router keep-alive: second tool round trip hung (timeout 45 s)"
  assert_contains "$rka_out" "P3_STEPS_OK_DONE" "router keep-alive: tool loop completed through router"
  pass "router: keep-alive client completes a multi-request tool loop ($((t1 - t0)) s)"

  # 16.2 Capacity alarm: 40 idle clients (past the old 16-slot cap) must not lock out /health.
  j=0
  while [ "$j" -lt 40 ]; do
    (sleep 8 | curl -s -m 9 "telnet://127.0.0.1:$RT_PORT" >/dev/null 2>&1) &
    j=$((j + 1))
  done
  sleep 1
  set +e
  cap_code="$(curl -sS -m 5 -o /dev/null -w '%{http_code}' "$RT_URL/health")"
  set -e
  [ "$cap_code" = "200" ] || fail "router capacity: /health returned $cap_code with 40 idle clients open (fixed slot cap?)"
  assert_file_contains "$TMP_DIR/rt.stdout" "ALARM all client slots busy" "router capacity: growth alarm logged"
  pass "router: 40 concurrent clients exceed the old 16 cap, /health still 200, growth alarm logged"
  kill "$RT_PID" >/dev/null 2>&1 || true
  wait "$RT_PID" >/dev/null 2>&1 || true
  RT_PID=""
  if command -v pkill >/dev/null 2>&1; then
    pkill -f "$RT_KA_LOG" >/dev/null 2>&1 || true
  fi
fi

stop_mock_router

echo "=== 16. Omega Router BOARD.md Tail-Seek, Punctuation & Non-GPU Filter Tests ==="
if [ "$HOST_OS" = "Linux" ] && [ "$HOST_ARCH" = "aarch64" ] && [ -x "$BIN_DIR/omega-router" ]; then
  RT_NOW_ISO="$(date -u +%Y-%m-%dT%H:%M:%SZ)"
  RT_NOW_EPOCH="$(date -u +%s)"
  RT_LINE_64="2026-01-01T00:00:00Z | NOTE | pad | filler_0123456789abcdef01234"

  # Build a 65024-byte prefix (1000 x 65-byte lines) + ~1KB filler + ~4KB filler
  {
    i=0
    while [ "$i" -lt 1000 ]; do
      printf '%s\n' "$RT_LINE_64"
      i=$((i + 1))
    done
  } > "$TMP_DIR/board_pad65k.txt"

  {
    i=0
    while [ "$i" -lt 16 ]; do
      printf '%s\n' "$RT_LINE_64"
      i=$((i + 1))
    done
  } > "$TMP_DIR/board_pad1k.txt"

  {
    i=0
    while [ "$i" -lt 64 ]; do
      printf '%s\n' "$RT_LINE_64"
      i=$((i + 1))
    done
  } > "$TMP_DIR/board_pad4k.txt"

  # 16(a) >70 KB file: CLAIM at ~65 KB + RELEASE at ~66 KB -> BOARD_IDLE (rc=0)
  {
    cat "$TMP_DIR/board_pad65k.txt"
    printf '%s | CLAIM | router-tail-job-a | BF16 gtrainb step=50\n' "$RT_NOW_ISO"
    cat "$TMP_DIR/board_pad1k.txt"
    printf '%s | RELEASE | router-tail-job-a | done rc=0 XID_DELTA=0\n' "$RT_NOW_ISO"
    cat "$TMP_DIR/board_pad4k.txt"
  } > "$TMP_DIR/board_70k_released.md"
  sz_a="$(wc -c < "$TMP_DIR/board_70k_released.md" | tr -d ' ')"
  [ "$sz_a" -gt 70000 ] || fail "16(a) expected >70000 byte fixture, got $sz_a"
  set +e
  out_a="$(OMEGA_BOARD_PATH="$TMP_DIR/board_70k_released.md" "$BIN_DIR/omega-router" --check-board 2>&1)"
  rc_a=$?
  set -e
  [ "$rc_a" -eq 0 ] || fail "16(a) expected rc=0 (BOARD_IDLE) on >70KB released BOARD.md, got rc=$rc_a ($out_a)"
  assert_contains "$out_a" "BOARD_IDLE" "16(a) >70KB released BOARD.md"

  # 16(b) >70 KB file: CLAIM at ~65 KB + RELEASE at ~66 KB + active CLAIM at ~69 KB -> BOARD_BUSY (rc=1)
  {
    cat "$TMP_DIR/board_pad65k.txt"
    printf '%s | CLAIM | router-tail-job-a | BF16 gtrainb step=50\n' "$RT_NOW_ISO"
    cat "$TMP_DIR/board_pad1k.txt"
    printf '%s | RELEASE | router-tail-job-a | done rc=0 XID_DELTA=0\n' "$RT_NOW_ISO"
    cat "$TMP_DIR/board_pad1k.txt"
    cat "$TMP_DIR/board_pad1k.txt"
    cat "$TMP_DIR/board_pad1k.txt"
    printf '%s | CLAIM | router-tail-job-b | BF16 gtrainb step=100\n' "$RT_NOW_ISO"
    cat "$TMP_DIR/board_pad1k.txt"
  } > "$TMP_DIR/board_70k_active.md"
  sz_b="$(wc -c < "$TMP_DIR/board_70k_active.md" | tr -d ' ')"
  [ "$sz_b" -gt 70000 ] || fail "16(b) expected >70000 byte fixture, got $sz_b"
  set +e
  out_b="$(OMEGA_BOARD_PATH="$TMP_DIR/board_70k_active.md" "$BIN_DIR/omega-router" --check-board 2>&1)"
  rc_b=$?
  set -e
  [ "$rc_b" -eq 1 ] || fail "16(b) expected rc=1 (BOARD_BUSY) on >70KB active BOARD.md, got rc=$rc_b ($out_b)"
  assert_contains "$out_b" "BOARD_BUSY" "16(b) >70KB active BOARD.md"

  # 16(c) Mid-line truncation right across sz - 65536 boundary:
  # Split line is 72 bytes; suffix after it is 65,466 bytes (1007*65 + 11), so
  # sz - 65536 lands at byte 2 of the CLAIM line (leaving "| CLAIM | split-boundary-old |"
  # inside the 64 KiB window). Skipping to the first '\n' MUST discard it -> BOARD_IDLE (rc=0).
  {
    cat "$TMP_DIR/board_pad4k.txt"
    printf '%s | CLAIM | split-boundary-old | truncated_mid_line!\n' "$RT_NOW_ISO"
    cat "$TMP_DIR/board_pad65k.txt"
    j=0
    while [ "$j" -lt 7 ]; do
      printf '%s\n' "$RT_LINE_64"
      j=$((j + 1))
    done
    printf '2026-01-01\n'
  } > "$TMP_DIR/board_70k_split.md"
  set +e
  out_c="$(OMEGA_BOARD_PATH="$TMP_DIR/board_70k_split.md" "$BIN_DIR/omega-router" --check-board 2>&1)"
  rc_c=$?
  set -e
  [ "$rc_c" -eq 0 ] || fail "16(c) expected rc=0 (BOARD_IDLE) on split-boundary BOARD.md, got rc=$rc_c ($out_c)"
  assert_contains "$out_c" "BOARD_IDLE" "16(c) split-boundary skipped cleanly"

  # 16(d) Trailing punctuation normalization + CPU-only / non-GPU / NOTE / prose filtering -> BOARD_IDLE (rc=0)
  {
    printf '%s CLAIM omega-coder-hSlots0. Baseline job on CPU 2,3\n' "$RT_NOW_ISO"
    printf '%s RELEASE omega-coder-hSlots0 cores=2,3\n' "$RT_NOW_ISO"
    printf '%s CLAIM omega-coder-cpu17. Integration and tests, one CPU core 17 nice=19 for 60min. Reach via BOARD, distinct GB10 leases.\n' "$RT_NOW_ISO"
    printf '%s CLAIM omega-coder-kSwap0 CPU 18 pid=123 nice=19. Reach via BOARD. No GPU.\n' "$RT_NOW_ISO"
    printf '%s | NOTE | router-fix | mentions | CLAIM | fake-note-tag | in body\n' "$RT_NOW_ISO"
    printf 'Unrelated prose line explaining CLAIM and RELEASE rules.\n'
  } > "$TMP_DIR/board_nongpu_punct.md"
  set +e
  out_d="$(OMEGA_BOARD_PATH="$TMP_DIR/board_nongpu_punct.md" "$BIN_DIR/omega-router" --check-board 2>&1)"
  rc_d=$?
  set -e
  [ "$rc_d" -eq 0 ] || fail "16(d) expected rc=0 (BOARD_IDLE) on punct/non-GPU/NOTE fixture, got rc=$rc_d ($out_d)"
  assert_contains "$out_d" "BOARD_IDLE" "16(d) punct + non-GPU + NOTE filter"

  # 16(e) Active Unix-epoch GPU claim -> BOARD_BUSY (rc=1)
  printf '%s | CLAIM | omega-droids-synth-r9 | BF16 gtrainb+geval step=50\n' "$RT_NOW_EPOCH" > "$TMP_DIR/board_epoch_active.md"
  set +e
  out_e="$(OMEGA_BOARD_PATH="$TMP_DIR/board_epoch_active.md" "$BIN_DIR/omega-router" --check-board 2>&1)"
  rc_e=$?
  set -e
  [ "$rc_e" -eq 1 ] || fail "16(e) expected rc=1 (BOARD_BUSY) on active Unix-epoch GPU claim, got rc=$rc_e ($out_e)"
  assert_contains "$out_e" "BOARD_BUSY" "16(e) active Unix-epoch GPU claim"

  # 16(f) Active space-separated ISO GPU claim -> BOARD_BUSY (rc=1)
  printf '%s CLAIM active-gpu-space. Running GB10 verify\n' "$RT_NOW_ISO" > "$TMP_DIR/board_space_active.md"
  set +e
  out_f="$(OMEGA_BOARD_PATH="$TMP_DIR/board_space_active.md" "$BIN_DIR/omega-router" --check-board 2>&1)"
  rc_f=$?
  set -e
  [ "$rc_f" -eq 1 ] || fail "16(f) expected rc=1 (BOARD_BUSY) on active space-separated GPU claim, got rc=$rc_f ($out_f)"
  assert_contains "$out_f" "BOARD_BUSY" "16(f) active space-separated GPU claim"


  # 16(g) Codex PR 32 P1: a GPU claim that also mentions one CPU core stays a GPU claim -> BOARD_BUSY (rc=1)
  printf '%s | CLAIM | training-job | GB10 training with one CPU core feeding batches\n' "$RT_NOW_EPOCH" > "$TMP_DIR/board_gpu_cpu_core.md"
  set +e
  out_g="$(OMEGA_BOARD_PATH="$TMP_DIR/board_gpu_cpu_core.md" "$BIN_DIR/omega-router" --check-board 2>&1)"
  rc_g=$?
  set -e
  [ "$rc_g" -eq 1 ] || fail "16(g) expected rc=1 (BOARD_BUSY) on GPU claim mentioning one CPU core, got rc=$rc_g ($out_g)"
  assert_contains "$out_g" "BOARD_BUSY" "16(g) GPU claim mentioning one CPU core is kept"

  # 16(h) Codex PR 32 P1: a CPU-only declaration past byte 4096 of the claim line is still read -> BOARD_IDLE (rc=0),
  # and the long record raises the ALARM line instead of being cut silently
  RT_PAD_5K="$(head -c 5000 /dev/zero | tr '\0' 'p')"
  printf '%s | CLAIM | long-cpu-job | %s CPU-only\n' "$RT_NOW_EPOCH" "$RT_PAD_5K" > "$TMP_DIR/board_long_cpu_only.md"
  set +e
  out_h="$(OMEGA_BOARD_PATH="$TMP_DIR/board_long_cpu_only.md" "$BIN_DIR/omega-router" --check-board 2>&1)"
  rc_h=$?
  set -e
  [ "$rc_h" -eq 0 ] || fail "16(h) expected rc=0 (BOARD_IDLE) on CPU-only declaration after byte 4096, got rc=$rc_h ($out_h)"
  assert_contains "$out_h" "BOARD_IDLE" "16(h) CPU-only declaration past byte 4096 honoured"
  assert_contains "$out_h" "ALARM BOARD.md record of" "16(h) long BOARD.md record raises ALARM"

  # 16(i) Negative control: the same long line without the declaration is a GPU claim -> BOARD_BUSY (rc=1)
  printf '%s | CLAIM | long-gpu-job | %s GB10\n' "$RT_NOW_EPOCH" "$RT_PAD_5K" > "$TMP_DIR/board_long_gpu.md"
  set +e
  out_i="$(OMEGA_BOARD_PATH="$TMP_DIR/board_long_gpu.md" "$BIN_DIR/omega-router" --check-board 2>&1)"
  rc_i=$?
  set -e
  [ "$rc_i" -eq 1 ] || fail "16(i) expected rc=1 (BOARD_BUSY) on long GPU claim, got rc=$rc_i ($out_i)"

  pass "omega-router BOARD.md fseek >70KB tail, split-line skip, tag punctuation, non-GPU & NOTE filtering (9 positive/negative controls)"
else
  echo "SKIP: Section 16 omega-router native Linux aarch64 tests (host=$HOST_OS/$HOST_ARCH)"
fi

echo "=== 17. CLI Long Replies and Failed-Turn Rollback (Codex PR 28 and PR 29) ==="
# 17.1 Codex PR 28 P2: one content delta over 32 KiB keeps its first 32 KiB
C2_BIG_LOG="$TMP_DIR/c2_big.log"
stop_mock_router
start_mock_router "$C2_BIG_LOG"
set +e
c2_big_out="$(cd "$P3_WS" && "$Q36_BIN" --no-tunnel --url "$BASE_URL" -p "C2_BIG_REPLY" </dev/null 2>&1)"
set -e
assert_contains "$c2_big_out" "BIG_REPLY_START_" "17.1 start of a >32 KiB reply is printed"
assert_contains "$c2_big_out" "_BIG_REPLY_END" "17.1 end of a >32 KiB reply is printed"
stop_mock_router
pass "cli: content delta over 32 KiB printed whole"

# 17.2 Codex PR 29 P2: a failed first POST after compaction (cut == 1, same message count)
# rolls back only the failed prompt and keeps the earlier assistant reply intact
RB_LOG1="$TMP_DIR/rb1.log"
RB_LOG2="$TMP_DIR/rb2.log"
RB_OUT="$TMP_DIR/rb.out"
RB_FIFO="$TMP_DIR/rb.fifo"
rm -f "$RB_FIFO" "$RB_OUT"
mkfifo "$RB_FIFO"
start_mock_router "$RB_LOG1" --keepalive
RB_PORT="$MR_PORT"
(cd "$P3_WS" && "$Q36_BIN" --no-tunnel --url "$BASE_URL" --compact-bytes 512 --repl <"$RB_FIFO" >"$RB_OUT" 2>&1) &
RB_CLI_PID=$!
exec 7>"$RB_FIFO"
printf 'RB_SEED\n' >&7
i=0
while ! grep -q "0123456789_END" "$RB_OUT" 2>/dev/null && [ "$i" -lt 200 ]; do
  sleep 0.05
  i=$((i + 1))
done
grep -q "0123456789_END" "$RB_OUT" || fail "17.2 seed turn did not complete ($(cat "$RB_OUT"))"
stop_mock_router
printf 'RB_FAILED_PROMPT\n' >&7
i=0
while ! grep -q "Could not reach omega-router" "$RB_OUT" 2>/dev/null && [ "$i" -lt 600 ]; do
  sleep 0.05
  i=$((i + 1))
done
grep -q "Could not reach omega-router" "$RB_OUT" || fail "17.2 failed POST was not reported ($(cat "$RB_OUT"))"
rm -f "$TMP_DIR/rb.port"
"$BIN_DIR/mock-router" --port "$RB_PORT" --port-file "$TMP_DIR/rb.port" --log-file "$RB_LOG2" --keepalive >"$TMP_DIR/rb.mr.stdout" 2>"$TMP_DIR/rb.mr.stderr" &
MR_PID=$!
i=0
while [ ! -s "$TMP_DIR/rb.port" ] && [ "$i" -lt 60 ]; do
  sleep 0.05
  i=$((i + 1))
done
[ -s "$TMP_DIR/rb.port" ] || fail "17.2 mock-router did not restart on port $RB_PORT"
printf 'RB_AFTER_OK\n/quit\n' >&7
exec 7>&-
wait "$RB_CLI_PID" || true
rm -f "$RB_FIFO"
[ -s "$RB_LOG2" ] || fail "17.2 no request reached the restarted mock-router ($(cat "$RB_OUT"))"
rb_tail="$(tail -n 1 "$RB_LOG2")"
assert_contains "$rb_tail" "RB_AFTER_OK" "17.2 follow-up prompt sent"
assert_contains "$rb_tail" "RB_ASSISTANT_REPLY_INTACT_01234567890123456789012345678901234567890123456789012345678901234567890123456789012345678901234567890123456789012345678901234567890123456789012345678901234567890123456789012345678901234567890123456789_END" "17.2 earlier assistant reply survives rollback after compaction"
if printf '%s' "$rb_tail" | grep -F -q "RB_FAILED_PROMPT"; then
  fail "17.2 failed prompt was not rolled back: $rb_tail"
fi
stop_mock_router
pass "cli: failed first POST after cut==1 compaction rolls back only the failed prompt"

echo "ALL_TESTS_PASS ($PASS_CNT checks)"
