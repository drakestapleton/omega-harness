#!/bin/sh
# SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
# gate_rotor_audit.sh: Comprehensive positive + mutant + proof + om-huskd verification gate
# for Milestone 2 (EXP-AUDIT-02: W(F_4) 4-Byte DQ vs 8-Byte O(4) Matrix Rotor Audit).
# CPU-ONLY. Zero C, zero gcc, zero Python, zero lean/lake/elan, zero GPU/VFIO syscalls.
# Usage:
#   sh om/rotor_audit/tests/gate_rotor_audit.sh                 # native aarch64
#   sh om/rotor_audit/tests/gate_rotor_audit.sh --qemu-x86_64   # qemu-x86_64 parity
set -u

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
ROTOR_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
REPO_DIR="$(cd "$ROTOR_DIR/../.." && pwd)"

KERNEL_BIN="${EVIDENTIA_KERNEL_V2:-$HOME/.local/bin/evidentia_kernel_v2}"
STORE_BIN="${EVIDENTIA_STORE:-$HOME/.local/bin/evidentia_store}"
INSPECTOR_BIN="${OMEGA_INSPECTOR:-$HOME/.local/bin/omega-inspector}"
ZINGA_BIN="${ZINGA_BIN:-/home/drakestapleton/workspace/bazinga/bin/zinga}"

PROOFS_DIR="$ROTOR_DIR/proofs"
SLAB_BIN="$PROOFS_DIR/RotorAuditLaw.omev2"
EVP_FILE="$PROOFS_DIR/RotorAuditLaw.evp"
MANIFEST_FILE="$PROOFS_DIR/evid.manifest"
CORR_TSV="$PROOFS_DIR/correspondence_manifest.tsv"
TRUSTED_ROOT="1cb29f8b197bfb5c2fec046cc33e9e7d41012e5f90a72a5030c4cc50e3bfbcf5"
WRONG_ROOT="1cb29f8b197bfb5c2fec046cc33e9e7d41012e5f90a72a5030c4cc50e3bfbcf4"
IDEA_HEX="3333333333333333333333333333333333333333333333333333333333333333"
OBS_HEX="4444444444444444444444444444444444444444444444444444444444444444"

# Cross-architecture deterministic Goldilocks hashes for (C=8, L=16384)
EXPECT_GL_S4_C8="0x350c0fbd96bca2d1"
EXPECT_GL_WF4_C8="0x0eccceac0e75dc7a"
EXPECT_GL_ADV_C8="0x2a0c227e71bca3a0"

MODE="aarch64"
TARGET_LABEL="CPU_AARCH64"
RUNNER_PREFIX=""
ROTOR_BIN="$ROTOR_DIR/bin/rotor-audit"
HUSKD_BIN="$REPO_DIR/om/huskd/bin/om-huskd"
if [ "${1:-}" = "--qemu-x86_64" ]; then
  MODE="qemu-x86_64"
  TARGET_LABEL="CPU_QEMU_X86_64"
  RUNNER_PREFIX="qemu-x86_64"
  ROTOR_BIN="$ROTOR_DIR/bin/rotor-audit-x86_64"
  HUSKD_BIN="$REPO_DIR/om/huskd/bin/om-huskd-x86_64"
fi

PASS=0
FAIL=0

ok() {
  PASS=$((PASS + 1))
  printf 'PASS %s\n' "$1"
}

fail() {
  FAIL=$((FAIL + 1))
  printf 'FAIL %s: %s\n' "$1" "$2" >&2
}

check_rc() {
  name="$1"
  want="$2"
  got="$3"
  detail="${4:-}"
  if [ "$got" -eq "$want" ]; then
    ok "$name (rc=$got)"
  else
    fail "$name" "want rc=$want got rc=$got $detail"
  fi
}

check_contains() {
  name="$1"
  hay="$2"
  needle="$3"
  case "$hay" in
    *"$needle"*)
      ok "$name"
      ;;
    *)
      fail "$name" "missing '$needle' in output: $hay"
      ;;
  esac
}

