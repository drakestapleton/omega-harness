# Milestone 3 Evidence Receipt: Background Collection, Supervisor Units, and Compact SSH TSV Sync

## What This Unlocks

Your token usage dashboard at `http://127.0.0.1:18195/` now runs continuously in the background on both DGX Spark (`aien-supervise`) and MacBook (`LaunchAgent`), refreshing every 300 seconds and exchanging only compact FNV-64-verified TSV summaries over SSH. If the peer host is offline or sends a tampered ledger, the local dashboard continues serving verified local data fail-closed.

## Scope & Hardware Telemetry

- Scope Label: `CPU_ONLY_PASS`
- GPU Workload: `NOT_RUN` (background filesystem scan, SSH TSV sync, and loopback HTTP serving)
- `XID_DELTA=0`
- The compiler digest is the `omc-sha256` value in [PIN](../../../../PIN), Git blob `abc0215812bcdf360488276b8dc5955b2586e355` at measurement time.

## Sync & Supervisor Verification

| Check | Description | Spark (`a64linux`) | MacBook (`a64macos`) |
| :--- | :--- | :--- | :--- |
| `S1` | Local-only sync creates verified `local/` and `merged/` ledgers | `PASS` | `PASS` |
| `S2` (`NC-8`) | Offline peer (`192.0.2.1`, 1s timeout) exits `0` with warning and verified `merged/` | `PASS` | `PASS` |
| `S3` (`NC-9`) | Tampered peer ledger in `peers/spark` refused fail-closed | `PASS` | `PASS` |
| `S4` | Verified dual-host merge produces verified `macbook` + `spark` rows | `PASS` | `PASS` |
| `test_sync.sh` | `timeout --kill-after=10s 120s sh tests/test_sync.sh` | `pass=4 fail=0` | `pass=4 fail=0` |
| `plutil -lint` | `deploy/macos/com.omega.usage-{collect,httpd}.plist` | `NOT_RUN` (macOS tool) | `OK` |
| Live `127.0.0.1:18195/api/health` | `{"status":"ok","verified":true}` | `PASS` (`pid=2387796`) | `PASS` (`LaunchAgent`) |
| Live dual-host `daily.tsv` | Merged ledger (`daily_rows=3469`, `session_rows=7543`, `serving_rows=1`) | `macbook` + `spark` | `macbook` + `spark` |
