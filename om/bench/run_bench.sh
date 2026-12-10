#!/bin/sh
# SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
# Reproducible Harness Benchmark Suite for pure seeded-Omega omega-harness/om.
# Pure POSIX sh + pure-OM binaries (q36-chat, mock-router, unit-tests). Zero Python/Node/C sources.
set -eu

SCRIPT_DIR="$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)"
OM_ROOT="$(CDPATH= cd -- "$SCRIPT_DIR/.." && pwd)"
REPO_ROOT="$(CDPATH= cd -- "$OM_ROOT/.." && pwd)"
BIN_DIR="$OM_ROOT/bin"
HOST_OS="$(uname -s)"
HOST_ARCH="$(uname -m)"

LIVE_MODE=0
LIVE_ONLY=0
ENDPOINT=""
LIVE_MODEL="qwen3.6-35b-a3b-w4-mtp"
OUT_JSON="$SCRIPT_DIR/last_run.json"
COLD_ITERS=20
BENCH_ITERS=5

usage() {
  cat << 'EOF'
Usage: sh om/bench/run_bench.sh [options]

Options:
  --live                 Enable Tier B live model agentic coding benchmark (requires --endpoint)
  --live-only            Run only Tier B (requires --live and --endpoint)
  --endpoint <url>       OpenAI-compatible endpoint URL for Tier B (e.g. http://127.0.0.1:18090)
  --model <id>           Model ID for Tier B (default: qwen3.6-35b-a3b-w4-mtp)
  --out <path>           Output JSON receipt path (default: om/bench/last_run.json)
  --cold-iters <N>       Iterations for cold startup microbenchmark (default: 20)
  --iters <N>            Iterations for Tier A microbenchmarks (default: 5)
  -h, --help             Show this help and exit
EOF
}

while [ "$#" -gt 0 ]; do
  case "$1" in
    --live)
      LIVE_MODE=1
      shift
      ;;
    --live-only)
      LIVE_ONLY=1
      shift
      ;;
    --endpoint)
      [ "$#" -ge 2 ] || { echo "ERROR: --endpoint requires an argument" >&2; exit 2; }
      ENDPOINT="$2"
      shift 2
      ;;
    --model)
      [ "$#" -ge 2 ] || { echo "ERROR: --model requires an argument" >&2; exit 2; }
      LIVE_MODEL="$2"
      shift 2
      ;;
    --out)
      [ "$#" -ge 2 ] || { echo "ERROR: --out requires an argument" >&2; exit 2; }
      OUT_JSON="$2"
      shift 2
      ;;
    --cold-iters)
      [ "$#" -ge 2 ] || { echo "ERROR: --cold-iters requires an argument" >&2; exit 2; }
      COLD_ITERS="$2"
      shift 2
      ;;
    --iters)
      [ "$#" -ge 2 ] || { echo "ERROR: --iters requires an argument" >&2; exit 2; }
      BENCH_ITERS="$2"
      shift 2
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      echo "ERROR: unknown option: $1" >&2
      usage >&2
      exit 2
      ;;
  esac
done

# Negative control: --live without --endpoint exits 3 with explicit NOT_RUN message.
if [ "$LIVE_MODE" -eq 1 ] && [ -z "$ENDPOINT" ]; then
  echo "NOT_RUN: no --endpoint given"
  exit 3
fi
if [ "$LIVE_ONLY" -eq 1 ] && [ "$LIVE_MODE" -eq 0 ]; then
  echo "NOT_RUN: --live-only requires --live and --endpoint"
  exit 3
fi

TMP_DIR="$(mktemp -d /tmp/om_bench.XXXXXX)"
MR_PID=""

cleanup() {
  if [ -n "$MR_PID" ]; then
    kill "$MR_PID" >/dev/null 2>&1 || true
    wait "$MR_PID" >/dev/null 2>&1 || true
  fi
  rm -rf "$TMP_DIR"
}
trap cleanup EXIT INT TERM

fail() {
  echo "BENCH_FAIL: $*" >&2
  exit 1
}

file_size() {
  if [ "$HOST_OS" = "Linux" ]; then
    stat -c%s "$1"
  else
    stat -f%z "$1"
  fi
}

now_ns() {
  if [ "$HOST_OS" = "Linux" ]; then
    date +%s%N
  elif command -v perl >/dev/null 2>&1; then
    perl -MTime::HiRes=time -e 'printf "%.0f\n", time()*1000000000'
  else
    printf '%s000000000\n' "$(date +%s)"
  fi
}

# Given a file of nanosecond durations (one integer per line), prints:
# count min_ms median_ms mean_ms max_ms
stats_ms() {
  sort -n "$1" | awk '
    { a[++n] = $1 / 1000000.0; sum += a[n]; }
    END {
      if (n == 0) { printf "0 0.000 0.000 0.000 0.000\n"; exit; }
      if (n % 2 == 1) med = a[(n + 1) / 2];
      else med = (a[n / 2] + a[n / 2 + 1]) / 2.0;
      printf "%d %.3f %.3f %.3f %.3f\n", n, a[1], med, sum / n, a[n];
    }'
}

div_f3() {
  awk -v a="$1" -v b="$2" 'BEGIN { if (b <= 0) printf "0.000"; else printf "%.3f", a / b; }'
}

mul_f3() {
  awk -v a="$1" -v b="$2" 'BEGIN { printf "%.3f", a * b; }'
}

json_escape() {
  printf '%s' "$1" | awk '
    BEGIN { ORS=""; }
    {
      gsub(/\\/, "\\\\");
      gsub(/"/, "\\\"");
      gsub(/\t/, "\\t");
      gsub(/\r/, "");
      if (NR > 1) printf "\\n";
      printf "%s", $0;
    }'
}

# Ensure pure-OM binaries are built
if [ ! -x "$BIN_DIR/q36-chat" ] || [ ! -x "$BIN_DIR/mock-router" ] || [ ! -x "$BIN_DIR/unit-tests" ]; then
  sh "$OM_ROOT/build.sh" all >/dev/null
fi

Q36_BIN="$BIN_DIR/q36-chat"
MR_BIN="$BIN_DIR/mock-router"
UT_BIN="$BIN_DIR/unit-tests"

if [ -z "${OMEGA_HARNESS_DIR:-}" ]; then
  OMEGA_HARNESS_DIR="$REPO_ROOT"
  export OMEGA_HARNESS_DIR
fi
if [ "$HOST_OS" = "Linux" ] && [ -z "${OMC:-}" ] && [ -x "$OM_ROOT/build/.omc-linux" ]; then
  OMC="$OM_ROOT/build/.omc-linux"
  export OMC