run_rotor() {
  if [ -n "$RUNNER_PREFIX" ]; then
    timeout 90s "$RUNNER_PREFIX" "$ROTOR_BIN" "$@"
  else
    timeout 90s "$ROTOR_BIN" "$@"
  fi
}

run_huskd() {
  if [ -n "$RUNNER_PREFIX" ]; then
    timeout 45s "$RUNNER_PREFIX" "$HUSKD_BIN" "$@"
  else
    timeout 45s "$HUSKD_BIN" "$@"
  fi
}

flip_byte() {
  src="$1"
  dst="$2"
  off="$3"
  cur="$(od -An -tu1 -j "$off" -N 1 "$src" | tr -d ' \n\r\t')"
  nxt=$(( (cur + 1) % 256 ))
  oct="$(printf '%03o' "$nxt")"
  dd if="$src" of="$dst" bs=1 count="$off" 2>/dev/null
  printf "\\$oct" >> "$dst"
  dd if="$src" bs=1 skip=$((off + 1)) >> "$dst" 2>/dev/null
}

TMP="$(mktemp -d /tmp/rotor-audit-gate.XXXXXX)"
cleanup() {
  chmod -R u+rwX "$TMP" 2>/dev/null || true
  rm -rf "$TMP"
}
trap cleanup EXIT

echo "=== ROTOR-AUDIT GATE START mode=$MODE target=$TARGET_LABEL bin=$ROTOR_BIN ==="

# ---------------------------------------------------------------------------
# 1. Pre-flight binary, BUILD.sha256, CPU-only boundary, strict inspector
# ---------------------------------------------------------------------------
if [ -x "$ROTOR_BIN" ]; then
  ok "binary_present:$MODE"
else
  fail "binary_present:$MODE" "missing executable $ROTOR_BIN"
  echo "ROTOR_AUDIT_GATE mode=$MODE pass=$PASS fail=$FAIL"
  exit 1
fi

OUT="$(cd "$ROTOR_DIR/bin" && sha256sum -c BUILD.sha256 2>&1)"
check_rc "build_sha256_manifest" 0 "$?" "$OUT"

if grep -rn "/dev/vfio\|nvgpu\|cuda" "$ROTOR_DIR/src/" >/dev/null 2>&1; then
  fail "cpu_only_source_boundary" "found forbidden GPU/VFIO reference in om/rotor_audit/src/"
else
  ok "cpu_only_source_boundary"
fi

