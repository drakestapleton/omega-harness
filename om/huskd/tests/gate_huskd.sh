#!/bin/sh
# SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
# gate_huskd.sh: Comprehensive positive + fail-closed mutant verification gate for Milestone 3 (om-huskd).
# CPU-ONLY. Zero C, zero gcc, zero Python, zero lean/lake/elan, zero GPU/VFIO syscalls.
# Usage:
#   sh om/huskd/tests/gate_huskd.sh                      # native aarch64 (om/huskd/bin/om-huskd)
#   sh om/huskd/tests/gate_huskd.sh --qemu-x86_64        # qemu-x86_64 om/huskd/bin/om-huskd-x86_64
set -u

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
HUSKD_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
REPO_DIR="$(cd "$HUSKD_DIR/../.." && pwd)"

OMC_BIN="${OMC:-/home/drakestapleton/omega-mv/seed/out/omc}"
KERNEL_BIN="${EVIDENTIA_KERNEL_V2:-$HOME/.local/bin/evidentia_kernel_v2}"
STORE_BIN="${EVIDENTIA_STORE:-$HOME/.local/bin/evidentia_store}"
INSPECTOR_BIN="${OMEGA_INSPECTOR:-$HOME/.local/bin/omega-inspector}"
ZINGA_BIN="${ZINGA_BIN:-/home/drakestapleton/workspace/bazinga/bin/zinga}"

PROOFS_DIR="$HUSKD_DIR/proofs"
SLAB_BIN="$PROOFS_DIR/HuskdProtocolLaw.omev2"
EVP_FILE="$PROOFS_DIR/HuskdProtocolLaw.evp"
MANIFEST_FILE="$PROOFS_DIR/evid.manifest"
CORR_TSV="$PROOFS_DIR/correspondence_manifest.tsv"
TRUSTED_ROOT="9d11a86658888383d1548c696646ee392fed6ae0175ace09d22c1031facc2bf1"
WRONG_ROOT="9d11a86658888383d1548c696646ee392fed6ae0175ace09d22c1031facc2bf0"
ZERO_ROOT="0000000000000000000000000000000000000000000000000000000000000000"
IDEA_HEX="1111111111111111111111111111111111111111111111111111111111111111"
OBS_HEX="2222222222222222222222222222222222222222222222222222222222222222"

MODE="aarch64"
RUNNER_PREFIX=""
HUSKD_BIN="$HUSKD_DIR/bin/om-huskd"
if [ "${1:-}" = "--qemu-x86_64" ]; then
  MODE="qemu-x86_64"
  RUNNER_PREFIX="qemu-x86_64"
  HUSKD_BIN="$HUSKD_DIR/bin/om-huskd-x86_64"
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

check_not_contains() {
  name="$1"
  hay="$2"
  needle="$3"
  case "$hay" in
    *"$needle"*)
      fail "$name" "unexpected '$needle' found in output: $hay"
      ;;
    *)
      ok "$name"
      ;;
  esac
}