fi
if [ -z "${OMC:-}" ] && command -v omc >/dev/null 2>&1; then
  OMC="$(command -v omc)"
  export OMC
fi

start_mock_router() {
  mr_log="$1"
  shift
  mr_pfile="$TMP_DIR/mr.port"
  rm -f "$mr_pfile" "$mr_log"
  "$MR_BIN" --port 0 --port-file "$mr_pfile" --log-file "$mr_log" "$@" >"$TMP_DIR/mr.stdout" 2>"$TMP_DIR/mr.stderr" &
  MR_PID=$!
  mr_i=0
  while [ ! -s "$mr_pfile" ] && [ "$mr_i" -lt 80 ]; do
    sleep 0.05
    mr_i=$((mr_i + 1))
  done
  [ -s "$mr_pfile" ] || fail "mock-router failed to bind port"
  MR_PORT="$(tr -d ' \r\n' < "$mr_pfile")"
  MR_URL="http://127.0.0.1:$MR_PORT"
}

stop_mock_router() {
  if [ -n "$MR_PID" ]; then
    kill "$MR_PID" >/dev/null 2>&1 || true
    wait "$MR_PID" >/dev/null 2>&1 || true
    MR_PID=""
  fi
}

TS_UTC="$(date -u +%FT%TZ)"
GIT_BRANCH="$(git -C "$REPO_ROOT" rev-parse --abbrev-ref HEAD 2>/dev/null || echo unknown)"
GIT_COMMIT="$(git -C "$REPO_ROOT" rev-parse HEAD 2>/dev/null || echo unknown)"
Q36_BYTES="$(file_size "$Q36_BIN")"
MR_BYTES="$(file_size "$MR_BIN")"
UT_BYTES="$(file_size "$UT_BIN")"
OMC_SHA="unknown"
if [ -n "${OMC:-}" ] && [ -f "$OMC" ]; then
  if command -v sha256sum >/dev/null 2>&1; then
    OMC_SHA="$(sha256sum "$OMC" | awk '{print $1}')"
  elif command -v shasum >/dev/null 2>&1; then
    OMC_SHA="$(shasum -a 256 "$OMC" | awk '{print $1}')"
  fi
fi

echo "================================================================="
echo "omega-harness/om Empirical Benchmark Suite"
echo "  timestamp : $TS_UTC"
echo "  host      : $HOST_OS $HOST_ARCH"
echo "  git       : $GIT_BRANCH @ $GIT_COMMIT"
echo "  q36-chat  : $Q36_BYTES bytes"
echo "  omc sha256: $OMC_SHA"
echo "================================================================="

TIER_A_JSON="null"
TIER_B_JSON="null"