INSP_COUNT=0
for f in "$ROTOR_DIR"/src/*.om; do
  INSP_COUNT=$((INSP_COUNT + 1))
  out="$(timeout 30s "$INSPECTOR_BIN" scan --strict "$f" 2>&1 || true)"
  case "$out" in
    *'"verdict":"CLEAN"'*)
      ok "inspector_strict:$(basename "$f")"
      ;;
    *)
      fail "inspector_strict:$(basename "$f")" "$out"
      ;;
  esac
done
if [ "$INSP_COUNT" -eq 10 ]; then
  ok "inspector_strict_total_count=10"
else
  fail "inspector_strict_total_count" "expected 10 got $INSP_COUNT"
fi

# ---------------------------------------------------------------------------
# 2. Self-Test and Exhaustive W(F_4) Group Audit
# ---------------------------------------------------------------------------
OUT="$(run_rotor self-test 2>&1)"
check_rc "self_test_rc" 0 "$?" "$OUT"
check_contains "self_test_pass" "$OUT" "SELF_TEST_PASS target=$TARGET_LABEL"

OUT="$(run_rotor verify-group 2>&1)"
check_rc "verify_group_rc" 0 "$?" "$OUT"
check_contains "verify_group_wf4_1152" "$OUT" "wf4_order=1152 b4=384 hadamard=768"
check_contains "verify_group_hurwitz_288_fails_odd_s4" "$OUT" "hurwitz_2t=288 hurwitz_2t_odd_s4_ok=0 arm_b_odd_s4_ok=1"
check_contains "verify_group_exhaustive_cayley_1327104" "$OUT" "closure_checked=1327104 closure_bad=0 ortho_drift=0"

# ---------------------------------------------------------------------------
# 3. Deterministic Prefix-Scan Benchmark Across All 3 Corpora
# ---------------------------------------------------------------------------
# 3a. Cross-architecture deterministic parity run (C=8, L=16384 => 131,072 rotors/corpus)
BENCH_C8="$TMP/bench_c8"
mkdir -p "$BENCH_C8"
OUT_C8="$(run_rotor bench "$BENCH_C8" 8 16384 2>&1)"
check_rc "bench_c8_rc" 0 "$?" "$OUT_C8"
echo "$OUT_C8"
check_contains "bench_c8_header" "$OUT_C8" "BENCH_PASS target=$TARGET_LABEL channels=8 seq_len=16384"
check_contains "bench_c8_s4_exact_2x_and_hash" "$OUT_C8" "CORPUS=CORPUS-S4"
check_contains "bench_c8_s4_bytes_2x" "$OUT_C8" "armB_bytes=1048576 armC_bytes=2097152 bad=0 drift=0 gl_hash=$EXPECT_GL_S4_C8"
check_contains "bench_c8_wf4_bytes_2x" "$OUT_C8" "armB_bytes=1048576 armC_bytes=2097152 bad=0 drift=0 gl_hash=$EXPECT_GL_WF4_C8"
check_contains "bench_c8_adv_bytes_2x" "$OUT_C8" "armB_bytes=1048576 armC_bytes=2097152 bad=0 drift=0 gl_hash=$EXPECT_GL_ADV_C8"
check_contains "bench_c8_gb10_unmeasured_notice" "$OUT_C8" "GB10_SM121_VFIO state=UNMEASURED"

# 3b. Full default sweep (C=64, L=16384 => 1,048,576 rotors/corpus) on native aarch64
SURF_DIR="$BENCH_C8"
if [ "$MODE" = "aarch64" ]; then
  BENCH_C64="$TMP/bench_c64"
  mkdir -p "$BENCH_C64"
  OUT_C64="$(run_rotor bench "$BENCH_C64" 64 16384 2>&1)"
  check_rc "bench_c64_rc" 0 "$?" "$OUT_C64"
  echo "$OUT_C64"
  check_contains "bench_c64_header" "$OUT_C64" "BENCH_PASS target=CPU_AARCH64 channels=64 seq_len=16384"
  check_contains "bench_c64_s4_exact" "$OUT_C64" "armB_bytes=8388608 armC_bytes=16777216 bad=0 drift=0 gl_hash=0x84dc90f1870c8d28"
  check_contains "bench_c64_wf4_exact" "$OUT_C64" "armB_bytes=8388608 armC_bytes=16777216 bad=0 drift=0 gl_hash=0x0ec8a80d256bf1dc"
  check_contains "bench_c64_adv_exact" "$OUT_C64" "armB_bytes=8388608 armC_bytes=16777216 bad=0 drift=0 gl_hash=0x74670b5ea10199e9"
  SURF_DIR="$BENCH_C64"
fi

# ---------------------------------------------------------------------------
# 4. Mandatory Fail-Closed Mutants (MUT-01, MUT-02, MUT-03)
# ---------------------------------------------------------------------------
OUT="$(run_rotor mutant 1 2>&1)"
check_rc "MUT-01_mutant_1_rc" 71 "$?" "$OUT"
check_contains "MUT-01_caught_s4" "$OUT" "MUT-01_CAUGHT rc=71 corpus=CORPUS-S4"

OUT="$(run_rotor --mut-01 2>&1)"
check_rc "MUT-01_flag_alias_rc" 71 "$?" "$OUT"

OUT="$(run_rotor mutant 2 2>&1)"
check_rc "MUT-02_mutant_2_rc" 72 "$?" "$OUT"
check_contains "MUT-02_caught_s4" "$OUT" "MUT-02_CAUGHT rc=72 corpus=CORPUS-S4"

OUT="$(run_rotor --mut-02 2>&1)"
check_rc "MUT-02_flag_alias_rc" 72 "$?" "$OUT"

OUT="$(run_rotor mutant 3 2>&1)"
check_rc "MUT-03_mutant_3_rc" 73 "$?" "$OUT"
check_contains "MUT-03_caught_wf4" "$OUT" "MUT-03_CAUGHT rc=73 corpus=CORPUS-WF4"

OUT="$(run_rotor --mut-03 2>&1)"
check_rc "MUT-03_flag_alias_rc" 73 "$?" "$OUT"

# ---------------------------------------------------------------------------
# 5. Typed ROTORLS1 + ROTOR_SURFACE_V1 Companion Surface & OMLS01 Isolation
# ---------------------------------------------------------------------------
SURF_BIN="$SURF_DIR/rotor_surface.rotorls1"
SURF_JSON="$SURF_DIR/rotor_surface.json"

SURF_SIZE="$(wc -c < "$SURF_BIN" | tr -d ' ')"
if [ "$SURF_SIZE" -eq 2144 ]; then
  ok "rotorls1_exact_size_2144B"
else
  fail "rotorls1_exact_size_2144B" "expected 2144B (64 + 13*160) got $SURF_SIZE"
fi

OUT="$(run_rotor verify-surface "$SURF_BIN" 2>&1)"
check_rc "verify_surface_clean_rc" 0 "$?" "$OUT"
check_contains "verify_surface_clean_counts" "$OUT" "VERIFY_SURFACE_PASS records=13 measured=7 unmeasured=6 gb10_unmeasured=6"

JSON_TEXT="$(cat "$SURF_JSON")"
check_contains "rotor_surface_json_format" "$JSON_TEXT" '"format": "ROTOR_SURFACE_V1"'
check_contains "rotor_surface_json_binary_magic" "$JSON_TEXT" '"binary_format": "ROTORLS1"'
check_contains "rotor_surface_json_unmeasured_policy" "$JSON_TEXT" '"unmeasured_policy": "EXPLICIT_UNMEASURED_NEVER_INTERPOLATE"'
check_contains "rotor_surface_json_omls01_untouched" "$JSON_TEXT" '"omls01_neural_untouched": true'
check_contains "rotor_surface_json_gb10_explicit_unmeasured" "$JSON_TEXT" '"exec_target":"GB10_SM121_VFIO","measurement_state":"UNMEASURED","p50_us":0,"p50_ns":0,"bytes_moved":0'

# 1-byte tamper on ROTORLS1 -> rc=74
flip_byte "$SURF_BIN" "$TMP/tampered_surface.rotorls1" 100
OUT="$(run_rotor verify-surface "$TMP/tampered_surface.rotorls1" 2>&1)"
check_rc "verify_surface_1byte_tamper_rc74" 74 "$?" "$OUT"

# Fake MEASURED on unmeasured GB10_SM121_VFIO (re-signed FNV-1a!) -> rc=75
OUT="$(run_rotor neg-fake-gpu "$SURF_BIN" 2>&1)"
check_rc "verify_surface_fake_gpu_measured_rc75" 75 "$?" "$OUT"

# Confirm OMLS01 neural files in omega-loom and omega-mind4d are 100% untouched
LOOM_FILE="/home/drakestapleton/workspace/omega-loom/src/loom_landscape.om"
MIND_FILE="/home/drakestapleton/workspace/omega-mind4d/om/artisan_slab.om"
if [ -f "$LOOM_FILE" ] && [ -f "$MIND_FILE" ]; then
  LOOM_ST="$(git -C /home/drakestapleton/workspace/omega-loom status --porcelain -- src/loom_landscape.om 2>&1)"
  MIND_ST="$(git -C /home/drakestapleton/workspace/omega-mind4d status --porcelain -- om/artisan_slab.om 2>&1)"
  if [ -z "$LOOM_ST" ] && [ -z "$MIND_ST" ]; then
    ok "omls01_neural_files_git_clean"
  else
    fail "omls01_neural_files_git_clean" "loom='$LOOM_ST' mind4d='$MIND_ST'"
  fi
  if grep -q "ROTORLS1" "$LOOM_FILE" "$MIND_FILE"; then
    fail "omls01_neural_files_zero_rotorls1_leak" "found ROTORLS1 in neural OMLS01 source"
  else
    ok "omls01_neural_files_zero_rotorls1_leak"
  fi
else
  fail "omls01_neural_files_present" "missing $LOOM_FILE or $MIND_FILE"
fi

# ---------------------------------------------------------------------------
# 6. End-to-End Artisan om-huskd Integration (BRAID + CAST bound to RotorAuditLaw.omev2)
# ---------------------------------------------------------------------------
HS="$TMP/huskd_state"
HCAP="$TMP/huskd_caps"
HNR="$TMP/huskd_nr"
mkdir -p "$HCAP" "$HNR"
HSK="$TMP/huskd_root.sk"
HPK="$TMP/huskd_root.pk"

OUT="$(run_huskd keygen "$HSK" "$HPK" 2>&1)"
check_rc "huskd_keygen_rc" 0 "$?" "$OUT"

OUT="$(run_huskd init "$HS" "$HSK" "$HPK" 1048576 4096 "$ZINGA_BIN" 2>&1)"
check_rc "huskd_init_rc" 0 "$?" "$OUT"

# Slot 0: ARTISAN_COMP (adapter=1) BRAID (op=2, mn=2, mx=8, fl=1, obs=247, wit=63, ret=7, fail=82)
run_huskd make-om4c "$HCAP/braid.om4c" 247 2 2 15 0 1023 16383 1000 1000 3 7 "$TRUSTED_ROOT" >/dev/null 2>&1
check_rc "huskd_make_om4c_braid" 0 "$?"
run_huskd make-omar "$HCAP/braid.omar" 2 2 8 1 247 63 7 82 16383 "$HCAP/braid.om4c" 5000000 65536 >/dev/null 2>&1
check_rc "huskd_make_omar_braid" 0 "$?"
run_huskd make-binding "$HCAP/braid.bind" 1 0 0 1 4096 2048 1024 512 5000000 "$ROTOR_BIN" "$HCAP/braid.om4c" "$HCAP/braid.omar" "$TRUSTED_ROOT" "$HSK" >/dev/null 2>&1
check_rc "huskd_make_binding_braid" 0 "$?"

# Slot 1: ARTISAN_COMP (adapter=1) CAST (op=8, mn=1, mx=2, fl=0, obs=183, wit=47, ret=15, fail=88)
run_huskd make-om4c "$HCAP/cast.om4c" 183 2 2 15 0 1023 16383 1000 1000 3 7 "$TRUSTED_ROOT" >/dev/null 2>&1
check_rc "huskd_make_om4c_cast" 0 "$?"
run_huskd make-omar "$HCAP/cast.omar" 8 1 2 0 183 47 15 88 16383 "$HCAP/cast.om4c" 5000000 65536 >/dev/null 2>&1
check_rc "huskd_make_omar_cast" 0 "$?"
run_huskd make-binding "$HCAP/cast.bind" 1 0 0 2 4096 2048 1024 512 5000000 "$ROTOR_BIN" "$HCAP/cast.om4c" "$HCAP/cast.omar" "$TRUSTED_ROOT" "$HSK" >/dev/null 2>&1
check_rc "huskd_make_binding_cast" 0 "$?"

# Register, warm, promote, run-pass, drain BRAID slot 0
OUT="$(run_huskd register "$HS" 0 "rotor_braid" "$HCAP/braid.bind" "$ROTOR_BIN" "$HCAP/braid.om4c" "$HCAP/braid.omar" "$SLAB_BIN" "$HSK" none none "$KERNEL_BIN" 2>&1)"
check_rc "huskd_reg_rotor_braid" 0 "$?" "$OUT"
check_contains "huskd_reg_rotor_braid_archived" "$OUT" "ARCHIVED_OK"

OUT="$(run_huskd warm "$HS" 0 "$HSK" 2>&1)"
check_rc "huskd_warm_rotor_braid" 0 "$?" "$OUT"

OUT="$(run_huskd promote "$HS" 0 "$HSK" 2>&1)"
check_rc "huskd_promote_rotor_braid" 0 "$?" "$OUT"
EP_BRAID="$(printf '%s\n' "$OUT" | sed -n 's/.*epoch=\([0-9][0-9]*\).*/\1/p')"

