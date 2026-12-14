# Milestone 1 Evidence Receipt: Pure Seeded OM-2 Token Usage Collector (`omega-usage-collect`)

## What This Unlocks

You now have a single, zero-dependency Pure Seeded OM-2 binary that scans local AI harness logs on both DGX Spark (Linux AArch64) and MacBook (Apple Silicon ARM64 Mach-O), deduplicates streaming and forked-thread inflation deterministically, and seals tamper-evident TSV ledgers with 64-bit FNV-1a manifests.

## Scope & Hardware Telemetry

- Scope Label: `CPU_ONLY_PASS`
- GPU Workload: `NOT_RUN` (collector is pure CPU filesystem & ledger I/O)
- `XID_DELTA=0`
- The compiler digest is the `omc-sha256` value in [PIN](../../../../PIN), Git blob `abc0215812bcdf360488276b8dc5955b2586e355` at measurement time.
- Base Commit (`omega-harness` `main`): `84f14edfb`

## Build & Static Analysis Parity

| Artifact / Check | Result | Digest / Count |
| :--- | :--- | :--- |
| `omega-inspector scan --strict` (`om/usage/src/*.om`) | `CLEAN` | `7/7` modules (`0` `decl_after_fn`, `0` `reg_over`, `0` `param_over6`, `0` `call_cycles`) |
| Spark Linux AArch64 (`sh build.sh`) | `PASS` | `d31e67e5e7f08c0aabe927ae5c293a2cbf2f4e5e3284040bb14c406f7d15fd48` |
| MacBook ARM64 Mach-O (`sh build.sh --target macos`) | `PASS` | `4e6de75b44eada57a325e7f30bc2f66b75688d249f4acfe8fe4f858f79c7e10a` |

## Verification & Negative Controls

| Check | Description | Spark (`a64linux`) | MacBook (`a64macos`) |
| :--- | :--- | :--- | :--- |
| `T1` | `check` self-test | `PASS` | `PASS` |
| `T2` / `NC-4` | MacBook fixture scan + `verify` (`chmod 000` & symlink loop skipped) | `PASS` | `PASS` |
| `NC-1` | Claude Code 4x streaming `(message.id, requestId)` dedup + `<synthetic>` excluded (`total=1170`) | `PASS` | `PASS` |
| `NC-2` | Codex forked-thread 1B parent-inheritance guard (`total=130000`) | `PASS` | `PASS` |
| `T3` | Antigravity `step_index` dedup (`total=575`) | `PASS` | `PASS` |
| `T4` | Idempotent re-scan preserves exact FNV-64 manifest digests | `PASS` | `PASS` |
| `T5` | Spark mirror dir excluded & `q36-35b` serving log dedup (`500+40=540`) | `PASS` | `PASS` |
| `T6` | Multi-host ledger `merge` + `verify` | `PASS` | `PASS` |
| `NC-3` | 1-byte tamper rejected fail-closed (`verify rc=65`, `merge rc=65`) | `PASS` | `PASS` |
| Summary | `timeout --kill-after=10s 120s sh tests/test_collect.sh` | `pass=9 fail=0` | `pass=9 fail=0` |

## Live Read-Only Spark Smoke Scan

- Command: `omega-usage-collect scan --host spark --root /home/drakestapleton --out /tmp/omega-usage-m1-smoke` (pre-sync read-only smoke run, temp dir cleaned after verify)
- Wall time: `87.7s` (`rc=0`)
- Observed counts: `files_scanned=25165`, `daily_rows=3310`, `session_rows=7470`, `serving_rows=1` (`16233` `q36-35b` requests, `97428357` tokens), `OMEGA_USAGE_VERIFY PASS`