# =====================================================================
# TIER A: Deterministic Offline Harness Microbenchmarks
# =====================================================================
if [ "$LIVE_ONLY" -eq 0 ]; then
  echo ""
  echo "=== Tier A: Deterministic Offline Harness Microbenchmarks ==="

  # A1. Cold Startup Latency
  q36_cold_f="$TMP_DIR/a1_q36.ns"
  : > "$q36_cold_f"
  i=1
  while [ "$i" -le "$COLD_ITERS" ]; do
    t0="$(now_ns)"
    "$Q36_BIN" --help >/dev/null
    t1="$(now_ns)"
    printf '%s\n' "$((t1 - t0))" >> "$q36_cold_f"
    i=$((i + 1))
  done
  set -- $(stats_ms "$q36_cold_f")
  A1_Q36_N="$1"; A1_Q36_MIN="$2"; A1_Q36_MED="$3"; A1_Q36_MEAN="$4"; A1_Q36_MAX="$5"

  A1_NODE_JSON="null"
  A1_NODE_NOTE="not installed"
  A1_SPEEDUP_NODE="null"
  if command -v node >/dev/null 2>&1; then
    node_cold_f="$TMP_DIR/a1_node.ns"
    : > "$node_cold_f"
    i=1
    while [ "$i" -le "$COLD_ITERS" ]; do
      t0="$(now_ns)"
      node -e "process.exit(0)" >/dev/null
      t1="$(now_ns)"
      printf '%s\n' "$((t1 - t0))" >> "$node_cold_f"
      i=$((i + 1))
    done
    set -- $(stats_ms "$node_cold_f")
    A1_ND_N="$1"; A1_ND_MIN="$2"; A1_ND_MED="$3"; A1_ND_MEAN="$4"; A1_ND_MAX="$5"
    A1_SPEEDUP_NODE="$(div_f3 "$A1_ND_MED" "$A1_Q36_MED")"
    A1_NODE_JSON="{\"iters\":$A1_ND_N,\"min_ms\":$A1_ND_MIN,\"median_ms\":$A1_ND_MED,\"mean_ms\":$A1_ND_MEAN,\"max_ms\":$A1_ND_MAX}"
    A1_NODE_NOTE="median=${A1_ND_MED}ms (${A1_SPEEDUP_NODE}x faster than bare node)"
  fi

  A1_CLI_JS_JSON="null"
  if command -v node >/dev/null 2>&1 && [ -f "$REPO_ROOT/cli/dist/index.js" ]; then
    clijs_f="$TMP_DIR/a1_clijs.ns"
    : > "$clijs_f"
    i=1
    while [ "$i" -le "$COLD_ITERS" ]; do
      t0="$(now_ns)"
      node "$REPO_ROOT/cli/dist/index.js" --help >/dev/null 2>&1 || true
      t1="$(now_ns)"
      printf '%s\n' "$((t1 - t0))" >> "$clijs_f"
      i=$((i + 1))
    done
    set -- $(stats_ms "$clijs_f")
    A1_CLI_JS_JSON="{\"iters\":$1,\"min_ms\":$2,\"median_ms\":$3,\"mean_ms\":$4,\"max_ms\":$5}"
  fi
  echo "[A1 Cold Startup ($COLD_ITERS runs)] q36-chat: median=${A1_Q36_MED}ms (min=${A1_Q36_MIN}ms, max=${A1_Q36_MAX}ms) | bare node: $A1_NODE_NOTE"

  # A2. Parallel vs Serial Tool Dispatch Speedup (4-way & 8-way + OS 4x250ms worker fan-out)
  PAR_WS="$TMP_DIR/par_ws"
  mkdir -p "$PAR_WS/sub"
  printf 'BENCH_NEEDLE line one\nline two\n' > "$PAR_WS/b0.txt"
  printf 'BENCH_ALT line one\nline two\n' > "$PAR_WS/b1.txt"
  printf 'sub file\n' > "$PAR_WS/sub/s0.txt"
  (
    cd "$PAR_WS"
    git init -q
    git config user.email "bench@omega.local"
    git config user.name "Omega Bench"
    git add .
    git commit -q -m "bench init"
  )

  start_mock_router "$TMP_DIR/a2.log" --keepalive
  a2_par4_f="$TMP_DIR/a2_par4.ns"
  a2_ser4_f="$TMP_DIR/a2_ser4.ns"
  a2_par8_f="$TMP_DIR/a2_par8.ns"
  a2_ser8_f="$TMP_DIR/a2_ser8.ns"
  : > "$a2_par4_f"; : > "$a2_ser4_f"; : > "$a2_par8_f"; : > "$a2_ser8_f"

  i=1
  while [ "$i" -le "$BENCH_ITERS" ]; do
    t0="$(now_ns)"
    o="$(cd "$PAR_WS" && "$Q36_BIN" --no-tunnel --url "$MR_URL" --yolo -p "BENCH_PAR_4" </dev/null)"
    t1="$(now_ns)"
    printf '%s' "$o" | grep -Fq "BENCH_PAR_4_DONE" || fail "BENCH_PAR_4 did not finish: $o"
    printf '%s\n' "$((t1 - t0))" >> "$a2_par4_f"

    t0="$(now_ns)"
    o="$(cd "$PAR_WS" && "$Q36_BIN" --no-tunnel --url "$MR_URL" --yolo -p "BENCH_SER_4" </dev/null)"
    t1="$(now_ns)"
    printf '%s' "$o" | grep -Fq "BENCH_SER_4_DONE" || fail "BENCH_SER_4 did not finish: $o"
    printf '%s\n' "$((t1 - t0))" >> "$a2_ser4_f"

    t0="$(now_ns)"
    o="$(cd "$PAR_WS" && "$Q36_BIN" --no-tunnel --url "$MR_URL" --yolo -p "BENCH_PAR_8" </dev/null)"
    t1="$(now_ns)"
    printf '%s' "$o" | grep -Fq "BENCH_PAR_8_DONE" || fail "BENCH_PAR_8 did not finish: $o"
    printf '%s\n' "$((t1 - t0))" >> "$a2_par8_f"

    t0="$(now_ns)"
    o="$(cd "$PAR_WS" && "$Q36_BIN" --no-tunnel --url "$MR_URL" --yolo -p "BENCH_SER_8" </dev/null)"
    t1="$(now_ns)"
    printf '%s' "$o" | grep -Fq "BENCH_SER_8_DONE" || fail "BENCH_SER_8 did not finish: $o"
    printf '%s\n' "$((t1 - t0))" >> "$a2_ser8_f"

    i=$((i + 1))
  done
  stop_mock_router

  set -- $(stats_ms "$a2_par4_f"); A2_P4_MIN="$2"; A2_P4_MED="$3"; A2_P4_MAX="$5"
  set -- $(stats_ms "$a2_ser4_f"); A2_S4_MIN="$2"; A2_S4_MED="$3"; A2_S4_MAX="$5"
  set -- $(stats_ms "$a2_par8_f"); A2_P8_MIN="$2"; A2_P8_MED="$3"; A2_P8_MAX="$5"
  set -- $(stats_ms "$a2_ser8_f"); A2_S8_MIN="$2"; A2_S8_MED="$3"; A2_S8_MAX="$5"
  A2_SP4="$(div_f3 "$A2_S4_MED" "$A2_P4_MED")"
  A2_SP8="$(div_f3 "$A2_S8_MED" "$A2_P8_MED")"

  # OS 4x 250ms worker speedup from pure-OM unit-tests
  a2_osw_f="$TMP_DIR/a2_osw.ns"
  : > "$a2_osw_f"
  i=1
  while [ "$i" -le 3 ]; do
    ut_out="$("$UT_BIN")"
    ms_val="$(printf '%s\n' "$ut_out" | sed -n 's/.*os_parallel_fanout_speedup (elapsed_ms=\([0-9][0-9]*\).*/\1/p' | head -n 1)"
    [ -n "$ms_val" ] || fail "could not parse os_parallel_fanout_speedup from unit-tests"
    printf '%s\n' "$((ms_val * 1000000))" >> "$a2_osw_f"
    i=$((i + 1))
  done
  set -- $(stats_ms "$a2_osw_f"); A2_OSW_MIN="$2"; A2_OSW_MED="$3"; A2_OSW_MAX="$5"
  A2_OSW_SP="$(div_f3 "1000.000" "$A2_OSW_MED")"
  echo "[A2 Parallel Tool Dispatch] 4-way: par=${A2_P4_MED}ms vs ser=${A2_S4_MED}ms (${A2_SP4}x) | 8-way: par=${A2_P8_MED}ms vs ser=${A2_S8_MED}ms (${A2_SP8}x) | OS 4x250ms: ${A2_OSW_MED}ms vs 1000ms (${A2_OSW_SP}x)"

  # A3. Parallel Subagent Fan-Out Latency (3-way and 8-way)
  # Note: mock-router runs without --keepalive so concurrent subagent processes do not block on parent socket.
  start_mock_router "$TMP_DIR/a3.log"
  a3_sub3_f="$TMP_DIR/a3_sub3.ns"
  a3_sub8_f="$TMP_DIR/a3_sub8.ns"
  : > "$a3_sub3_f"; : > "$a3_sub8_f"
  i=1
  while [ "$i" -le "$BENCH_ITERS" ]; do
    t0="$(now_ns)"
    o="$(cd "$PAR_WS" && "$Q36_BIN" --no-tunnel --url "$MR_URL" -p "P4_SUB_PAR" </dev/null)"
    t1="$(now_ns)"
    printf '%s' "$o" | grep -Fq "P4_SUB_PAR_DONE" || fail "P4_SUB_PAR failed: $o"
    printf '%s\n' "$((t1 - t0))" >> "$a3_sub3_f"

    t0="$(now_ns)"
    o="$(cd "$PAR_WS" && "$Q36_BIN" --no-tunnel --url "$MR_URL" -p "BENCH_SUB_8" </dev/null)"
    t1="$(now_ns)"
    printf '%s' "$o" | grep -Fq "BENCH_SUB_8_DONE" || fail "BENCH_SUB_8 failed: $o"
    printf '%s\n' "$((t1 - t0))" >> "$a3_sub8_f"
    i=$((i + 1))
  done
  stop_mock_router

  set -- $(stats_ms "$a3_sub3_f"); A3_S3_MIN="$2"; A3_S3_MED="$3"; A3_S3_MAX="$5"
  set -- $(stats_ms "$a3_sub8_f"); A3_S8_MIN="$2"; A3_S8_MED="$3"; A3_S8_MAX="$5"
  A3_S3_AMORT="$(div_f3 "$A3_S3_MED" "3")"
  A3_S8_AMORT="$(div_f3 "$A3_S8_MED" "8")"
  echo "[A3 Parallel Subagents] 3-way: median=${A3_S3_MED}ms (${A3_S3_AMORT}ms/subagent) | 8-way: median=${A3_S8_MED}ms (${A3_S8_AMORT}ms/subagent)"

  # A4. Speculative Parallel verify_candidates Throughput (8 candidates + 1 mutant = 9 parallel omc compiles+runs)
  start_mock_router "$TMP_DIR/a4.log"
  a4_vc8_f="$TMP_DIR/a4_vc8.ns"
  : > "$a4_vc8_f"
  i=1
  while [ "$i" -le "$BENCH_ITERS" ]; do
    t0="$(now_ns)"
    o="$(cd "$PAR_WS" && "$Q36_BIN" --no-tunnel --url "$MR_URL" --yolo -p "BENCH_VC_8" </dev/null)"
    t1="$(now_ns)"
    printf '%s' "$o" | grep -Fq "BENCH_VC_8_DONE" || fail "BENCH_VC_8 failed: $o"
    printf '%s\n' "$((t1 - t0))" >> "$a4_vc8_f"
    i=$((i + 1))
  done
  a4_tail="$(tail -n 1 "$TMP_DIR/a4.log")"
  printf '%s' "$a4_tail" | grep -Fq '\"winner_id\":\"c8_win\"' || fail "BENCH_VC_8 did not pick c8_win"
  printf '%s' "$a4_tail" | grep -Fq '\"mutant_rejected\":true' || fail "BENCH_VC_8 did not reject negative-control mutant"
  stop_mock_router

  set -- $(stats_ms "$a4_vc8_f"); A4_MIN="$2"; A4_MED="$3"; A4_MAX="$5"
  A4_CAND_PS="$(div_f3 "8000.000" "$A4_MED")"
  A4_SLOTS_PS="$(div_f3 "9000.000" "$A4_MED")"
  echo "[A4 Speculative verify_candidates (8+1 mutant)] median=${A4_MED}ms (min=${A4_MIN}ms, max=${A4_MAX}ms) | ${A4_CAND_PS} cands/s (${A4_SLOTS_PS} total compiles+runs/s)"

  # A5. HTTP/1.1 Keep-Alive vs No-KeepAlive 20-Turn Loop & KV-Prefix Stability
  start_mock_router "$TMP_DIR/a5.log" --keepalive
  a5_in="$(
    k=1
    while [ "$k" -le 20 ]; do
      printf 'bench_ka_turn_%d\n' "$k"
      k=$((k + 1))
    done
    printf '/status\n/quit\n'
  )"
  a5_ka_f="$TMP_DIR/a5_ka.ns"
  a5_noka_f="$TMP_DIR/a5_noka.ns"
  : > "$a5_ka_f"; : > "$a5_noka_f"
  A5_KA_REUSES=0; A5_KA_KV_HITS=0; A5_KA_KV_MISSES=0
  A5_NOKA_REUSES=0; A5_NOKA_KV_HITS=0; A5_NOKA_KV_MISSES=0

  i=1
  while [ "$i" -le "$BENCH_ITERS" ]; do
    t0="$(now_ns)"
    o="$(cd "$PAR_WS" && printf '%s' "$a5_in" | "$Q36_BIN" --no-tunnel --url "$MR_URL" --repl)"
    t1="$(now_ns)"
    printf '%s\n' "$((t1 - t0))" >> "$a5_ka_f"
    st="$(printf '%s\n' "$o" | grep 'status: model=' | tail -n 1)"
    A5_KA_REUSES="$(printf '%s' "$st" | sed -n 's/.*ka_reuses=\([0-9][0-9]*\).*/\1/p')"
    A5_KA_KV_HITS="$(printf '%s' "$st" | sed -n 's/.*kv_hits=\([0-9][0-9]*\).*/\1/p')"
    A5_KA_KV_MISSES="$(printf '%s' "$st" | sed -n 's/.*kv_misses=\([0-9][0-9]*\).*/\1/p')"

    t0="$(now_ns)"
    o="$(cd "$PAR_WS" && printf '%s' "$a5_in" | "$Q36_BIN" --no-tunnel --no-keepalive --url "$MR_URL" --repl)"
    t1="$(now_ns)"
    printf '%s\n' "$((t1 - t0))" >> "$a5_noka_f"
    st2="$(printf '%s\n' "$o" | grep 'status: model=' | tail -n 1)"
    A5_NOKA_REUSES="$(printf '%s' "$st2" | sed -n 's/.*ka_reuses=\([0-9][0-9]*\).*/\1/p')"
    A5_NOKA_KV_HITS="$(printf '%s' "$st2" | sed -n 's/.*kv_hits=\([0-9][0-9]*\).*/\1/p')"
    A5_NOKA_KV_MISSES="$(printf '%s' "$st2" | sed -n 's/.*kv_misses=\([0-9][0-9]*\).*/\1/p')"
    i=$((i + 1))
  done
  stop_mock_router

  [ "${A5_KA_REUSES:-0}" -ge 19 ] || fail "expected ka_reuses>=19, got ${A5_KA_REUSES:-0}"
  [ "${A5_KA_KV_HITS:-0}" -eq 19 ] || fail "expected kv_hits=19, got ${A5_KA_KV_HITS:-0}"
  [ "${A5_KA_KV_MISSES:-1}" -eq 0 ] || fail "expected kv_misses=0, got ${A5_KA_KV_MISSES:-1}"
  [ "${A5_NOKA_REUSES:-1}" -eq 0 ] || fail "expected --no-keepalive ka_reuses=0, got ${A5_NOKA_REUSES:-1}"

  set -- $(stats_ms "$a5_ka_f"); A5_KA_MIN="$2"; A5_KA_MED="$3"; A5_KA_MAX="$5"
  set -- $(stats_ms "$a5_noka_f"); A5_NK_MIN="$2"; A5_NK_MED="$3"; A5_NK_MAX="$5"
  A5_KA_MPT="$(div_f3 "$A5_KA_MED" "20")"
  A5_NK_MPT="$(div_f3 "$A5_NK_MED" "20")"
  A5_KA_SP="$(div_f3 "$A5_NK_MED" "$A5_KA_MED")"
  echo "[A5 20-Turn Keep-Alive & KV Stability] keep-alive: ${A5_KA_MED}ms (${A5_KA_MPT}ms/turn, ka_reuses=$A5_KA_REUSES, kv_hits=$A5_KA_KV_HITS, kv_misses=$A5_KA_KV_MISSES) | no-ka: ${A5_NK_MED}ms (${A5_NK_MPT}ms/turn, ka_reuses=$A5_NOKA_REUSES) | speedup=${A5_KA_SP}x"

  # A6. Zero-Drop Compaction (70 turns / 140 msgs > CLI_HIST_CAP) + 64 KiB Spill-to-Disk
  a6_cmp_in="$(
    k=1
    while [ "$k" -le 69 ]; do
      printf 'bench_cmp_turn_%d\n' "$k"
      k=$((k + 1))
    done
    printf 'BENCH_OVER_CAP_70_SENTINEL\n/status\n/quit\n'
  )"
  a6_cmp_f="$TMP_DIR/a6_cmp.ns"
  : > "$a6_cmp_f"
  A6_COMPACTIONS=0
  A6_KA_RECONN=0
  i=1
  while [ "$i" -le 3 ]; do
    start_mock_router "$TMP_DIR/a6_cmp_${i}.log" --keepalive
    t0="$(now_ns)"
    o="$(cd "$PAR_WS" && printf '%s' "$a6_cmp_in" | "$Q36_BIN" --no-tunnel --url "$MR_URL" --repl)"
    t1="$(now_ns)"
    printf '%s\n' "$((t1 - t0))" >> "$a6_cmp_f"
    st="$(printf '%s\n' "$o" | grep 'status: model=' | tail -n 1)"
    A6_COMPACTIONS="$(printf '%s' "$st" | sed -n 's/.*compactions=\([0-9][0-9]*\).*/\1/p')"
    A6_KA_RECONN="$(printf '%s' "$st" | sed -n 's/.*ka_reconnects=\([0-9][0-9]*\).*/\1/p')"
    a6_tail="$(tail -n 1 "$TMP_DIR/a6_cmp_${i}.log")"
    printf '%s' "$a6_tail" | grep -Fq "[Compacted Session Summary]" || fail "70-turn stress run iter $i did not emit compaction summary"
    printf '%s' "$a6_tail" | grep -Fq "BENCH_OVER_CAP_70_SENTINEL" || fail "70-turn stress run iter $i dropped sentinel turn"
    stop_mock_router
    i=$((i + 1))
  done

  set -- $(stats_ms "$a6_cmp_f"); A6_CMP_MIN="$2"; A6_CMP_MED="$3"; A6_CMP_MAX="$5"
  A6_CMP_MPT="$(div_f3 "$A6_CMP_MED" "70")"

  # 64 KiB spill-to-disk
  start_mock_router "$TMP_DIR/a6_spil.log" --keepalive
  a6_spil_f="$TMP_DIR/a6_spil.ns"
  : > "$a6_spil_f"
  i=1
  while [ "$i" -le "$BENCH_ITERS" ]; do
    t0="$(now_ns)"
    o="$(cd "$PAR_WS" && "$Q36_BIN" --no-tunnel --url "$MR_URL" --yolo -p "BENCH_SPILL_64K" </dev/null)"
    t1="$(now_ns)"
    printf '%s' "$o" | grep -Fq "BENCH_SPILL_64K_DONE" || fail "BENCH_SPILL_64K failed: $o"
    printf '%s\n' "$((t1 - t0))" >> "$a6_spil_f"
    i=$((i + 1))
  done
  a6_stail="$(tail -n 1 "$TMP_DIR/a6_spil.log")"
  printf '%s' "$a6_stail" | grep -Fq '\"spilled\":true' || fail "64 KiB spill missing spilled:true"
  printf '%s' "$a6_stail" | grep -Fq '\"total_bytes\":67200' || fail "64 KiB spill missing total_bytes:67200"
  spill_path="$(printf '%s' "$a6_stail" | sed -n 's/.*\\"spill_path\\":\\"\([^\\]*\)\\".*/\1/p')"
  [ -n "$spill_path" ] && [ -f "$spill_path" ] || fail "64 KiB spill file missing: $spill_path"
  A6_SPILL_BYTES="$(file_size "$spill_path")"
  [ "$A6_SPILL_BYTES" -eq 67200 ] || fail "64 KiB spill file expected 67200 bytes, got $A6_SPILL_BYTES"
  stop_mock_router

  set -- $(stats_ms "$a6_spil_f"); A6_SP_MIN="$2"; A6_SP_MED="$3"; A6_SP_MAX="$5"
  echo "[A6 Zero-Drop Compaction + 64 KiB Spill] 70-turn: median=${A6_CMP_MED}ms (${A6_CMP_MPT}ms/turn, compactions=$A6_COMPACTIONS, ka_reconnects=$A6_KA_RECONN) | 67.2KB spill: median=${A6_SP_MED}ms (disk=${A6_SPILL_BYTES}B)"

  TIER_A_JSON=$(cat << EOF
{
  "cold_startup": {
    "q36_chat": {"iters": $A1_Q36_N, "min_ms": $A1_Q36_MIN, "median_ms": $A1_Q36_MED, "mean_ms": $A1_Q36_MEAN, "max_ms": $A1_Q36_MAX},
    "node_bare": $A1_NODE_JSON,
    "cli_dist_js": $A1_CLI_JS_JSON,
    "speedup_vs_node_bare": $A1_SPEEDUP_NODE
  },
  "parallel_tool_dispatch": {
    "iters": $BENCH_ITERS,
    "par_4": {"min_ms": $A2_P4_MIN, "median_ms": $A2_P4_MED, "max_ms": $A2_P4_MAX},
    "ser_4": {"min_ms": $A2_S4_MIN, "median_ms": $A2_S4_MED, "max_ms": $A2_S4_MAX},
    "speedup_4way": $A2_SP4,
    "par_8": {"min_ms": $A2_P8_MIN, "median_ms": $A2_P8_MED, "max_ms": $A2_P8_MAX},
    "ser_8": {"min_ms": $A2_S8_MIN, "median_ms": $A2_S8_MED, "max_ms": $A2_S8_MAX},
    "speedup_8way": $A2_SP8,
    "os_4x250ms_workers": {"iters": 3, "min_ms": $A2_OSW_MIN, "median_ms": $A2_OSW_MED, "max_ms": $A2_OSW_MAX, "seq_baseline_ms": 1000.000, "speedup": $A2_OSW_SP}
  },
  "parallel_subagents": {
    "iters": $BENCH_ITERS,
    "fanout_3": {"min_ms": $A3_S3_MIN, "median_ms": $A3_S3_MED, "max_ms": $A3_S3_MAX, "amortized_ms_per_subagent": $A3_S3_AMORT},
    "fanout_8": {"min_ms": $A3_S8_MIN, "median_ms": $A3_S8_MED, "max_ms": $A3_S8_MAX, "amortized_ms_per_subagent": $A3_S8_AMORT}
  },
  "verify_candidates_8_plus_mutant": {
    "iters": $BENCH_ITERS,
    "candidates": 8,
    "total_slots_with_mutant": 9,
    "min_ms": $A4_MIN,
    "median_ms": $A4_MED,
    "max_ms": $A4_MAX,
    "candidates_per_sec": $A4_CAND_PS,
    "total_slots_per_sec": $A4_SLOTS_PS,
    "winner_id": "c8_win",
    "mutant_rejected": true
  },
  "keepalive_kv_stability_20_turns": {
    "iters": $BENCH_ITERS,
    "turns": 20,
    "keepalive": {"min_ms": $A5_KA_MIN, "median_ms": $A5_KA_MED, "max_ms": $A5_KA_MAX, "ms_per_turn": $A5_KA_MPT, "ka_reuses": $A5_KA_REUSES, "kv_hits": $A5_KA_KV_HITS, "kv_misses": $A5_KA_KV_MISSES, "kv_stability_pct": 100.0},
    "no_keepalive": {"min_ms": $A5_NK_MIN, "median_ms": $A5_NK_MED, "max_ms": $A5_NK_MAX, "ms_per_turn": $A5_NK_MPT, "ka_reuses": $A5_NOKA_REUSES, "kv_hits": $A5_NOKA_KV_HITS, "kv_misses": $A5_NOKA_KV_MISSES},
    "speedup_keepalive": $A5_KA_SP
  },
  "compaction_and_spill": {
    "compaction_70_turns": {"iters": 3, "turns": 70, "min_ms": $A6_CMP_MIN, "median_ms": $A6_CMP_MED, "max_ms": $A6_CMP_MAX, "ms_per_turn": $A6_CMP_MPT, "compactions": $A6_COMPACTIONS, "ka_reconnects": $A6_KA_RECONN, "zero_drop_verified": true},
    "spill_64k": {"iters": $BENCH_ITERS, "bytes": $A6_SPILL_BYTES, "min_ms": $A6_SP_MIN, "median_ms": $A6_SP_MED, "max_ms": $A6_SP_MAX, "disk_exact_match": true}
  }
}
EOF
)
fi