OUT="$(run_huskd run-pass "$HS" 0 "$EP_BRAID" 3 7 "$IDEA_HEX" "$OBS_HEX" none "$HNR/braid.nr" "$HSK" 2>&1)"
check_rc "huskd_runpass_rotor_braid" 0 "$?" "$OUT"
check_contains "huskd_runpass_rotor_braid_archived" "$OUT" "ARCHIVED_OK"

# Register, warm, promote, run-pass CAST slot 1 (co-resident with BRAID slot 0, disjoint weave masks 1 & 2)
OUT="$(run_huskd register "$HS" 1 "rotor_cast" "$HCAP/cast.bind" "$ROTOR_BIN" "$HCAP/cast.om4c" "$HCAP/cast.omar" "$SLAB_BIN" "$HSK" none none "$KERNEL_BIN" 2>&1)"
check_rc "huskd_reg_rotor_cast" 0 "$?" "$OUT"
check_contains "huskd_reg_rotor_cast_archived" "$OUT" "ARCHIVED_OK"

OUT="$(run_huskd warm "$HS" 1 "$HSK" 2>&1)"
check_rc "huskd_warm_rotor_cast" 0 "$?" "$OUT"

OUT="$(run_huskd promote "$HS" 1 "$HSK" 2>&1)"
check_rc "huskd_promote_rotor_cast" 0 "$?" "$OUT"
EP_CAST="$(printf '%s\n' "$OUT" | sed -n 's/.*epoch=\([0-9][0-9]*\).*/\1/p')"

