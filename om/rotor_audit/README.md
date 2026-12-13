# `rotor-audit`: Exact 4-Byte `W(F_4)` Double-Quaternion vs 8-Byte `O(4)` Rotor Audit

## What This Unlocks

Think of a 4-channel state rotor like a precision gearbox that shuffles and reflects four parallel registers at every step of a sequence. Storing that gearbox as an explicit 4x4 integer matrix takes 8 bytes per step (`Arm C`), while a naive unit-Hurwitz quaternion pair (`Arm A`, `2T x 2T / {+-1}`) covers only 288 of the 1,152 exact Weyl symmetries of `W(F_4)` and breaks on every odd two-register swap (`det = -1`). `rotor-audit` (`EXP-AUDIT-02`) proves and benchmarks an exact 4-byte double-quaternion representation (`Arm B`, `u32` with coset bit `s` and parity bit `p`) that covers all `1,152/1,152` elements of `W(F_4)` bit-for-bit, cuts rotor memory traffic strictly in half (`4` bytes vs `8` bytes), and runs more than `3.1x` faster on DGX Spark Grace CPU with zero rounding error and zero orthogonality drift.

Concrete outcomes:
- **Exact `1,152/1,152` `W(F_4)` coverage with zero drift:** Exhaustively verifies the full `1,152 x 1,152 = 1,327,104`-pair Cayley table (`closure_bad=0`, `ortho_drift=0`), exposing why naive 24-element Hurwitz `2T` fails every odd `S_4` swap (`288` elements only, missing `864`).
- **Exact 2x memory traffic reduction and 3.16x CPU speedup:** Across `1,048,576` rotors per corpus (`C=64, L=16,384`) on native `aarch64`, Arm B moves `8,388,608` bytes vs Arm C's `16,777,216` bytes and runs in `~87.4 ms` vs `~276.1 ms` (`3.16x` faster), matching Arm C bit-for-bit (`bad=0`) with identical Goldilocks trace hashes across `aarch64` and `qemu-x86_64`.
- **Fail-closed mutants and honest typed `ROTORLS1` companion records:** All 3 mandatory algebraic mutants (`MUT-01` compose-order flip, `MUT-02` disabled parity swap, `MUT-03` unconditional `k=1` shift) fail closed (`rc=71/72/73`). Typed `ROTORLS1` / `ROTOR_SURFACE_V1` files keep rotor metrics strictly separate from `OMLS01` neural files in `omega-loom` and `omega-mind4d`, refuse 1-byte tampering (`rc=74`), and refuse fabricated `MEASURED` claims on unmeasured `GB10_SM121_VFIO` rows (`rc=75`).
- **Zero-axiom `OMEV02` proofs and end-to-end `om-huskd` wrapping:** Bound to zero-axiom `RotorAuditLaw.omev2` (`237` decls, `axiom_mask=0`, `41/41` mapped theorems) and verified end-to-end through `om-huskd` as `ARTISAN_COMP` (`BRAID` and `CAST`) mechanisms with `ARCHIVED_OK` and `verify-history` (`zinga_ok=1`).
- **Strict CPU-only hardware safety boundary:** This Milestone 2 audit runs strictly in `CPU_ONLY` mode (`GB10_SM121_VFIO: UNMEASURED / NOT_RUN`). Active GPU compute PID `198589`, `/dev/vfio/20`, and running Spark serving daemons remain completely untouched.

---

## Status Separation

| Stage | Scope | Verdict |
|---|---|---|
| Implemented | 10 Pure Seeded OM-2 modules (`om/rotor_audit/src/*.om`, zero C/gcc/Python), exact `1,152`-element `W(F_4)` engine (Arm A/B/C), 3 SHA-256 corpora, `MUT-01`..`MUT-03`, typed `ROTORLS1` (`64 B` header + `160 B` records) and `ROTOR_SURFACE_V1` JSON, plus `41` mapped `OMEV02` theorems (`R1..R5`, `4` broken-model negative controls) and `3` adversarial `.evp` fixtures | Complete (`10/10` `omega-inspector scan --strict` `CLEAN`) |
| Verified | `om/rotor_audit/tests/gate_rotor_audit.sh` (`self-test`, `1,327,104`-pair Cayley `verify-group`, `bench` across `CORPUS-S4`/`CORPUS-WF4`/`CORPUS-ADVERSARIAL`, `MUT-01`..`MUT-03`, `ROTORLS1` tamper/honesty controls, `OMLS01` zero-touch check, `om-huskd` `BRAID`+`CAST` lifecycle, `41/41` digest match, clean-room `PATH`) + `receipt-lint-cli.js` + `sha256sum -c` | Verified on DGX Spark `aarch64` (`98/98`, `fail=0`) and Linux `qemu-x86_64` (`93/93`, `fail=0`); macOS `arm64` host build/run `NOT_RUN` |
| Admitted | `om/rotor_audit/proofs/RotorAuditLaw.omev2` (`237` decls, `axiom_mask=0`, `declared_axioms=NONE`, root `1cb29f8b197bfb5c2fec046cc33e9e7d41012e5f90a72a5030c4cc50e3bfbcf5`) and `om/rotor_audit/proofs/evid.manifest` (`body_sha256=f499bdbc5499fa2416cac3c67bf3a994dbb2e79993905e6a315f2d72b9474afe`) | Admitted via standalone `evidentia_kernel_v2 --no-axioms --require-root` and `bin/zinga verify-proofs` (`rc=0`); `3/3` adversarial `.evp` and `2/2` wrong-root/tamper controls refused fail-closed |
| Hardware-Qualified | Live `GB10_SM121_VFIO` GPU kernel timing | `NOT_RUN` (`UNMEASURED`; `CPU_ONLY` policy preserved so active GPU PID `198589` and `/dev/vfio/20` stay untouched) |