# =====================================================================
# TIER B: Live Model Agentic Coding Benchmark (--live --endpoint URL)
# =====================================================================
extract_om_code() {
  in_file="$1"
  out_file="$2"
  # Extract the last fenced code block (``` or ```omega or ```om) containing fn main; fallback to any line starting with om2..end
  awk '
    /^```/ {
      if (in_blk) {
        in_blk = 0;
        if (cur ~ /fn main/) best = cur;
        else if (best == "") best = cur;
        cur = "";
      } else {
        in_blk = 1;
        cur = "";
      }
      next;
    }
    in_blk { cur = cur $0 "\n"; }
    END {
      if (best != "") printf "%s", best;
    }
  ' "$in_file" > "$out_file"
}

verify_om_artifact() {
  om_file="$1"
  exp_stdout="$2"
  exp_exit="$3"
  req_substr="$4"
  V_COMPILE_OK=0
  V_TEST_OK=0
  if [ ! -s "$om_file" ]; then
    return 0
  fi
  if [ -n "$req_substr" ]; then
    if ! grep -Fq -- "$req_substr" "$om_file"; then
      return 0
    fi
  fi
  v_bin="$TMP_DIR/verify_bin.$$"
  rm -f "$v_bin"
  set +e
  "$OMC" < "$om_file" > "$v_bin" 2>"$TMP_DIR/verify_omc.err"
  c_rc=$?
  set -e
  if [ "$c_rc" -ne 0 ] || [ ! -s "$v_bin" ]; then
    rm -f "$v_bin"
    return 0
  fi
  V_COMPILE_OK=1
  chmod +x "$v_bin"
  v_got="$TMP_DIR/verify_got.$$"
  v_exp="$TMP_DIR/verify_exp.$$"
  printf '%s\n' "$exp_stdout" > "$v_exp"
  set +e
  "$v_bin" >"$v_got" 2>/dev/null
  r_rc=$?
  set -e
  rm -f "$v_bin"
  if [ "$r_rc" -eq "$exp_exit" ] && cmp -s "$v_got" "$v_exp"; then
    V_TEST_OK=1
  fi
  rm -f "$v_got" "$v_exp"
}

seed_task_workspace() {
  tid="$1"
  ws="$2"
  mkdir -p "$ws"
  case "$tid" in
    t2_struct_edit)
      cat > "$ws/rect_area.om" << 'EOF'
om2

struct Rect w ulong h ulong end
global ob uchar 32

fn putu v ulong to void
  i = ulong 31
  put ob 31 uchar 10
  n = v
  while true bound 20
    i = sub i ulong 1
    put ob i uchar add rem n ulong 10 ulong 48
    n = div n ulong 10
    if eq n ulong 0
      break
    end
  end
  w = write 1 ob i sub ulong 32 i
end

fn rect_area r view Rect to ulong
  ret add get r w get r h
end

fn rect_perim r view Rect to ulong
  ret add get r w get r h
end

fn main to int
  r = new Rect 7 5
  a = rect_area r
  p = rect_perim r
  putu add a p
  ret 0
end
EOF
      ;;
    t3_fix_err_trap)
      cat > "$ws/sum_arr.om" << 'EOF'
om2

global ob uchar 32

fn putu v ulong to void
  i = ulong 31
  put ob 31 uchar 10
  n = v
  while true bound 20
    i = sub i ulong 1
    put ob i uchar add rem n ulong 10 ulong 48
    n = div n ulong 10
    if eq n ulong 0
      break
    end
  end
  w = write 1 ob i sub ulong 32 i
end

fn main to int
  a = new ulong 5 0
  put a 0 ulong 10
  put a 1 ulong 20
  put a 2 ulong 30
  put a 3 ulong 40
  put a 4 ulong 50
  total = ulong 0
  for i ulong 6 bound 16
    total = add tot_sum get a i
  end
  putu total
  ret 0
end
EOF
      ;;
    t4_multifile_patch)
      printf 'ALPHA=17\n' > "$ws/cfg_a.txt"
      printf 'BETA=23\n' > "$ws/cfg_b.txt"
      printf 'GAMMA=9\n' > "$ws/cfg_c.txt"
      ;;
  esac
}

run_live_arm() {
  tid="$1"
  arm="$2"
  target_file="$3"
  exp_stdout="$4"
  exp_exit="$5"
  req_substr="$6"
  prompt_txt="$7"
  extra_flags="$8"

  ws="$TMP_DIR/live_${tid}_${arm}"
  rm -rf "$ws"
  seed_task_workspace "$tid" "$ws"

  out_log="$TMP_DIR/live_${tid}_${arm}.out"
  t0="$(now_ns)"
  set +e
  # Send prompt + /status + /quit in --repl mode so we get exact kv_hits / ka_reuses telemetry
  (
    cd "$ws"
    # shellcheck disable=SC2086
    printf '%s\n/status\n/quit\n' "$prompt_txt" | "$Q36_BIN" --no-tunnel --url "$ENDPOINT" --model "$LIVE_MODEL" --think --max-tokens 4096 $extra_flags --repl >"$out_log" 2>&1
  )
  run_rc=$?
  set -e
  t1="$(now_ns)"

  ARM_WALL_MS="$(awk -v ns="$((t1 - t0))" 'BEGIN { printf "%.3f", ns / 1000000.0; }')"
  st_line="$(grep 'status: model=' "$out_log" | tail -n 1 || true)"
  ARM_KV_HITS="$(printf '%s' "$st_line" | sed -n 's/.*kv_hits=\([0-9][0-9]*\).*/\1/p')"
  ARM_KV_MISSES="$(printf '%s' "$st_line" | sed -n 's/.*kv_misses=\([0-9][0-9]*\).*/\1/p')"
  ARM_KA_REUSES="$(printf '%s' "$st_line" | sed -n 's/.*ka_reuses=\([0-9][0-9]*\).*/\1/p')"
  [ -n "$ARM_KV_HITS" ] || ARM_KV_HITS=0
  [ -n "$ARM_KV_MISSES" ] || ARM_KV_MISSES=0
  [ -n "$ARM_KA_REUSES" ] || ARM_KA_REUSES=0
  ARM_TURNS=$((1 + ARM_KV_HITS + ARM_KV_MISSES))

  if [ "$arm" = "baseline" ]; then
    extract_om_code "$out_log" "$ws/$target_file"
  fi

  verify_om_artifact "$ws/$target_file" "$exp_stdout" "$exp_exit" "$req_substr"
  ARM_COMPILE_OK="$V_COMPILE_OK"
  ARM_TEST_OK="$V_TEST_OK"
  ARM_PASS=0
  if [ "$ARM_COMPILE_OK" -eq 1 ] && [ "$ARM_TEST_OK" -eq 1 ]; then
    ARM_PASS=1
  fi
  ARM_VC_USED=0
  if grep -Fq "[tool] verify_candidates" "$out_log"; then
    ARM_VC_USED=1
  fi
}

if [ "$LIVE_MODE" -eq 1 ]; then
  echo ""
  echo "=== Tier B: Live Model Agentic Coding Benchmark ==="
  echo "  endpoint: $ENDPOINT"
  echo "  model   : $LIVE_MODEL"

  health_json="$(curl -sf "$ENDPOINT/health" 2>/dev/null || true)"
  [ -n "$health_json" ] || fail "live endpoint $ENDPOINT/health unreachable"
  echo "  health  : $health_json"

  BASE_PASS_CNT=0
  NG_PASS_CNT=0
  TASKS_JSON=""

  # Shared OM-2 syntax reminder kept concise and identical for fairness
  OM2_HINT='Seeded OM-2 rules: start with "om2", globals/structs before fn, arithmetic is prefix (add a b, sub a b, mul a b, div a b, rem a b), comparisons prefix (lt a b, le a b, gt a b, ge a b, eq a b, ne a b), every while/for needs bound N, output via write 1 buf off len, fn main to int ... ret 0 end.'

  # Task 1: Prime sum < 100 = 1060
  T1_BASE_P="Write a complete seeded OM-2 program prime_sum.om that computes the sum of all prime numbers strictly less than 100 (expected 1060) and prints 1060 followed by a newline to stdout, exiting 0. $OM2_HINT Reply with ONLY a single fenced code block containing the complete OM-2 source."
  T1_NG_P="Create prime_sum.om in the current directory in seeded OM-2 that computes the sum of all prime numbers strictly less than 100 and prints the decimal sum followed by a newline to stdout, exiting 0. $OM2_HINT Use write_file (auto-compiles with --omega-verify; if you hit syntax errors you can also call load_skill name=\"writing-omega\") and verify execution with omc_run until stdout is 1060 and exit code is 0."

  # Task 2: Struct + edit_file bugfix
  T2_BASE_P="Here is buggy rect_area.om: om2 | struct Rect w ulong h ulong end | global ob uchar 32 | fn putu prints ulong+newline | fn rect_area r view Rect to ulong currently returns add get r w get r h | fn rect_perim r view Rect to ulong currently returns add get r w get r h | fn main creates r = new Rect 7 5 and prints add rect_area(r) rect_perim(r). Fix rect_area to return w*h and rect_perim to return 2*(w+h) so it prints 59. $OM2_HINT Reply with ONLY a single fenced code block containing the complete fixed OM-2 source keeping struct Rect."
  T2_NG_P="Inspect rect_area.om using read_file. Fix both bugs using edit_file: rect_area must return mul get r w get r h, and rect_perim must return mul ulong 2 add get r w get r h (keep struct Rect intact). Verify with omc_run that stdout is 59 and exit code is 0."

  # Task 3: Compiler error + runtime trap 103 bounds bug
  T3_BASE_P="Fix sum_arr.om which has a compiler error (total = add tot_sum get a i uses undeclared tot_sum) and an off-by-one bounds trap 103 (a = new ulong 5 0 with loop for i ulong 6 bound 16). Elements are 10,20,30,40,50; sum must print 150 followed by newline and exit 0. $OM2_HINT Reply with ONLY a single fenced code block containing the complete fixed OM-2 source."
  T3_NG_P="Inspect sum_arr.om using read_file and omc_compile. It has both a compiler error 3 (undeclared identifier tot_sum) and a runtime bounds trap 103 (loop iterates 6 times on a 5-element array). Fix both bugs with edit_file and verify with omc_run until it compiles cleanly, prints 150, and exits 0."

  # Task 4: Multi-file read (3 files) + combined.om
  T4_BASE_P="Given cfg_a.txt (ALPHA=17), cfg_b.txt (BETA=23), cfg_c.txt (GAMMA=9), write combined.om in seeded OM-2 that computes ALPHA * BETA + GAMMA and prints the decimal result followed by newline to stdout, exiting 0. $OM2_HINT Reply with ONLY a single fenced code block containing the complete OM-2 source."
  T4_NG_P="Read cfg_a.txt, cfg_b.txt, and cfg_c.txt in parallel using read_file. Then write combined.om in seeded OM-2 that computes ALPHA * BETA + GAMMA and prints the decimal result followed by a newline to stdout, exiting 0. $OM2_HINT Verify with omc_run."

  # Task 5: Fibonacci(10)=55 with verify_candidates + negative control mutant
  T5_BASE_P="Write fib10.om in seeded OM-2 that computes fib(10) where fib(0)=0, fib(1)=1 (result 55), prints 55 followed by a newline to stdout, and exits 0. $OM2_HINT Reply with ONLY a single fenced code block containing the complete OM-2 source."
  T5_NG_P="Write fib10.om in seeded OM-2 that computes fib(10) (fib(0)=0, fib(1)=1 -> 55), prints 55 followed by a newline to stdout, and exits 0. $OM2_HINT First call verify_candidates with 2 OM-2 candidate implementations and a mutant_code printing 99\\n (expected_stdout \"55\\n\", expected_exit 0), then write the winning candidate to fib10.om and verify with omc_run."

  for task_spec in \
    "t1_prime_sum|prime_sum.om|1060|0||--yolo --omega-verify --omega-only --max-turns 10" \
    "t2_struct_edit|rect_area.om|59|0|struct Rect|--yolo --omega-verify --omega-only --max-turns 10" \
    "t3_fix_err_trap|sum_arr.om|150|0||--yolo --omega-verify --omega-only --max-turns 10" \
    "t4_multifile_patch|combined.om|400|0||--yolo --omega-verify --omega-only --max-turns 10" \
    "t5_verify_candidates|fib10.om|55|0||--yolo --omega-verify --omega-only --max-turns 10"
  do
    tid="$(printf '%s' "$task_spec" | cut -d'|' -f1)"
    tfile="$(printf '%s' "$task_spec" | cut -d'|' -f2)"
    texp="$(printf '%s' "$task_spec" | cut -d'|' -f3)"
    texit="$(printf '%s' "$task_spec" | cut -d'|' -f4)"
    tsub="$(printf '%s' "$task_spec" | cut -d'|' -f5)"
    tngf="$(printf '%s' "$task_spec" | cut -d'|' -f6)"

    case "$tid" in
      t1_prime_sum) bp="$T1_BASE_P"; np="$T1_NG_P" ;;
      t2_struct_edit) bp="$T2_BASE_P"; np="$T2_NG_P" ;;
      t3_fix_err_trap) bp="$T3_BASE_P"; np="$T3_NG_P" ;;
      t4_multifile_patch) bp="$T4_BASE_P"; np="$T4_NG_P" ;;
      t5_verify_candidates) bp="$T5_BASE_P"; np="$T5_NG_P" ;;
    esac

    run_live_arm "$tid" "baseline" "$tfile" "$texp" "$texit" "$tsub" "$bp" "--no-tools --max-turns 1"
    B_PASS="$ARM_PASS"; B_TURNS="$ARM_TURNS"; B_MS="$ARM_WALL_MS"; B_COK="$ARM_COMPILE_OK"; B_TOK="$ARM_TEST_OK"; B_KVH="$ARM_KV_HITS"; B_KAR="$ARM_KA_REUSES"
    [ "$B_PASS" -eq 1 ] && BASE_PASS_CNT=$((BASE_PASS_CNT + 1))

    run_live_arm "$tid" "nextgen" "$tfile" "$texp" "$texit" "$tsub" "$np" "$tngf"
    N_PASS="$ARM_PASS"; N_TURNS="$ARM_TURNS"; N_MS="$ARM_WALL_MS"; N_COK="$ARM_COMPILE_OK"; N_TOK="$ARM_TEST_OK"; N_KVH="$ARM_KV_HITS"; N_KAR="$ARM_KA_REUSES"; N_VC="$ARM_VC_USED"
    [ "$N_PASS" -eq 1 ] && NG_PASS_CNT=$((NG_PASS_CNT + 1))

    echo "  [$tid] baseline: pass=$B_PASS (compile=$B_COK test=$B_TOK turns=$B_TURNS wall=${B_MS}ms) | nextgen: pass=$N_PASS (compile=$N_COK test=$N_TOK turns=$N_TURNS wall=${N_MS}ms kv_hits=$N_KVH ka_reuses=$N_KAR vc=$N_VC)"

    t_entry=$(cat << EOF
    {
      "task_id": "$tid",
      "target_file": "$tfile",
      "baseline": {"pass": $([ "$B_PASS" -eq 1 ] && echo true || echo false), "turns": $B_TURNS, "wall_ms": $B_MS, "compile_ok": $([ "$B_COK" -eq 1 ] && echo true || echo false), "test_ok": $([ "$B_TOK" -eq 1 ] && echo true || echo false), "kv_hits": $B_KVH, "ka_reuses": $B_KAR},
      "nextgen": {"pass": $([ "$N_PASS" -eq 1 ] && echo true || echo false), "turns": $N_TURNS, "wall_ms": $N_MS, "compile_ok": $([ "$N_COK" -eq 1 ] && echo true || echo false), "test_ok": $([ "$N_TOK" -eq 1 ] && echo true || echo false), "kv_hits": $N_KVH, "ka_reuses": $N_KAR, "verify_candidates_called": $([ "$N_VC" -eq 1 ] && echo true || echo false)}
    }
EOF
)
    if [ -z "$TASKS_JSON" ]; then
      TASKS_JSON="$t_entry"
    else
      TASKS_JSON="$TASKS_JSON,
$t_entry"
    fi
  done

  echo "  [Tier B Summary] baseline=$BASE_PASS_CNT/5 | nextgen=$NG_PASS_CNT/5"

  TIER_B_JSON=$(cat << EOF
{
  "status": "RAN",
  "endpoint": "$(json_escape "$ENDPOINT")",
  "model": "$(json_escape "$LIVE_MODEL")",
  "baseline_passed": $BASE_PASS_CNT,
  "nextgen_passed": $NG_PASS_CNT,
  "total_tasks": 5,
  "tasks": [
$TASKS_JSON
  ]
}
EOF
)
else
  TIER_B_JSON='{"status": "NOT_RUN", "reason": "--live not passed"}'
fi

mkdir -p "$(dirname -- "$OUT_JSON")"
cat > "$OUT_JSON" << EOF
{
  "schema": "omega-harness-bench-v1",
  "timestamp_utc": "$TS_UTC",
  "host_os": "$HOST_OS",
  "host_arch": "$HOST_ARCH",
  "git_branch": "$(json_escape "$GIT_BRANCH")",
  "git_commit": "$GIT_COMMIT",
  "omc_sha256": "$OMC_SHA",
  "binaries": {
    "q36_chat_bytes": $Q36_BYTES,
    "mock_router_bytes": $MR_BYTES,
    "unit_tests_bytes": $UT_BYTES
  },
  "tier_a": $TIER_A_JSON,
  "tier_b": $TIER_B_JSON
}
EOF

echo ""
echo "BENCH_RECEIPT_WRITTEN: $OUT_JSON"
echo "BENCH_PASS"