OUT="$(run_huskd run-pass "$HS" 1 "$EP_CAST" 3 7 "$IDEA_HEX" "$OBS_HEX" "$HNR/braid.nr" "$HNR/cast.nr" "$HSK" 2>&1)"
check_rc "huskd_runpass_rotor_cast" 0 "$?" "$OUT"
check_contains "huskd_runpass_rotor_cast_archived" "$OUT" "ARCHIVED_OK"

# Negative control through om-huskd: wrong proof root hex on RotorAuditLaw.omev2 -> refused rc=77 + ARCHIVED_OK
run_huskd make-om4c "$HCAP/badroot.om4c" 247 2 2 15 0 1023 16383 1000 1000 3 7 "$WRONG_ROOT" >/dev/null 2>&1
run_huskd make-omar "$HCAP/badroot.omar" 2 2 8 1 247 63 7 82 16383 "$HCAP/badroot.om4c" 5000000 65536 >/dev/null 2>&1
run_huskd make-binding "$HCAP/badroot.bind" 1 0 0 4 4096 2048 1024 512 5000000 "$ROTOR_BIN" "$HCAP/badroot.om4c" "$HCAP/badroot.omar" "$WRONG_ROOT" "$HSK" >/dev/null 2>&1
OUT="$(run_huskd register "$HS" 2 "rotor_badroot" "$HCAP/badroot.bind" "$ROTOR_BIN" "$HCAP/badroot.om4c" "$HCAP/badroot.omar" "$SLAB_BIN" "$HSK" none none "$KERNEL_BIN" 2>&1)"
check_rc "huskd_neg_wrong_root_refused" 77 "$?" "$OUT"
check_contains "huskd_neg_wrong_root_archived" "$OUT" "ARCHIVED_OK"

