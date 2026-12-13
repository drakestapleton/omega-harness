# `om-huskd`: Artisan-First Unified Husk Supervisor

## What This Unlocks

Think of `om-huskd` like an air-traffic controller and sealed vault combined for every mechanism running on a sovereign machine. Before any mechanism (an Artisan composition, a bounded neural network, a bounded inference wrapper, a native compiled `.om` worker, or a Neuralese numerical handoff) can even be mapped into memory, `om-huskd` checks its signed binding on disk, verifies its exact Artisan opcode contract (`OMAR01` and `OM4C01`), verifies its zero-axiom `OMEV02` proof through an isolated external kernel, checks exact 64-bit unified-RAM headroom, and records every admission or refusal in a permanent, read-back-verified Discovery History backed by Bazinga.

Concrete outcomes:
- **Zero silent drift or weight swaps:** A 1-byte change to a weight file or executable after signing is caught before `mmap` and persisted as a signed early-admission refusal.
- **Zero aggregate-score regressions:** Every promotion enforces strict individual task retention `(parent_bits & ~cand_bits) == 0`, refusing `(case0=ok, case1=fail) -> (case0=fail, case1=ok)` aggregate ties and archiving them as signed refusal tuples.
- **Zero-axiom, TCB-isolated proof authority:** Proof verification runs exclusively through standalone `evidentia_kernel_v2 --no-axioms --require-root` with zero Lean, Lake, C, or Python on `PATH`. Legacy `OMEV01` proofs are never accepted unbridged.
- **Strict hardware safety boundary:** This Milestone 3 release is verified strictly in `CPU_ONLY` mode (`GPU_NOT_RUN`, zero `/dev/vfio` or GPU syscalls). Running GPU compute PID `198589` and live Spark serving daemons (`:18090`, `:18098`, `:18097`) remain completely untouched.

---

## Status Separation

| Stage | Scope | Verdict |
|---|---|---|
| Implemented | 14 Pure Seeded OM-2 modules (`om/huskd/src/*.om`, `src/crypto/*.om`, zero C/gcc/Python, fixed `MAX_HUSKS=16` pool, 5 adapters, 13 canonical Artisan opcodes, fenced teardown, Bazinga `OMZG01` archival) + 59 mapped `OMEV02` theorems (`33` headline positive + `20` lemmas + `6` broken-model negative controls) + `3` adversarial `.evp` fixtures | Complete (`14/14` `omega-inspector scan --strict` `CLEAN`) |
| Verified | `om/huskd/tests/gate_huskd.sh` (positive 5-adapter lifecycle, bridged `OMEV01 -> OMEV02`, Neuralese handoff, bounded LRU eviction, quarantine, `MUT-H01`..`MUT-H07`, clean-room `PATH`, `59/59` correspondence digest match) + `receipt-lint-cli.js` + `sha256sum -c` | Verified on DGX Spark `aarch64` (`194/194`, `fail=0`) and Linux `qemu-x86_64` (`194/194`, `fail=0`); macOS `arm64` host build/run `NOT_RUN` (Linux `/proc/meminfo` target) |
| Admitted | `om/huskd/proofs/HuskdProtocolLaw.omev2` (`397` decls, `axiom_mask=0`, `declared_axioms=NONE`, root `9d11a86658888383d1548c696646ee392fed6ae0175ace09d22c1031facc2bf1`) and `om/huskd/proofs/evid.manifest` (`body_sha256=62d25f42c58d95c818ad33a8c42ee724bcd894b126ea6c64ebfded8d0d56f54c`) | Admitted via standalone `evidentia_kernel_v2 --no-axioms --require-root` and `bin/zinga verify-proofs` (`rc=0`); `3/3` adversarial `.evp` and `2/2` tamper/wrong-root controls refused fail-closed |
| Hardware-Qualified | Live GB10 GPU / VFIO lease path | `NOT_RUN` (`CPU_ONLY`; GPU execution intentionally skipped to keep active GPU PID `198589` and `/dev/vfio/20` untouched) |

---

## Architecture & Guarantees

Full binary layouts, CLI signatures, and exit codes live in [OMHUSKD_SPEC.md](specs/OMHUSKD_SPEC.md).