run_huskd() {
  if [ -n "$RUNNER_PREFIX" ]; then
    timeout 30s "$RUNNER_PREFIX" "$HUSKD_BIN" "$@"
  else
    timeout 30s "$HUSKD_BIN" "$@"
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

hist_count() {
  ls -1 "$1/history"/*.omdh 2>/dev/null | wc -l | tr -d ' '
}

TMP="$(mktemp -d /tmp/huskd-gate.XXXXXX)"
cleanup() {
  chmod -R u+rwX "$TMP" 2>/dev/null || true
  rm -rf "$TMP"
}
trap cleanup EXIT

echo "=== OM-HUSKD GATE START mode=$MODE bin=$HUSKD_BIN ==="

# ---------------------------------------------------------------------------
# 1. Pre-flight binary, static inspector, CPU-only boundary, and self-test
# ---------------------------------------------------------------------------
if [ -x "$HUSKD_BIN" ]; then
  ok "binary_present:$MODE"
else
  fail "binary_present:$MODE" "missing executable $HUSKD_BIN"
  echo "HUSKD_GATE mode=$MODE pass=$PASS fail=$FAIL"
  exit 1
fi

# Verify zero VFIO/GPU syscall strings in om/huskd/src/
if grep -rn "/dev/vfio\|nvgpu\|cuda" "$HUSKD_DIR/src/" >/dev/null 2>&1; then
  fail "cpu_only_source_boundary" "found forbidden GPU/VFIO reference in om/huskd/src/"
else
  ok "cpu_only_source_boundary"
fi

# Run omega-inspector scan --strict on all .om files in om/huskd/src/
INSP_COUNT=0
for f in "$HUSKD_DIR"/src/*.om "$HUSKD_DIR"/src/crypto/*.om; do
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
if [ "$INSP_COUNT" -ge 14 ]; then
  ok "inspector_strict_total_count=$INSP_COUNT"
else
  fail "inspector_strict_total_count" "expected >=14 got $INSP_COUNT"
fi

# Built-in 12/12 self-test
OUT="$(run_huskd self-test 2>&1)"
RC=$?
check_rc "self_test_rc" 0 "$RC" "$OUT"
check_contains "self_test_12_of_12" "$OUT" "HUSKD_SELFTEST_PASS checks=12"

# ---------------------------------------------------------------------------
# 2. Proof, Manifest, Correspondence, Adversarial & Clean-Room PATH Checks
# ---------------------------------------------------------------------------
OUT="$(timeout 60s "$KERNEL_BIN" --verify-v2 "$SLAB_BIN" --no-axioms --require-root "$TRUSTED_ROOT" 2>&1)"
RC=$?
check_rc "proof_kernel_v2_rc" 0 "$RC" "$OUT"
check_contains "proof_kernel_v2_pass" "$OUT" "OMEV02_KERNEL_V2_PASS"
check_contains "proof_kernel_v2_zero_axioms" "$OUT" "axiom_mask=0 declared_axioms=NONE"

OUT="$(timeout 60s "$ZINGA_BIN" verify-proofs "$KERNEL_BIN" "$SLAB_BIN" "$TRUSTED_ROOT" 2>&1)"
RC=$?
check_rc "zinga_verify_proofs_rc" 0 "$RC" "$OUT"
check_contains "zinga_verify_proofs_pass" "$OUT" "OMEV02_KERNEL_V2_PASS"

OUT="$(timeout 60s "$ZINGA_BIN" derive-evp-manifest om-huskd "$PROOFS_DIR" --check "$MANIFEST_FILE" 2>&1)"
RC=$?
check_rc "evid_manifest_check_rc" 0 "$RC" "$OUT"
check_contains "evid_manifest_check_ok" "$OUT" "ZINGA_EVP_MANIFEST_OK modules=1"

# Verify correspondence_manifest.tsv digests against live evidentia_store goals (zero Python!)
timeout 60s "$STORE_BIN" goals "$SLAB_BIN" > "$TMP/goals.out" 2>&1
RC=$?
check_rc "evidentia_store_goals_rc" 0 "$RC"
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
  *"total=59 matched=59 missing=0 mismatch=0"*)
    ok "correspondence_manifest_59_of_59_verified"
    ;;
  *)
    fail "correspondence_manifest_59_of_59_verified" "$CORR_RES"
    ;;
esac

# Adversarial .evp files must be rejected fail-closed
# 2a. spoof_nat.evp
timeout 30s "$STORE_BIN" author "$PROOFS_DIR/adversarial/spoof_nat.evp" "$TMP/spoof_nat.omev2" >/dev/null 2>&1
S_RC=$?
if [ "$S_RC" -ne 0 ]; then
  ok "adversarial_spoof_nat_rejected_at_store (rc=$S_RC)"
else
  timeout 30s "$KERNEL_BIN" --verify-v2 "$TMP/spoof_nat.omev2" --no-axioms >/dev/null 2>&1
  K_RC=$?
  if [ "$K_RC" -ne 0 ]; then
    ok "adversarial_spoof_nat_rejected_by_kernel (rc=$K_RC)"
  else
    fail "adversarial_spoof_nat_rejected" "kernel unexpectedly accepted spoof_nat.evp"
  fi
fi

# 2b. inject_axiom.evp
timeout 30s "$STORE_BIN" author "$PROOFS_DIR/adversarial/inject_axiom.evp" "$TMP/inject_axiom.omev2" >/dev/null 2>&1
S_RC=$?
if [ "$S_RC" -ne 0 ]; then
  ok "adversarial_inject_axiom_rejected_at_store (rc=$S_RC)"
else
  timeout 30s "$KERNEL_BIN" --verify-v2 "$TMP/inject_axiom.omev2" --no-axioms >/dev/null 2>&1
  K_RC=$?
  if [ "$K_RC" -ne 0 ]; then
    ok "adversarial_inject_axiom_rejected_by_kernel (rc=$K_RC)"
  else
    fail "adversarial_inject_axiom_rejected" "kernel unexpectedly accepted inject_axiom.evp"
  fi
fi

# 2c. wrong_prop.evp
timeout 30s "$STORE_BIN" author "$PROOFS_DIR/adversarial/wrong_prop.evp" "$TMP/wrong_prop.omev2" >/dev/null 2>&1
S_RC=$?
if [ "$S_RC" -ne 0 ]; then
  ok "adversarial_wrong_prop_rejected_at_store (rc=$S_RC)"
else
  timeout 30s "$KERNEL_BIN" --verify-v2 "$TMP/wrong_prop.omev2" --no-axioms >/dev/null 2>&1
  K_RC=$?
  if [ "$K_RC" -ne 0 ]; then
    ok "adversarial_wrong_prop_rejected_by_kernel (rc=$K_RC)"
  else
    fail "adversarial_wrong_prop_rejected" "kernel unexpectedly accepted wrong_prop.evp"
  fi
fi

# Clean-room PATH check: zero lean/lake/elan/python/gcc on PATH
CLEAN_BIN="$TMP/cleanbin"
mkdir -p "$CLEAN_BIN"
ln -sf "$KERNEL_BIN" "$CLEAN_BIN/evidentia_kernel_v2"
ln -sf "$ZINGA_BIN" "$CLEAN_BIN/zinga"
ln -sf "$HUSKD_BIN" "$CLEAN_BIN/om-huskd"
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
  OUT="$(env -i PATH="$CLEAN_BIN" "$CLEAN_BIN/$RUNNER_PREFIX" "$CLEAN_BIN/om-huskd" self-test 2>&1)"
else
  OUT="$(env -i PATH="$CLEAN_BIN" "$CLEAN_BIN/om-huskd" self-test 2>&1)"
fi
RC=$?
check_rc "clean_room_huskd_selftest_rc" 0 "$RC" "$OUT"
OUT="$(env -i PATH="$CLEAN_BIN" "$CLEAN_BIN/zinga" verify-proofs "$CLEAN_BIN/evidentia_kernel_v2" "$SLAB_BIN" "$TRUSTED_ROOT" 2>&1)"
RC=$?
check_rc "clean_room_zinga_verify_proofs_rc" 0 "$RC" "$OUT"

# ---------------------------------------------------------------------------
# 3. Positive Lifecycle across ALL 5 Adapter Kinds + Bridged OMEV01->OMEV02
#    + Neuralese Handoff + LRU Eviction + Quarantine + Durable Discovery History
# ---------------------------------------------------------------------------
ST="$TMP/state_main"
ART="$TMP/artifacts"
CAP="$TMP/caps"
NR="$TMP/nr"
mkdir -p "$ART" "$CAP" "$NR"

SK="$TMP/root.sk"
PK="$TMP/root.pk"
OUT="$(run_huskd keygen "$SK" "$PK" 2>&1)"
RC=$?
check_rc "pos_keygen_rc" 0 "$RC" "$OUT"
check_contains "pos_keygen_ok" "$OUT" "HUSKD_KEYGEN_OK"

OUT="$(run_huskd init "$ST" "$SK" "$PK" 1048576 4096 "$ZINGA_BIN" 2>&1)"
RC=$?
check_rc "pos_init_rc" 0 "$RC" "$OUT"
check_contains "pos_init_ok" "$OUT" "HUSKD_INIT_OK"

# Compile tiny pure-OM-2 native worker for Adapter 4 (NATIVE_OM) with pinned omc (zero C/Python)
printf 'om2\nfn main to int\n  ret 0\nend\n' | timeout 30s "$OMC_BIN" > "$ART/native_worker_om"
chmod +x "$ART/native_worker_om"
if "$ART/native_worker_om"; then
  ok "pos_native_om_worker_compiled_and_runs"
else
  fail "pos_native_om_worker_compiled_and_runs" "native .om worker failed"
fi

# Create deterministic artifacts for the other 4 adapter kinds + synthetic OMEV01 fixture
printf 'ARTISAN_COMP_FORGE_CAST_BRAID_WEAVE_V1\n' > "$ART/artisan_comp.bin"
printf 'NEURAL_MECH_CPU_15.8M_GB10_156M_CONTRACT_V1\n' > "$ART/neural_mech.bin"
printf 'BOUNDED_INFER_Q36_35B_OLLM_WRAPPER_V1\n' > "$ART/bounded_infer.bin"
printf 'NEURALESE_TRANSPORT_PASS_HANDOFF_V1\n' > "$ART/neuralese_pass.bin"
printf 'OMEV01\0\0ARTISAN_A10_LEGACY_PROOF_PAYLOAD_V1\n' > "$CAP/legacy_a10.omev1"

# Create signed OMEV01 -> OMEV02 bridge attestation for Adapter 2
OUT="$(run_huskd make-bridge "$CAP/bridge_a10.brg" "$CAP/legacy_a10.omev1" "$TRUSTED_ROOT" "$SK" 2>&1)"
RC=$?
check_rc "pos_make_bridge_rc" 0 "$RC" "$OUT"

# Helper to build OM4C + OMAR + HUSKBD1 for a slot
build_valid_bundle() {
  tag="$1"; adapter="$2"; pmode="$3"; excl="$4"; wmask="$5"
  slab_b="$6"; kv_b="$7"; scr_b="$8"; nr_b="$9"
  op="${10}"; mn="${11}"; mx="${12}"; fl="${13}"; obs="${14}"; wit="${15}"; retm="${16}"; fcode="${17}"
  art_f="${18}"

  run_huskd make-om4c "$CAP/${tag}.om4c" "$obs" 2 2 15 0 1023 16383 1000 1000 3 7 "$TRUSTED_ROOT" >/dev/null 2>&1
  if [ $? -ne 0 ]; then fail "make_om4c_$tag" "failed"; return 1; fi
  run_huskd make-omar "$CAP/${tag}.omar" "$op" "$mn" "$mx" "$fl" "$obs" "$wit" "$retm" "$fcode" 16383 "$CAP/${tag}.om4c" 5000000 65536 >/dev/null 2>&1
  if [ $? -ne 0 ]; then fail "make_omar_$tag" "failed"; return 1; fi
  run_huskd make-binding "$CAP/${tag}.bind" "$adapter" "$pmode" "$excl" "$wmask" "$slab_b" "$kv_b" "$scr_b" "$nr_b" 5000000 "$art_f" "$CAP/${tag}.om4c" "$CAP/${tag}.omar" "$TRUSTED_ROOT" "$SK" >/dev/null 2>&1
  if [ $? -ne 0 ]; then fail "make_binding_$tag" "failed"; return 1; fi
  ok "bundle_built_$tag"
}

# All 5 adapter kinds (using exact canonical artisan-ops.tsv masks)
# Slot 0: Adapter 1 ARTISAN_COMP (WEAVE op=1, obs=183, wit=63, ret=7, fail=81, OMEV02_NATIVE)
build_valid_bundle s0 1 0 0 1 4096 2048 1024 512 1 2 8 0 183 63 7 81 "$ART/artisan_comp.bin"
# Slot 1: Adapter 2 NEURAL_MECH (FORGE op=5, obs=245, wit=47, ret=15, fail=85, OMEV01_BRIDGED!)
build_valid_bundle s1 2 1 0 2 4096 2048 1024 512 5 1 2 0 245 47 15 85 "$ART/neural_mech.bin"
# Slot 2: Adapter 3 BOUNDED_INFER (CAST op=8, obs=183, wit=47, ret=15, fail=88, OMEV02_NATIVE)
build_valid_bundle s2 3 0 0 4 4096 2048 1024 512 8 1 2 0 183 47 15 88 "$ART/bounded_infer.bin"
# Slot 3: Adapter 4 NATIVE_OM (BRAID op=2, obs=247, wit=63, ret=7, fail=82, OMEV02_NATIVE)
build_valid_bundle s3 4 0 0 8 4096 2048 1024 512 2 2 8 1 247 63 7 82 "$ART/native_worker_om"
# Slot 4: Adapter 5 NEURALESE (DARN op=11, obs=255, wit=63, ret=15, fail=91, OMEV02_NATIVE)
build_valid_bundle s4 5 0 0 16 4096 2048 1024 512 11 2 3 3 255 63 15 91 "$ART/neuralese_pass.bin"

# Register all 5 slots (including bridged OMEV01->OMEV02 on slot 1!)
OUT="$(run_huskd register "$ST" 0 "artisan_weave" "$CAP/s0.bind" "$ART/artisan_comp.bin" "$CAP/s0.om4c" "$CAP/s0.omar" "$SLAB_BIN" "$SK" none none "$KERNEL_BIN" 2>&1)"
check_rc "pos_reg_slot0_artisan_comp" 0 "$?" "$OUT"
check_contains "pos_reg_slot0_archived" "$OUT" "ARCHIVED_OK"

OUT="$(run_huskd register "$ST" 1 "neural_cpu15m" "$CAP/s1.bind" "$ART/neural_mech.bin" "$CAP/s1.om4c" "$CAP/s1.omar" "$SLAB_BIN" "$SK" "$CAP/bridge_a10.brg" "$CAP/legacy_a10.omev1" "$KERNEL_BIN" 2>&1)"
check_rc "pos_reg_slot1_neural_bridged_omev01" 0 "$?" "$OUT"
check_contains "pos_reg_slot1_archived" "$OUT" "ARCHIVED_OK"

OUT="$(run_huskd register "$ST" 2 "bounded_q36" "$CAP/s2.bind" "$ART/bounded_infer.bin" "$CAP/s2.om4c" "$CAP/s2.omar" "$SLAB_BIN" "$SK" none none "$KERNEL_BIN" 2>&1)"
check_rc "pos_reg_slot2_bounded_infer" 0 "$?" "$OUT"
check_contains "pos_reg_slot2_archived" "$OUT" "ARCHIVED_OK"

OUT="$(run_huskd register "$ST" 3 "native_om_worker" "$CAP/s3.bind" "$ART/native_worker_om" "$CAP/s3.om4c" "$CAP/s3.omar" "$SLAB_BIN" "$SK" none none "$KERNEL_BIN" 2>&1)"
check_rc "pos_reg_slot3_native_om" 0 "$?" "$OUT"
check_contains "pos_reg_slot3_archived" "$OUT" "ARCHIVED_OK"

OUT="$(run_huskd register "$ST" 4 "neuralese_handoff" "$CAP/s4.bind" "$ART/neuralese_pass.bin" "$CAP/s4.om4c" "$CAP/s4.omar" "$SLAB_BIN" "$SK" none none "$KERNEL_BIN" 2>&1)"
check_rc "pos_reg_slot4_neuralese" 0 "$?" "$OUT"
check_contains "pos_reg_slot4_archived" "$OUT" "ARCHIVED_OK"

# Full COLD -> WARM -> HOT -> run-pass (co-resident disjoint WEAVE masks 1|2|4|8|16 = 0x1f!)
for s in 0 1 2 3 4; do
  OUT="$(run_huskd warm "$ST" "$s" "$SK" 2>&1)"
  check_rc "pos_warm_slot$s" 0 "$?" "$OUT"
  OUT="$(run_huskd promote "$ST" "$s" "$SK" 2>&1)"
  check_rc "pos_promote_slot$s" 0 "$?" "$OUT"
  ep="$(printf '%s\n' "$OUT" | sed -n 's/.*epoch=\([0-9][0-9]*\).*/\1/p')"
  eval "EP_$s=$ep"
done

# Verify co-resident active_weave_mask == 0x1f (31) and 5 HOT slots in status
OUT="$(run_huskd status "$ST" 2>&1)"
check_rc "pos_status_all5_hot" 0 "$?" "$OUT"
check_contains "pos_status_weave_mask_1f" "$OUT" "weave_mask=0x000000000000001f"
check_contains "pos_status_hot_5" "$OUT" "hot=5"

# Run passes on adapters 1..4 (each emitting HUSKNR1 packet), then adapter 5 consuming adapter 4's HUSKNR1!
OUT="$(run_huskd run-pass "$ST" 0 "$EP_0" 3 7 "$IDEA_HEX" "$OBS_HEX" none "$NR/p0.nr" "$SK" 2>&1)"
check_rc "pos_runpass_ad1_artisan" 0 "$?" "$OUT"
check_contains "pos_runpass_ad1_archived" "$OUT" "ARCHIVED_OK"

OUT="$(run_huskd run-pass "$ST" 1 "$EP_1" 3 7 "$IDEA_HEX" "$OBS_HEX" "$NR/p0.nr" "$NR/p1.nr" "$SK" 2>&1)"
check_rc "pos_runpass_ad2_neural_chained" 0 "$?" "$OUT"
check_contains "pos_runpass_ad2_archived" "$OUT" "ARCHIVED_OK"

OUT="$(run_huskd run-pass "$ST" 2 "$EP_2" 3 7 "$IDEA_HEX" "$OBS_HEX" "$NR/p1.nr" "$NR/p2.nr" "$SK" 2>&1)"
check_rc "pos_runpass_ad3_bounded_infer" 0 "$?" "$OUT"
check_contains "pos_runpass_ad3_archived" "$OUT" "ARCHIVED_OK"

OUT="$(run_huskd run-pass "$ST" 3 "$EP_3" 3 7 "$IDEA_HEX" "$OBS_HEX" "$NR/p2.nr" "$NR/p3.nr" "$SK" 2>&1)"
check_rc "pos_runpass_ad4_native_om_exec" 0 "$?" "$OUT"
check_contains "pos_runpass_ad4_archived" "$OUT" "ARCHIVED_OK"

OUT="$(run_huskd run-pass "$ST" 4 "$EP_4" 3 7 "$IDEA_HEX" "$OBS_HEX" "$NR/p3.nr" "$NR/p4.nr" "$SK" 2>&1)"
check_rc "pos_runpass_ad5_neuralese_handoff" 0 "$?" "$OUT"
check_contains "pos_runpass_ad5_archived" "$OUT" "ARCHIVED_OK"

# Negative control on Neuralese adapter: missing nr_in or tampered nr_in -> rc=84
OUT="$(run_huskd run-pass "$ST" 4 "$EP_4" 3 7 "$IDEA_HEX" "$OBS_HEX" none "$NR/p4_bad.nr" "$SK" 2>&1)"
check_rc "neg_neuralese_missing_input" 84 "$?" "$OUT"
check_contains "neg_neuralese_missing_archived" "$OUT" "ARCHIVED_OK"

flip_byte "$NR/p3.nr" "$NR/p3_tampered.nr" 24
OUT="$(run_huskd run-pass "$ST" 4 "$EP_4" 3 7 "$IDEA_HEX" "$OBS_HEX" "$NR/p3_tampered.nr" "$NR/p4_bad2.nr" "$SK" 2>&1)"
check_rc "neg_neuralese_tampered_input" 84 "$?" "$OUT"
check_contains "neg_neuralese_tampered_archived" "$OUT" "ARCHIVED_OK"

# Drain slot 0 -> WARM, then re-promote and drain -> COLD; drain slots 1..4 -> COLD
OUT="$(run_huskd drain "$ST" 0 "$EP_0" warm "$SK" 2>&1)"
check_rc "pos_drain_slot0_to_warm" 0 "$?" "$OUT"
check_contains "pos_drain_slot0_target_warm" "$OUT" "target=WARM"
check_contains "pos_drain_slot0_canary_4096" "$OUT" "canary_zeroized=4096B"

OUT="$(run_huskd promote "$ST" 0 "$SK" 2>&1)"
check_rc "pos_repromote_slot0" 0 "$?" "$OUT"
EP_0B="$(printf '%s\n' "$OUT" | sed -n 's/.*epoch=\([0-9][0-9]*\).*/\1/p')"

OUT="$(run_huskd drain "$ST" 0 "$EP_0B" cold "$SK" 2>&1)"
check_rc "pos_drain_slot0_to_cold" 0 "$?" "$OUT"
check_contains "pos_drain_slot0_target_cold" "$OUT" "target=COLD"
check_contains "pos_drain_slot0_cold_canary_4096" "$OUT" "canary_zeroized=4096B"

for s in 1 2 3 4; do
  eval "ep=\$EP_$s"
  OUT="$(run_huskd drain "$ST" "$s" "$ep" cold "$SK" 2>&1)"
  check_rc "pos_drain_slot${s}_to_cold" 0 "$?" "$OUT"
done

# Verify committed_bytes returned to 0
OUT="$(run_huskd status "$ST" 2>&1)"
check_contains "pos_committed_zero_after_drain" "$OUT" "committed=0"

# Deterministic bounded LRU eviction under tight policy cap:
# Slot 0 WARM (4096, oldest tick), Slot 1 WARM (4096, newer tick), Slot 2 HOT (7680). Total = 15872.
# Policy cap = 20000 -> free = 4128. Evict need=10000 -> must evict WARM slot 0 first, then WARM slot 1, leaving slot 2 HOT!
OUT="$(run_huskd set-config "$ST" 20000 4096 0 2>&1)"
check_rc "pos_lru_set_config" 0 "$?" "$OUT"
run_huskd warm "$ST" 0 "$SK" >/dev/null 2>&1
run_huskd warm "$ST" 1 "$SK" >/dev/null 2>&1
run_huskd promote "$ST" 2 "$SK" >/dev/null 2>&1
OUT="$(run_huskd evict "$ST" 10000 "$SK" 2>&1)"
check_rc "pos_lru_evict_warm_first" 0 "$?" "$OUT"
check_contains "pos_lru_evict_steps_2_evicted_2" "$OUT" "steps=2 evicted=2"
OUT="$(run_huskd status "$ST" 2>&1)"
check_contains "pos_lru_slot0_cold" "$OUT" "slot=0 state=COLD"
check_contains "pos_lru_slot1_cold" "$OUT" "slot=1 state=COLD"
check_contains "pos_lru_slot2_still_hot" "$OUT" "slot=2 state=HOT"

# Now evict need=16000 -> must evict HOT slot 2 via DRAIN -> COLD (2 steps, 1 evicted)
OUT="$(run_huskd evict "$ST" 16000 "$SK" 2>&1)"
check_rc "pos_lru_evict_hot_next" 0 "$?" "$OUT"
check_contains "pos_lru_evict_hot_steps_2_evicted_1" "$OUT" "steps=2 evicted=1 committed=0"

# Quarantine test (from HOT -> fenced teardown -> QUARANTINE + ARCHIVED_OK)
OUT="$(run_huskd set-config "$ST" 1048576 4096 0 2>&1)"
check_rc "pos_restore_cap" 0 "$?" "$OUT"
run_huskd promote "$ST" 4 "$SK" >/dev/null 2>&1
OUT="$(run_huskd quarantine "$ST" 4 "$SK" 2>&1)"
check_rc "pos_quarantine_from_hot" 0 "$?" "$OUT"
check_contains "pos_quarantine_archived" "$OUT" "ARCHIVED_OK"
OUT="$(run_huskd status "$ST" 2>&1)"
check_contains "pos_slot4_quarantine" "$OUT" "slot=4 state=QUARANTINE"

# ---------------------------------------------------------------------------
# 4. Mandatory Fail-Closed Mutants (MUT-H01 .. MUT-H07)
# ---------------------------------------------------------------------------
STM="$TMP/state_mut"
OUT="$(run_huskd init "$STM" "$SK" "$PK" 8192 4096 "$ZINGA_BIN" 2>&1)"
check_rc "mut_init_rc" 0 "$?" "$OUT"

# Register healthy baseline slot 0 (slab=4096, kv=1024, scr=512, nr=512, hot=6144, excl=0, weave=1)
build_valid_bundle m0 1 0 0 1 4096 1024 512 512 1 2 8 0 183 63 7 81 "$ART/artisan_comp.bin"
OUT="$(run_huskd register "$STM" 0 "healthy0" "$CAP/m0.bind" "$ART/artisan_comp.bin" "$CAP/m0.om4c" "$CAP/m0.omar" "$SLAB_BIN" "$SK" none none "$KERNEL_BIN" 2>&1)"
check_rc "mut_reg_healthy0" 0 "$?" "$OUT"

# === MUT-H01: 1-byte weight/executable swap after signing authenticated binding ===
# H01a: 1-byte swap AFTER make-binding, BEFORE register -> refused rc=75 + durable early-admission refusal!
cp "$ART/neural_mech.bin" "$ART/h01_swap.bin"
build_valid_bundle h01a 2 0 0 2 4096 1024 512 512 5 1 2 0 245 47 15 85 "$ART/h01_swap.bin"
flip_byte "$ART/h01_swap.bin" "$ART/h01_swap_mut.bin" 5
mv -f "$ART/h01_swap_mut.bin" "$ART/h01_swap.bin"
H_BEFORE="$(hist_count "$STM")"
OUT="$(run_huskd register "$STM" 1 "h01a" "$CAP/h01a.bind" "$ART/h01_swap.bin" "$CAP/h01a.om4c" "$CAP/h01a.omar" "$SLAB_BIN" "$SK" none none "$KERNEL_BIN" 2>&1)"
check_rc "MUT-H01a_register_1byte_artifact_swap" 75 "$?" "$OUT"
check_contains "MUT-H01a_early_refusal_archived" "$OUT" "ARCHIVED_OK"
H_AFTER="$(hist_count "$STM")"
if [ "$H_AFTER" -eq $((H_BEFORE + 1)) ]; then
  ok "MUT-H01a_history_persisted_count_plus_1"
else
  fail "MUT-H01a_history_persisted_count_plus_1" "before=$H_BEFORE after=$H_AFTER"
fi

# H01b: 1-byte swap AFTER register, BEFORE warm/mmap -> refused rc=75 before mmap + ARCHIVED_OK!
cp "$ART/neural_mech.bin" "$ART/h01b_disk.bin"
build_valid_bundle h01b 2 0 0 2 2048 1024 512 512 5 1 2 0 245 47 15 85 "$ART/h01b_disk.bin"
OUT="$(run_huskd register "$STM" 1 "h01b" "$CAP/h01b.bind" "$ART/h01b_disk.bin" "$CAP/h01b.om4c" "$CAP/h01b.omar" "$SLAB_BIN" "$SK" none none "$KERNEL_BIN" 2>&1)"
check_rc "MUT-H01b_register_clean" 0 "$?" "$OUT"
flip_byte "$ART/h01b_disk.bin" "$ART/h01b_disk_mut.bin" 0
mv -f "$ART/h01b_disk_mut.bin" "$ART/h01b_disk.bin"
OUT="$(run_huskd warm "$STM" 1 "$SK" 2>&1)"
check_rc "MUT-H01b_warm_refused_before_mmap" 75 "$?" "$OUT"
check_contains "MUT-H01b_warm_refusal_archived" "$OUT" "ARCHIVED_OK"

# H01c: 1-byte tampered Ed25519 signature in HUSKBD1 -> refused rc=75 + ARCHIVED_OK
flip_byte "$CAP/m0.bind" "$CAP/h01c_badsig.bind" 260
OUT="$(run_huskd register "$STM" 2 "h01c" "$CAP/h01c_badsig.bind" "$ART/artisan_comp.bin" "$CAP/m0.om4c" "$CAP/m0.omar" "$SLAB_BIN" "$SK" none none "$KERNEL_BIN" 2>&1)"
check_rc "MUT-H01c_tampered_binding_sig" 75 "$?" "$OUT"
check_contains "MUT-H01c_archived" "$OUT" "ARCHIVED_OK"

# === MUT-H02: Opcode-specific mask under-enforcement, aggregate-only retention, self_cert=1 ===
# H02a: DARN (op=11) with obs=0xb1 (177) instead of 0xff (255) -> rc=72
build_valid_bundle h02_darn 1 0 0 4 2048 1024 512 512 11 2 3 3 177 63 15 91 "$ART/artisan_comp.bin"
OUT="$(run_huskd register "$STM" 2 "h02_darn" "$CAP/h02_darn.bind" "$ART/artisan_comp.bin" "$CAP/h02_darn.om4c" "$CAP/h02_darn.omar" "$SLAB_BIN" "$SK" none none "$KERNEL_BIN" 2>&1)"
check_rc "MUT-H02a_DARN_obs_0xb1_refused" 72 "$?" "$OUT"
check_contains "MUT-H02a_archived" "$OUT" "ARCHIVED_OK"

# H02b: WEAVE (op=1) with obs=0xb1 (177) instead of 0xb7 (183) -> rc=72
build_valid_bundle h02_weave 1 0 0 4 2048 1024 512 512 1 2 8 0 177 63 7 81 "$ART/artisan_comp.bin"
OUT="$(run_huskd register "$STM" 2 "h02_weave" "$CAP/h02_weave.bind" "$ART/artisan_comp.bin" "$CAP/h02_weave.om4c" "$CAP/h02_weave.omar" "$SLAB_BIN" "$SK" none none "$KERNEL_BIN" 2>&1)"
check_rc "MUT-H02b_WEAVE_obs_0xb1_refused" 72 "$?" "$OUT"
check_contains "MUT-H02b_archived" "$OUT" "ARCHIVED_OK"

# H02c: BRAID (op=2) with obs=0xb7 (183) instead of 0xf7 (247) -> rc=72
build_valid_bundle h02_braid 1 0 0 4 2048 1024 512 512 2 2 8 1 183 63 7 82 "$ART/artisan_comp.bin"
OUT="$(run_huskd register "$STM" 2 "h02_braid" "$CAP/h02_braid.bind" "$ART/artisan_comp.bin" "$CAP/h02_braid.om4c" "$CAP/h02_braid.omar" "$SLAB_BIN" "$SK" none none "$KERNEL_BIN" 2>&1)"
check_rc "MUT-H02c_BRAID_obs_0xb7_refused" 72 "$?" "$OUT"

# H02d: Aggregate-only retention 0x01 (missing INDIVIDUAL 0x02) -> rc=72
build_valid_bundle h02_agg 1 0 0 4 2048 1024 512 512 1 2 8 0 183 63 1 81 "$ART/artisan_comp.bin"
OUT="$(run_huskd register "$STM" 2 "h02_agg" "$CAP/h02_agg.bind" "$ART/artisan_comp.bin" "$CAP/h02_agg.om4c" "$CAP/h02_agg.omar" "$SLAB_BIN" "$SK" none none "$KERNEL_BIN" 2>&1)"
check_rc "MUT-H02d_aggregate_only_retention_0x01" 72 "$?" "$OUT"
check_contains "MUT-H02d_archived" "$OUT" "ARCHIVED_OK"

# H02e: self_cert=1 in OM4C01 -> rc=76
run_huskd make-om4c "$CAP/h02_sc.om4c" 255 2 2 15 1 1023 16383 1000 1000 3 7 "$TRUSTED_ROOT" >/dev/null 2>&1
run_huskd make-omar "$CAP/h02_sc.omar" 11 2 3 3 255 63 15 91 16383 "$CAP/h02_sc.om4c" 5000000 65536 >/dev/null 2>&1
run_huskd make-binding "$CAP/h02_sc.bind" 1 0 0 4 2048 1024 512 512 5000000 "$ART/artisan_comp.bin" "$CAP/h02_sc.om4c" "$CAP/h02_sc.omar" "$TRUSTED_ROOT" "$SK" >/dev/null 2>&1
OUT="$(run_huskd register "$STM" 2 "h02_sc" "$CAP/h02_sc.bind" "$ART/artisan_comp.bin" "$CAP/h02_sc.om4c" "$CAP/h02_sc.omar" "$SLAB_BIN" "$SK" none none "$KERNEL_BIN" 2>&1)"
check_rc "MUT-H02e_self_cert_1_refused" 76 "$?" "$OUT"
check_contains "MUT-H02e_archived" "$OUT" "ARCHIVED_OK"

# H02f: Out-of-range opcode 14 -> rc=71
build_valid_bundle h02_op14 1 0 0 4 2048 1024 512 512 14 1 2 0 255 63 15 94 "$ART/artisan_comp.bin"
OUT="$(run_huskd register "$STM" 2 "h02_op14" "$CAP/h02_op14.bind" "$ART/artisan_comp.bin" "$CAP/h02_op14.om4c" "$CAP/h02_op14.omar" "$SLAB_BIN" "$SK" none none "$KERNEL_BIN" 2>&1)"
check_rc "MUT-H02f_out_of_range_opcode_14" 71 "$?" "$OUT"

# H02g: Out-of-domain claim (claimed_hi=1001 > tested_hi=1000) -> rc=74
run_huskd make-om4c "$CAP/h02_dom.om4c" 183 2 2 15 0 1023 16383 1000 1001 3 7 "$TRUSTED_ROOT" >/dev/null 2>&1
run_huskd make-omar "$CAP/h02_dom.omar" 1 2 8 0 183 63 7 81 16383 "$CAP/h02_dom.om4c" 5000000 65536 >/dev/null 2>&1
run_huskd make-binding "$CAP/h02_dom.bind" 1 0 0 4 2048 1024 512 512 5000000 "$ART/artisan_comp.bin" "$CAP/h02_dom.om4c" "$CAP/h02_dom.omar" "$TRUSTED_ROOT" "$SK" >/dev/null 2>&1
OUT="$(run_huskd register "$STM" 2 "h02_dom" "$CAP/h02_dom.bind" "$ART/artisan_comp.bin" "$CAP/h02_dom.om4c" "$CAP/h02_dom.omar" "$SLAB_BIN" "$SK" none none "$KERNEL_BIN" 2>&1)"
check_rc "MUT-H02g_out_of_domain_claim_refused" 74 "$?" "$OUT"

# H02h: Epistemic promotion (claim_tier=2 > evidence_tier=1) -> rc=73
run_huskd make-om4c "$CAP/h02_tier.om4c" 183 1 2 15 0 1023 16383 1000 1000 3 7 "$TRUSTED_ROOT" >/dev/null 2>&1
run_huskd make-omar "$CAP/h02_tier.omar" 1 2 8 0 183 63 7 81 16383 "$CAP/h02_tier.om4c" 5000000 65536 >/dev/null 2>&1
run_huskd make-binding "$CAP/h02_tier.bind" 1 0 0 4 2048 1024 512 512 5000000 "$ART/artisan_comp.bin" "$CAP/h02_tier.om4c" "$CAP/h02_tier.omar" "$TRUSTED_ROOT" "$SK" >/dev/null 2>&1
OUT="$(run_huskd register "$STM" 2 "h02_tier" "$CAP/h02_tier.bind" "$ART/artisan_comp.bin" "$CAP/h02_tier.om4c" "$CAP/h02_tier.omar" "$SLAB_BIN" "$SK" none none "$KERNEL_BIN" 2>&1)"
check_rc "MUT-H02h_epistemic_tier_promotion_refused" 73 "$?" "$OUT"

# === MUT-H03: +1 byte RAM cap overflow, MemAvailable floor breach, u64 overflow ===
# Healthy slot 0 WARM (4096 B) under policy_cap=8192. Register slot 2 needing slab=4097 B -> 4096+4097 = 8193 = cap+1!
OUT="$(run_huskd warm "$STM" 0 "$SK" 2>&1)"
check_rc "MUT-H03_warm_healthy0" 0 "$?" "$OUT"

build_valid_bundle h03_plus1 1 0 0 4 4097 1024 512 512 1 2 8 0 183 63 7 81 "$ART/artisan_comp.bin"
OUT="$(run_huskd register "$STM" 2 "h03_plus1" "$CAP/h03_plus1.bind" "$ART/artisan_comp.bin" "$CAP/h03_plus1.om4c" "$CAP/h03_plus1.omar" "$SLAB_BIN" "$SK" none none "$KERNEL_BIN" 2>&1)"
check_rc "MUT-H03_reg_plus1_cold_ok" 0 "$?" "$OUT"

OUT="$(run_huskd warm "$STM" 2 "$SK" 2>&1)"
check_rc "MUT-H03a_plus1_byte_cap_overflow_refused" 78 "$?" "$OUT"
check_contains "MUT-H03a_archived" "$OUT" "ARCHIVED_OK"
# Verify healthy slot 0 was NOT evicted and slot 2 stayed COLD!
OUT="$(run_huskd status "$STM" 2>&1)"
check_contains "MUT-H03a_healthy0_untouched_warm" "$OUT" "slot=0 state=WARM"
check_contains "MUT-H03a_slot2_still_cold" "$OUT" "slot=2 state=COLD"

# H03b: Simulated MemAvailable floor breach (policy_cap=1048576, margin=4096, mem_avail_override=8192 -> headroom=4096 < 4097)
OUT="$(run_huskd set-config "$STM" 1048576 4096 8192 2>&1)"
check_rc "MUT-H03b_set_memavail_override" 0 "$?" "$OUT"
OUT="$(run_huskd warm "$STM" 2 "$SK" 2>&1)"
check_rc "MUT-H03b_memavail_floor_breach_refused" 78 "$?" "$OUT"
check_contains "MUT-H03b_archived" "$OUT" "ARCHIVED_OK"
OUT="$(run_huskd status "$STM" 2>&1)"
check_contains "MUT-H03b_healthy0_untouched_warm" "$OUT" "slot=0 state=WARM"

# H03c: Checked 64-bit unsigned overflow (slab=u64_max, kv=1) -> rc=78
build_valid_bundle h03_ovf 1 0 0 8 18446744073709551615 1 0 0 1 2 8 0 183 63 7 81 "$ART/artisan_comp.bin"
OUT="$(run_huskd register "$STM" 3 "h03_ovf" "$CAP/h03_ovf.bind" "$ART/artisan_comp.bin" "$CAP/h03_ovf.om4c" "$CAP/h03_ovf.omar" "$SLAB_BIN" "$SK" none none "$KERNEL_BIN" 2>&1)"
check_rc "MUT-H03c_u64_ram_overflow_refused" 78 "$?" "$OUT"

# Restore real live MemAvailable (override=0) and generous cap for MUT-H04..H07
OUT="$(run_huskd set-config "$STM" 1048576 4096 0 2>&1)"
check_rc "MUT-H03_restore_config" 0 "$?" "$OUT"

# === MUT-H04: Stale lease_epoch / EXCLUSIVE_SOLO collision / overlapping WEAVE / teardown order ===
# Promote slot 0 (weave_mask=0x01) to HOT
OUT="$(run_huskd promote "$STM" 0 "$SK" 2>&1)"
check_rc "MUT-H04_promote_slot0" 0 "$?" "$OUT"
M0_EP1="$(printf '%s\n' "$OUT" | sed -n 's/.*epoch=\([0-9][0-9]*\).*/\1/p')"

# H04a: Overlapping WEAVE writable state mask (slot 3 has weave_mask=0x03 overlapping slot 0's 0x01) -> rc=81
build_valid_bundle h04_wov 1 0 0 3 2048 1024 512 512 1 2 8 0 183 63 7 81 "$ART/artisan_comp.bin"
run_huskd register "$STM" 3 "h04_wov" "$CAP/h04_wov.bind" "$ART/artisan_comp.bin" "$CAP/h04_wov.om4c" "$CAP/h04_wov.omar" "$SLAB_BIN" "$SK" none none "$KERNEL_BIN" >/dev/null 2>&1
OUT="$(run_huskd promote "$STM" 3 "$SK" 2>&1)"
check_rc "MUT-H04a_weave_overlap_refused" 81 "$?" "$OUT"
check_contains "MUT-H04a_archived" "$OUT" "ARCHIVED_OK"

# H04b: EXCLUSIVE_SOLO collision (register slot 4 with excl=1; cannot promote while slot 0 is HOT -> rc=82)
build_valid_bundle h04_excl 1 0 1 0 2048 1024 512 512 1 2 8 0 183 63 7 81 "$ART/artisan_comp.bin"
run_huskd register "$STM" 4 "h04_excl" "$CAP/h04_excl.bind" "$ART/artisan_comp.bin" "$CAP/h04_excl.om4c" "$CAP/h04_excl.omar" "$SLAB_BIN" "$SK" none none "$KERNEL_BIN" >/dev/null 2>&1
OUT="$(run_huskd promote "$STM" 4 "$SK" 2>&1)"
check_rc "MUT-H04b_excl_blocked_by_hot_shared" 82 "$?" "$OUT"
check_contains "MUT-H04b_archived" "$OUT" "ARCHIVED_OK"

# H04c: Teardown order violation (--test-bad-order) on HOT slot 0 -> rc=86, slot 0 stays HOT!
OUT="$(run_huskd drain "$STM" 0 "$M0_EP1" cold "$SK" --test-bad-order 2>&1)"
check_rc "MUT-H04c_teardown_bad_order_refused" 86 "$?" "$OUT"
check_contains "MUT-H04c_archived" "$OUT" "ARCHIVED_OK"
OUT="$(run_huskd status "$STM" 2>&1)"
check_contains "MUT-H04c_slot0_still_hot" "$OUT" "slot=0 state=HOT"

# Drain slot 0 cleanly, promote EXCLUSIVE slot 4, then confirm slot 0 is blocked while exclusive slot 4 is HOT (rc=82)!
OUT="$(run_huskd drain "$STM" 0 "$M0_EP1" cold "$SK" 2>&1)"
check_rc "MUT-H04_drain_slot0_clean" 0 "$?" "$OUT"
OUT="$(run_huskd promote "$STM" 4 "$SK" 2>&1)"
check_rc "MUT-H04_promote_excl_slot4" 0 "$?" "$OUT"
M4_EP="$(printf '%s\n' "$OUT" | sed -n 's/.*epoch=\([0-9][0-9]*\).*/\1/p')"
OUT="$(run_huskd promote "$STM" 0 "$SK" 2>&1)"
check_rc "MUT-H04d_shared_blocked_by_hot_excl" 82 "$?" "$OUT"
OUT="$(run_huskd drain "$STM" 4 "$M4_EP" cold "$SK" 2>&1)"
check_rc "MUT-H04_drain_excl_slot4" 0 "$?" "$OUT"

# H04e: Stale lease_epoch on re-promoted slot 0 (use old M0_EP1 after new M0_EP2) -> rc=83 on both run-pass and drain!
OUT="$(run_huskd promote "$STM" 0 "$SK" 2>&1)"
check_rc "MUT-H04_repromote_slot0" 0 "$?" "$OUT"
M0_EP2="$(printf '%s\n' "$OUT" | sed -n 's/.*epoch=\([0-9][0-9]*\).*/\1/p')"
OUT="$(run_huskd run-pass "$STM" 0 "$M0_EP1" 3 7 "$IDEA_HEX" "$OBS_HEX" none "$NR/stale.nr" "$SK" 2>&1)"
check_rc "MUT-H04e_stale_epoch_runpass_refused" 83 "$?" "$OUT"
check_contains "MUT-H04e_archived" "$OUT" "ARCHIVED_OK"
OUT="$(run_huskd drain "$STM" 0 "$M0_EP1" cold "$SK" 2>&1)"
check_rc "MUT-H04f_stale_epoch_drain_refused" 83 "$?" "$OUT"

# === MUT-H05: Unbridged OMEV01 self-claim, wrong OMEV02 root hex, 1-byte tampered .omev2 ===
# H05a: Unbridged OMEV01 self-claim (proof_mode=0 passing OMEV01 file as slab) -> rc=77
OUT="$(run_huskd register "$STM" 5 "h05a" "$CAP/m0.bind" "$ART/artisan_comp.bin" "$CAP/m0.om4c" "$CAP/m0.omar" "$CAP/legacy_a10.omev1" "$SK" none none "$KERNEL_BIN" 2>&1)"
check_rc "MUT-H05a_unbridged_omev01_mode0_refused" 77 "$?" "$OUT"
check_contains "MUT-H05a_archived" "$OUT" "ARCHIVED_OK"

# H05b: proof_mode=1 without bridge attestation (bridge=none) -> rc=77
OUT="$(run_huskd register "$STM" 5 "h05b" "$CAP/s1.bind" "$ART/neural_mech.bin" "$CAP/s1.om4c" "$CAP/s1.omar" "$SLAB_BIN" "$SK" none "$CAP/legacy_a10.omev1" "$KERNEL_BIN" 2>&1)"
check_rc "MUT-H05b_unbridged_omev01_mode1_nobridge_refused" 77 "$?" "$OUT"

# H05c: Wrong OMEV02 root hex -> rc=77
run_huskd make-om4c "$CAP/h05c.om4c" 183 2 2 15 0 1023 16383 1000 1000 3 7 "$WRONG_ROOT" >/dev/null 2>&1
run_huskd make-omar "$CAP/h05c.omar" 1 2 8 0 183 63 7 81 16383 "$CAP/h05c.om4c" 5000000 65536 >/dev/null 2>&1
run_huskd make-binding "$CAP/h05c.bind" 1 0 0 16 2048 1024 512 512 5000000 "$ART/artisan_comp.bin" "$CAP/h05c.om4c" "$CAP/h05c.omar" "$WRONG_ROOT" "$SK" >/dev/null 2>&1
OUT="$(run_huskd register "$STM" 5 "h05c" "$CAP/h05c.bind" "$ART/artisan_comp.bin" "$CAP/h05c.om4c" "$CAP/h05c.omar" "$SLAB_BIN" "$SK" none none "$KERNEL_BIN" 2>&1)"
check_rc "MUT-H05c_wrong_omev02_root_refused" 77 "$?" "$OUT"
check_contains "MUT-H05c_archived" "$OUT" "ARCHIVED_OK"

# H05d: 1-byte tampered .omev2 slab -> rc=77
flip_byte "$SLAB_BIN" "$TMP/tampered.omev2" 500
OUT="$(run_huskd register "$STM" 5 "h05d" "$CAP/m0.bind" "$ART/artisan_comp.bin" "$CAP/m0.om4c" "$CAP/m0.omar" "$TMP/tampered.omev2" "$SK" none none "$KERNEL_BIN" 2>&1)"
check_rc "MUT-H05d_1byte_tampered_omev2_refused" 77 "$?" "$OUT"
check_contains "MUT-H05d_archived" "$OUT" "ARCHIVED_OK"

# H05e: Bridged OMEV01 with 1-byte tampered OMEV01 file -> rc=77
flip_byte "$CAP/legacy_a10.omev1" "$CAP/legacy_a10_tampered.omev1" 20
OUT="$(run_huskd register "$STM" 5 "h05e" "$CAP/s1.bind" "$ART/neural_mech.bin" "$CAP/s1.om4c" "$CAP/s1.omar" "$SLAB_BIN" "$SK" "$CAP/bridge_a10.brg" "$CAP/legacy_a10_tampered.omev1" "$KERNEL_BIN" 2>&1)"
check_rc "MUT-H05e_bridged_tampered_omev01_refused" 77 "$?" "$OUT"

# === MUT-H07: Individual retention regression (PASS, FAIL) -> (FAIL, PASS) aggregate tie ===
# H07a: During register (OM4C01 pbits=1 [01], cbits=2 [10] -> popcount 1 == 1 tie, task 0 regressed!) -> rc=73 + ARCHIVED_OK
run_huskd make-om4c "$CAP/h07a.om4c" 183 2 2 15 0 1023 16383 1000 1000 1 2 "$TRUSTED_ROOT" >/dev/null 2>&1
run_huskd make-omar "$CAP/h07a.omar" 1 2 8 0 183 63 7 81 16383 "$CAP/h07a.om4c" 5000000 65536 >/dev/null 2>&1
run_huskd make-binding "$CAP/h07a.bind" 1 0 0 32 2048 1024 512 512 5000000 "$ART/artisan_comp.bin" "$CAP/h07a.om4c" "$CAP/h07a.omar" "$TRUSTED_ROOT" "$SK" >/dev/null 2>&1
OUT="$(run_huskd register "$STM" 5 "h07a" "$CAP/h07a.bind" "$ART/artisan_comp.bin" "$CAP/h07a.om4c" "$CAP/h07a.omar" "$SLAB_BIN" "$SK" none none "$KERNEL_BIN" 2>&1)"
check_rc "MUT-H07a_register_indiv_retention_tie_refused" 73 "$?" "$OUT"
check_contains "MUT-H07a_signed_refusal_archived" "$OUT" "ARCHIVED_OK"

# H07b: During live run-pass on HOT slot 0 (pbits=1, cbits=2) -> rc=73 + ARCHIVED_OK (signed refusal tuple!)
H_BEFORE="$(hist_count "$STM")"
FR_BEFORE="$(cat "$STM/zinga/frontier.sha256")"
OUT="$(run_huskd run-pass "$STM" 0 "$M0_EP2" 1 2 "$IDEA_HEX" "$OBS_HEX" none "$NR/h07b.nr" "$SK" 2>&1)"
check_rc "MUT-H07b_runpass_indiv_retention_tie_refused" 73 "$?" "$OUT"
check_contains "MUT-H07b_signed_refusal_archived" "$OUT" "ARCHIVED_OK"
H_AFTER="$(hist_count "$STM")"
FR_AFTER="$(cat "$STM/zinga/frontier.sha256")"
if [ "$H_AFTER" -eq $((H_BEFORE + 1)) ] && [ "$FR_BEFORE" != "$FR_AFTER" ]; then
  ok "MUT-H07b_refusal_tuple_and_frontier_advanced"
else
  fail "MUT-H07b_refusal_tuple_and_frontier_advanced" "hist $H_BEFORE->$H_AFTER frontier $FR_BEFORE->$FR_AFTER"
fi

# === MUT-H06: Early-admission refusal durability + sabotaged archive refusal ===
# H06a: Positive verify-history + zinga verify on both ST and STM before sabotage
OUT="$(run_huskd verify-history "$ST" 2>&1)"
check_rc "MUT-H06a_verify_history_main_state" 0 "$?" "$OUT"
check_contains "MUT-H06a_main_zinga_ok" "$OUT" "zinga_ok=1"

OUT="$(run_huskd verify-history "$STM" 2>&1)"
check_rc "MUT-H06a_verify_history_mut_state" 0 "$?" "$OUT"
check_contains "MUT-H06a_mut_zinga_ok" "$OUT" "zinga_ok=1"

OUT="$(timeout 30s "$ZINGA_BIN" verify "$STM/zinga" 2>&1)"
check_rc "MUT-H06a_standalone_zinga_verify" 0 "$?" "$OUT"

# H06b: Sabotage history/ dir (read-only 0555) -> refusal MUST exit 79, print ARCHIVE_FAILED, NEVER ARCHIVED_OK!
chmod 555 "$STM/history"
OUT="$(run_huskd register "$STM" 6 "h06_ro_hist" "$CAP/h02_darn.bind" "$ART/artisan_comp.bin" "$CAP/h02_darn.om4c" "$CAP/h02_darn.omar" "$SLAB_BIN" "$SK" none none "$KERNEL_BIN" 2>&1)"
RC=$?
chmod 755 "$STM/history"
check_rc "MUT-H06b_ro_history_dir_refuses_archived_ok" 79 "$RC" "$OUT"
check_contains "MUT-H06b_emits_archive_failed" "$OUT" "ARCHIVE_FAILED"
check_not_contains "MUT-H06b_never_emits_archived_ok" "$OUT" "ARCHIVED_OK"

# H06c: Sabotage zinga/ dir (read-only 0555) -> refusal MUST exit 79, print ARCHIVE_FAILED, NEVER ARCHIVED_OK!
chmod 555 "$STM/zinga"
OUT="$(run_huskd register "$STM" 6 "h06_ro_zinga" "$CAP/h02_darn.bind" "$ART/artisan_comp.bin" "$CAP/h02_darn.om4c" "$CAP/h02_darn.omar" "$SLAB_BIN" "$SK" none none "$KERNEL_BIN" 2>&1)"
RC=$?
chmod 755 "$STM/zinga"
check_rc "MUT-H06c_ro_zinga_dir_refuses_archived_ok" 79 "$RC" "$OUT"
check_contains "MUT-H06c_emits_archive_failed" "$OUT" "ARCHIVE_FAILED"
check_not_contains "MUT-H06c_never_emits_archived_ok" "$OUT" "ARCHIVED_OK"

# H06d: Sabotage read-back integrity on a persisted .omdh file -> verify-history MUST fail closed!
FIRST_OMDH="$(ls -1 "$STM/history"/*.omdh | head -n 1)"
cp "$FIRST_OMDH" "$TMP/omdh_backup.bin"
flip_byte "$FIRST_OMDH" "$TMP/omdh_corrupt.bin" 100
mv -f "$TMP/omdh_corrupt.bin" "$FIRST_OMDH"
OUT="$(run_huskd verify-history "$STM" 2>&1)"
RC=$?
mv -f "$TMP/omdh_backup.bin" "$FIRST_OMDH"
if [ "$RC" -ne 0 ]; then
  ok "MUT-H06d_tampered_omdh_detected_by_verify_history (rc=$RC)"
else
  fail "MUT-H06d_tampered_omdh_detected_by_verify_history" "verify-history accepted 1-byte tampered .omdh"
fi

# Final clean verify-history check after restoring backup
OUT="$(run_huskd verify-history "$STM" 2>&1)"
check_rc "MUT-H06e_verify_history_clean_after_restore" 0 "$?" "$OUT"

echo "HUSKD_GATE mode=$MODE pass=$PASS fail=$FAIL"
if [ "$FAIL" -ne 0 ]; then
  exit 1
fi
exit 0