# Drain both slots cleanly and verify full Discovery History + Bazinga integrity
OUT="$(run_huskd drain "$HS" 0 "$EP_BRAID" cold "$HSK" 2>&1)"
check_rc "huskd_drain_rotor_braid" 0 "$?" "$OUT"
OUT="$(run_huskd drain "$HS" 1 "$EP_CAST" cold "$HSK" 2>&1)"
check_rc "huskd_drain_rotor_cast" 0 "$?" "$OUT"

OUT="$(run_huskd verify-history "$HS" 2>&1)"
check_rc "huskd_verify_history_pass" 0 "$?" "$OUT"
check_contains "huskd_verify_history_zinga_ok" "$OUT" "zinga_ok=1"

OUT="$(timeout 30s "$ZINGA_BIN" verify "$HS/zinga" 2>&1)"
check_rc "huskd_standalone_zinga_verify" 0 "$?" "$OUT"

# ---------------------------------------------------------------------------
# 7. Zero-Axiom OMEV02 Proofs, Manifest, Correspondence, Adversarial & Clean-Room PATH
# ---------------------------------------------------------------------------
OUT="$(timeout 60s "$KERNEL_BIN" --verify-v2 "$SLAB_BIN" --no-axioms --require-root "$TRUSTED_ROOT" 2>&1)"
check_rc "proof_kernel_v2_rc" 0 "$?" "$OUT"
check_contains "proof_kernel_v2_pass" "$OUT" "OMEV02_KERNEL_V2_PASS"
check_contains "proof_kernel_v2_decls_237" "$OUT" "decls=237"
check_contains "proof_kernel_v2_zero_axioms" "$OUT" "axiom_mask=0 declared_axioms=NONE"