| Component | Contract | Evidence |
|---|---|---|
| Five Mechanism Adapters | `1=ARTISAN_COMP`, `2=NEURAL_MECH`, `3=BOUNDED_INFER`, `4=NATIVE_OM`, `5=NEURALESE` | Verified end-to-end in `tests/gate_huskd.sh` (`aarch64` and `qemu-x86_64`) |
| Authenticated Binding (`HUSKBD1`) | Ed25519 signature over disk `artifact_sha256`, `OM4C01`, `OMAR01`, `OMEV02` root hex, and resource bounds | `MUT-H01a/b/c` refused fail-closed (`rc=75`) before `mmap` |
| Canonical 13-Opcode Artisan Gate | Exact `artisan-ops.tsv` masks (`WEAVE 0xb7`, `BRAID 0xf7`, `FORGE 0xf5`, `CAST 0xb7`, `DARN 0xff`), `OM4C01` non-self-cert, tier/domain bounds | `MUT-H02a..h` refused fail-closed (`rc=71/72/73/74/76`) + `T5` in `HuskdProtocolLaw.omev2` |
| Unified-RAM Fit & Concurrency | Checked 64-bit accounting (`WARM`/`HOT`/`DRAIN`), `B_HUSK_CAP_POLICY` + `MemAvailable` safety margin, `EXCLUSIVE_SOLO`, disjoint `WEAVE` masks, bounded LRU eviction (`<= 32` steps) | `MUT-H03a/b/c` (`rc=78`, healthy slots untouched), `MUT-H04a..f` (`rc=81/82/83/86`) + `T1`/`T2`/`T3`/`T4` |
| Proof Authority (`OMEV02` + Bridged `OMEV01`) | Standalone `evidentia_kernel_v2 --no-axioms --require-root`; `OMEV01` requires root-signed `HUSKBR1` attestation plus verified `OMEV02` bridge slab | `MUT-H05a..e` refused fail-closed (`rc=77`) + `3/3` adversarial `.evp` rejected |
| Discovery History & Durable Refusal | Atomic `.omdh` write + `fsync` + read-back SHA-256/Ed25519 verify + `bin/zinga admit` & `verify` before emitting `ARCHIVED_OK` | `MUT-H06a..e` (`rc=79`, emits `ARCHIVE_FAILED`, never `ARCHIVED_OK` when sabotaged) + `MUT-H07a/b` (`rc=73`) + `T6` |

---

## Reproducible Build & Verification Commands

Run from the `omega-harness` repository root:

```sh
# 1. Build Linux aarch64 and x86_64 binaries + strict omega-inspector audit (14/14 CLEAN)
sh om/huskd/build.sh

# 2. Run the full positive + MUT-H01..MUT-H07 + proof + clean-room gate (aarch64)
sh om/huskd/tests/gate_huskd.sh

# 3. Run bit-exact parity gate under Linux x86_64 emulation
sh om/huskd/tests/gate_huskd.sh --qemu-x86_64

# 4. Verify committed evidence checksums from repository root
sha256sum -c om/huskd/docs/evidence/SHA256SUMS.txt
```

---

## Evidence Artifacts

- [huskd_gate_spark_aarch64.txt](docs/evidence/huskd_gate_spark_aarch64.txt): Full native DGX Spark `aarch64` gate log (`pass=194 fail=0`).
- [huskd_gate_x86_qemu.txt](docs/evidence/huskd_gate_x86_qemu.txt): Full `qemu-x86_64` parity gate log (`pass=194 fail=0`).
- [huskd_inspector_and_proofs.txt](docs/evidence/huskd_inspector_and_proofs.txt): Standalone `omega-inspector scan --strict` (`14/14 CLEAN`), `evidentia_kernel_v2`, and `zinga` verification receipts.
- [SHA256SUMS.txt](docs/evidence/SHA256SUMS.txt): Repo-root-verified SHA-256 manifest for `om/huskd` receipts, proofs, and binaries.
- [correspondence_manifest.tsv](proofs/correspondence_manifest.tsv): `59/59` `Huskd.*` `OMEV02` theorem digest mapping (`0` mismatches).

## Repositories

- Canonical Interplane forge: https://interplane.io/drakestapleton/omega-harness
- GitHub mirror: https://github.com/drakestapleton/omega-harness
