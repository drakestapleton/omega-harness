# `omega-usage` (Pure Seeded OM-2 Token Usage Tracker & Dashboard)

## What This Unlocks

You get a private, background-collected view of every AI coding harness across both your MacBook and DGX Spark at `http://127.0.0.1:18195/`, with strict streaming/fork deduplication, estimated API cost equivalents, cache hit ratios, and a separate local Spark `q36-35b` serving counter. Every ledger is sealed with 64-bit FNV-1a checksums and refused fail-closed on tamper.

## Quick Start

- Open the live dashboard: `http://127.0.0.1:18195/` (runs on both MacBook via `LaunchAgent` and DGX Spark via `aien-supervise`)
- Build on Linux AArch64: `sh build.sh`
- Build on macOS ARM64 Mach-O: `sh build.sh --target macos`
- Run verification suites:
  - `sh tests/test_collect.sh` (`11` checks, including `NC-1`..`NC-4`, `NC-10`, `NC-11`)
  - `sh tests/test_httpd.sh` (`6` checks, including `NC-5`..`NC-7`)
  - `sh tests/test_sync.sh` (`4` checks, including `NC-8`, `NC-9`)
- Install binaries, UI, and background services: `sh deploy/install.sh`

## Evidence Receipts

- [M1-USAGE-COLLECTOR-RECEIPT.md](docs/evidence/M1-USAGE-COLLECTOR-RECEIPT.md)
- [M2-USAGE-HTTPD-RECEIPT.md](docs/evidence/M2-USAGE-HTTPD-RECEIPT.md)
- [M3-BACKGROUND-SYNC-RECEIPT.md](docs/evidence/M3-BACKGROUND-SYNC-RECEIPT.md)
- [M4-RECONCILIATION-RECEIPT.md](docs/evidence/M4-RECONCILIATION-RECEIPT.md)
- [SHA256SUMS.txt](docs/evidence/SHA256SUMS.txt)