# Wrong root & 1-byte tampered slab negative controls
OUT="$(timeout 30s "$KERNEL_BIN" --verify-v2 "$SLAB_BIN" --no-axioms --require-root "$WRONG_ROOT" 2>&1)"
check_rc "proof_kernel_v2_wrong_root_refused" 74 "$?" "$OUT"

flip_byte "$SLAB_BIN" "$TMP/tampered_slab.omev2" 300
OUT="$(timeout 30s "$KERNEL_BIN" --verify-v2 "$TMP/tampered_slab.omev2" --no-axioms --require-root "$TRUSTED_ROOT" 2>&1)"
check_rc "proof_kernel_v2_tampered_slab_refused" 74 "$?" "$OUT"

OUT="$(timeout 60s "$ZINGA_BIN" verify-proofs "$KERNEL_BIN" "$SLAB_BIN" "$TRUSTED_ROOT" 2>&1)"
check_rc "zinga_verify_proofs_rc" 0 "$?" "$OUT"
check_contains "zinga_verify_proofs_pass" "$OUT" "OMEV02_KERNEL_V2_PASS"

OUT="$(timeout 60s "$ZINGA_BIN" derive-evp-manifest rotor-audit "$PROOFS_DIR" --check "$MANIFEST_FILE" 2>&1)"
check_rc "evid_manifest_check_rc" 0 "$?" "$OUT"
check_contains "evid_manifest_check_ok" "$OUT" "ZINGA_EVP_MANIFEST_OK modules=1"

# Correspondence manifest 41/41 digest check against live evidentia_store goals
timeout 60s "$STORE_BIN" goals "$SLAB_BIN" > "$TMP/goals.out" 2>&1
check_rc "evidentia_store_goals_rc" 0 "$?"
CORR_RES="$(awk '
  FNR == NR {
    if ($1 == "goal" && NF >= 3) goal[$2] = $3;
    next;
  }
  FNR == 1 { next; }
  {
    split($0, f, "\t");
    total++;
    thm = f[4]; want = f[6];
    if (!(thm in goal)) { missing++; print "MISSING:" thm > "/dev/stderr"; }
    else if (goal[thm] != want) { mismatch++; print "MISMATCH:" thm > "/dev/stderr"; }
    else { matched++; }
  }
  END { printf "total=%d matched=%d missing=%d mismatch=%d\n", total, matched, missing, mismatch; }