---

## Measured CPU Benchmark Results (Arm B 4-Byte DQ vs Arm C 8-Byte Matrix)

All CPU runs passed with `bad=0`, `ortho_drift=0`, `s4_odd_swap_exact=1` for Arm B and Arm C (`s4_odd_swap_exact=0` for naive Arm A Hurwitz `2T`), and exact `2.00x` memory traffic reduction (`armC_bytes = 2 * armB_bytes`).

### 1. Native DGX Spark Grace `CPU_AARCH64` Full Sweep (`C=64, L=16,384`, `1,048,576` rotors/corpus)

| Corpus | Arm B `p50_us` (4-byte DQ) | Arm C `p50_us` (8-byte Matrix) | Speedup (C / B) | Arm B Bytes Moved | Arm C Bytes Moved | `bad` / `drift` | Goldilocks Trace Hash |
|---|---:|---:|---:|---:|---:|---|---|
| `CORPUS-S4` | `87,282` | `276,153` | `3.16x` | `8,388,608` | `16,777,216` | `0 / 0` | `0x84dc90f1870c8d28` |
| `CORPUS-WF4` | `87,340` | `276,274` | `3.16x` | `8,388,608` | `16,777,216` | `0 / 0` | `0x0ec8a80d256bf1dc` |
| `CORPUS-ADVERSARIAL` | `87,421` | `276,250` | `3.16x` | `8,388,608` | `16,777,216` | `0 / 0` | `0x74670b5ea10199e9` |

### 2. Cross-Architecture Bit-Exact Parity (`C=8, L=16,384`, `131,072` rotors/corpus)

| Target | Corpus | Arm B `p50_us` | Arm C `p50_us` | Speedup (C / B) | Arm B / Arm C Bytes | Goldilocks Trace Hash |
|---|---|---:|---:|---:|---|---|
| `CPU_AARCH64` | `CORPUS-S4` | `10,907` | `34,510` | `3.16x` | `1,048,576` / `2,097,152` | `0x350c0fbd96bca2d1` |
| `CPU_QEMU_X86_64` | `CORPUS-S4` | `240,475` | `812,930` | `3.38x` | `1,048,576` / `2,097,152` | `0x350c0fbd96bca2d1` |
| `CPU_AARCH64` | `CORPUS-WF4` | `10,924` | `34,509` | `3.16x` | `1,048,576` / `2,097,152` | `0x0eccceac0e75dc7a` |
| `CPU_QEMU_X86_64` | `CORPUS-WF4` | `240,383` | `813,717` | `3.39x` | `1,048,576` / `2,097,152` | `0x0eccceac0e75dc7a` |
| `CPU_AARCH64` | `CORPUS-ADVERSARIAL` | `10,911` | `34,533` | `3.16x` | `1,048,576` / `2,097,152` | `0x2a0c227e71bca3a0` |
| `CPU_QEMU_X86_64` | `CORPUS-ADVERSARIAL` | `240,295` | `813,537` | `3.39x` | `1,048,576` / `2,097,152` | `0x2a0c227e71bca3a0` |
| `GB10_SM121_VFIO` | All 3 corpora | `UNMEASURED` | `UNMEASURED` | `NOT_RUN` | `0` / `0` | `0x0000000000000000` |

---

## Reproducible Build & Verification Commands

Full algebraic, binary-format, and CLI specifications live in [ROTOR_AUDIT_SPEC.md](specs/ROTOR_AUDIT_SPEC.md). Run from the `omega-harness` repository root:

```sh
# 1. Build Linux aarch64 and x86_64 binaries + strict omega-inspector audit (10/10 CLEAN)
sh om/rotor_audit/build.sh

# 2. Run the full positive + MUT-01..MUT-03 + ROTORLS1 + om-huskd + proof + clean-room gate (aarch64)
sh om/rotor_audit/tests/gate_rotor_audit.sh

# 3. Run the cross-architecture bit-exact parity gate under Linux x86_64 emulation
sh om/rotor_audit/tests/gate_rotor_audit.sh --qemu-x86_64

# 4. Verify committed evidence checksums from repository root
sha256sum -c om/rotor_audit/docs/evidence/SHA256SUMS.txt
```

---

## Evidence Artifacts

- [rotor_audit_gate_spark_aarch64.txt](docs/evidence/rotor_audit_gate_spark_aarch64.txt): Full native DGX Spark `aarch64` gate log (`pass=98 fail=0`).
- [rotor_audit_gate_x86_qemu.txt](docs/evidence/rotor_audit_gate_x86_qemu.txt): Full `qemu-x86_64` parity gate log (`pass=93 fail=0`).
- [rotor_audit_inspector_and_proofs.txt](docs/evidence/rotor_audit_inspector_and_proofs.txt): Standalone `omega-inspector scan --strict` (`10/10 CLEAN`), `evidentia_kernel_v2`, `zinga`, and PID `198589` untouched verification receipts.
- [SHA256SUMS.txt](docs/evidence/SHA256SUMS.txt): Repo-root-verified SHA-256 manifest for `om/rotor_audit` receipts, proofs, and binaries.
- [correspondence_manifest.tsv](proofs/correspondence_manifest.tsv): `41/41` `Rotor.*` `OMEV02` theorem digest mapping (`0` mismatches).

## Repositories

- Canonical Interplane forge: https://interplane.io/drakestapleton/omega-harness
- GitHub mirror: https://github.com/drakestapleton/omega-harness