' "$TMP/goals.out" "$CORR_TSV")"
case "$CORR_RES" in
  *"total=41 matched=41 missing=0 mismatch=0"*)
    ok "correspondence_manifest_41_of_41_verified"
    ;;
  *)
    fail "correspondence_manifest_41_of_41_verified" "$CORR_RES"
    ;;
esac

# 3/3 Adversarial .evp files rejected fail-closed
for adv in spoof_nat inject_axiom wrong_prop; do
  timeout 30s "$STORE_BIN" author "$PROOFS_DIR/adversarial/${adv}.evp" "$TMP/${adv}.omev2" >/dev/null 2>&1
  S_RC=$?
  if [ "$S_RC" -ne 0 ]; then
    ok "adversarial_${adv}_rejected_at_store (rc=$S_RC)"
  else
    timeout 30s "$KERNEL_BIN" --verify-v2 "$TMP/${adv}.omev2" --no-axioms >/dev/null 2>&1
    K_RC=$?
    if [ "$K_RC" -ne 0 ]; then
      ok "adversarial_${adv}_rejected_by_kernel (rc=$K_RC)"
    else
      fail "adversarial_${adv}_rejected" "kernel unexpectedly accepted ${adv}.evp"
    fi
  fi
done

# Clean-room PATH check: zero lean/lake/elan/gcc/cc/clang/python3/python on PATH
CLEAN_BIN="$TMP/cleanbin"
mkdir -p "$CLEAN_BIN"
ln -sf "$KERNEL_BIN" "$CLEAN_BIN/evidentia_kernel_v2"
ln -sf "$ZINGA_BIN" "$CLEAN_BIN/zinga"
ln -sf "$ROTOR_BIN" "$CLEAN_BIN/rotor-audit"
if [ -n "$RUNNER_PREFIX" ]; then
  ln -sf "$(command -v "$RUNNER_PREFIX")" "$CLEAN_BIN/$RUNNER_PREFIX"
fi
CR_CHECK="$(env -i PATH="$CLEAN_BIN" /bin/sh -c '
  for tool in lean lake elan gcc cc clang python3 python; do
    if command -v "$tool" >/dev/null 2>&1; then
      echo "LEAK:$tool"
      exit 1
    fi
  done
  echo "CLEAN_PATH_OK"
')"
check_contains "clean_room_path_zero_external_solvers" "$CR_CHECK" "CLEAN_PATH_OK"

if [ -n "$RUNNER_PREFIX" ]; then
  OUT="$(env -i PATH="$CLEAN_BIN" "$CLEAN_BIN/$RUNNER_PREFIX" "$CLEAN_BIN/rotor-audit" verify-surface "$SURF_BIN" 2>&1)"
else
  OUT="$(env -i PATH="$CLEAN_BIN" "$CLEAN_BIN/rotor-audit" verify-surface "$SURF_BIN" 2>&1)"
fi
check_rc "clean_room_rotor_verify_surface_rc" 0 "$?" "$OUT"

OUT="$(env -i PATH="$CLEAN_BIN" "$CLEAN_BIN/zinga" verify-proofs "$CLEAN_BIN/evidentia_kernel_v2" "$SLAB_BIN" "$TRUSTED_ROOT" 2>&1)"
check_rc "clean_room_zinga_verify_proofs_rc" 0 "$?" "$OUT"

echo "ROTOR_AUDIT_GATE mode=$MODE pass=$PASS fail=$FAIL"
if [ "$FAIL" -ne 0 ]; then
  exit 1
fi
exit 0
