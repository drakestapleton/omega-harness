# Milestone 4 Evidence Receipt: Archive-Mirror Dedup, Long-Line Tail Window, MacBook Backfill, and 90-Day Reconciliation

## What This Unlocks

Your live dashboard at `http://127.0.0.1:18195/` now merges live MacBook and Spark JSONL telemetry with the one-time Pure-OM-2 `backfill-macbook` historical archive ledger, eliminates 2x archive-mirror double-counting (`NC-10`), and preserves usage blocks at the tail of >128 KB lines (`NC-11`).

## Scope & Hardware Telemetry

- Scope Label: `CPU_ONLY_PASS`
- GPU Workload: `NOT_RUN` (collector, backfill, SSH sync, and loopback HTTP server)
- `XID_DELTA=0`
- The compiler digest is the `omc-sha256` value in [PIN](../../../../PIN), Git blob `abc0215812bcdf360488276b8dc5955b2586e355` at measurement time.

## Updated Binaries & Full Test Suite Parity

| Check / Artifact | Spark (`a64linux`) | MacBook (`a64macos`) |
| :--- | :--- | :--- |
| `omega-inspector scan --strict` (`11/11`) | `CLEAN` | `CLEAN` |
| `omega-usage-collect` SHA-256 | `1632fe2e35022b818d72646753d8b81258870e9d88c50633f2008a77cb3e5e41` | `7d0cf4b193ca5c12f2ab3a24d1f6f129d4895718ea4102b6fe168b55f3cb21b7` |
| `omega-usage-httpd` SHA-256 | `b63d8d69ab4b08c5d7cc0953a5bc28c7371bee95573e06a024123d9e4e52ed3e` | `064347761fe7082e5c41fb9d9f8f5c28f79274815df5ae6613604355257d4e41` |
| `tests/test_collect.sh` (incl. `T7/NC-10`, `T8/NC-11`) | `pass=11 fail=0` | `pass=11 fail=0` |
| `tests/test_httpd.sh` | `pass=6 fail=0` | `pass=6 fail=0` |
| `tests/test_sync.sh` | `pass=4 fail=0` | `pass=4 fail=0` |
| `aienos-brand/scripts/brand-check.sh ui` | `NOT_RUN` (verified on MacBook) | `0 failure(s), 0 warning(s)` |
| Live `127.0.0.1:18195/api/health` | `{"status":"ok","verified":true}` | `{"status":"ok","verified":true}` |

## Live 90-Day Reconciliation vs `206,759,384,480` Audit Baseline

- Live `backfill-macbook`: `4,111` files scanned, `786` daily rows, `3,106` session rows, `OMEGA_USAGE_VERIFY PASS` (`22s`).
- Live merged manifest (`host=all`, both hosts): `daily_rows=4134`, `session_rows=10633`, `serving_rows=1`, `ZERO_BACKOFF_UNITS` in `aien-supervise`.
- Live 90-day UTC (`>= 2026-09-15`) combined total: `172,731,866,584` (`172,955,067,161` across all dates) + `97,428,357` separate local Spark `q36-35b` serving tokens (`16,233` requests).

| Host / Harness | Live Pure-OM-2 (`90d` UTC) | `206.76B` Audit Baseline | Delta Explanation |
| :--- | ---: | ---: | :--- |
| `macbook:omp` | `49,132,721,721` | `42,724,526,989` | Archive backfill + `NC-11` >128 KB long-line tail recovery |
| `macbook:codex` | `11,196,489,440` | `11,330,296,825` | Matches within 1.2% (`133.8M` pruned sessions / `state_5` gap) |
| `macbook:claude` | `5,612,747,032` | `5,429,286,879` | Recovered MacBook Claude archive + live post-audit turns |
| `macbook:antigravity` (`ide` + `cli`) | `19,971,326,086` | `43,599,803,293` | Live `transcript.jsonl` captured (`23.63B` in legacy `.db` `gen_metadata` only) |
| `spark:omp` | `44,977,452,374` | `49,447,764,044` | `NC-10` eliminated 2x mirror (`99.04B -> 44.98B`); `4.47B` in retired/compressed `.tar.zst` |
| `spark:claude` | `29,995,065,345` | `32,079,576,045` | Live + raw spark archive captured (`2.08B` in retired/rotated stores) |
| `spark:codex` | `5,213,129,832` | `5,438,789,468` | Matches minus `226.4M` SQLite-only `state_5` pruned threads |
| `spark:antigravity` (`ide` + `cli`) | `6,054,500,103` | `7,765,602,159` | Live `transcript.jsonl` captured (`1.71B` in legacy `.db` `gen_metadata` only) |
| `spark:pi` | `578,390,808` | `576,214,574` | Bit-exact baseline + live growth |
| `spark:grok` | `43,843` | `364,769,148` | Remaining `364.7M` is in non-JSONL / archived Grok stores |
| SQLite-only (`Hermes`, `OpenCode`, `T3`, `Muse`) | `0` | `8,002,755,054` | Documented as `Audit-only` in UI Coverage dialog |

## 2026-12-14 Upgrade: Astra 6.3 Token Usage Lockups & Real-Time Trend Agent

- **Brand lockups (Astra 6.3 / `gpt-6.3-astra`):** Added bespoke `ui/assets/usage-lockup.svg` and `ui/assets/usage-lockup-on-light.svg` (`752 x 128` viewBox, `48px` rendered height, precision divider + `TOKEN USAGE` badge) while preserving official `ui/assets/aienos-lockup.svg` and `ui/assets/aienos-lockup-on-light.svg` byte-identical to brand originals (`cmp -s` verified; `brand-check.sh ui` `0 failure(s), 0 warning(s)`).
- **Pure Seeded OM-2 `POST /api/agent` proxy:** Added bounded (`<= 16 KB`) loopback proxy in `omega-usage-httpd` (`--router-port` default `18090`, 10s socket timeout) with fail-closed `413` / `502` (`{"error":"router_unavailable"}`) handling verified by `H7 (NC-12)`.
- **Real-time trend agent & multi-axis UI:** Added interactive `#agent-form` with 6 1-click presets, hybrid execution (`POST /api/agent` + deterministic local fallback), `metric`, `granularity`, `chartType`, `groupBy`, 7-pt moving average, exclude cache, compare prior period, custom date windows, removable filter pills, and `Undo` / `Reset`.

| Check / Artifact | Spark (`a64linux`) | MacBook (`a64macos`) |
| :--- | :--- | :--- |
| `omega-inspector scan --strict` (`11/11`) | `CLEAN` | `CLEAN` |
| `omega-usage-httpd` SHA-256 | `90ef9015b77a5634b27754e20aed8a91d838a0a3b984dac18139ec7175009547` | `f9a9361c02b9a7274bcffe36ee41015337319f9fc54c24d0be18014db7776e23` |
| `tests/test_collect.sh` | `pass=11 fail=0` | `pass=11 fail=0` |
| `tests/test_httpd.sh` (incl. `H7 / NC-12`) | `pass=7 fail=0` | `pass=7 fail=0` |
| `tests/test_sync.sh` | `pass=4 fail=0` | `pass=4 fail=0` |
| `aienos-brand/scripts/brand-check.sh ui` | `NOT_RUN` (verified on MacBook) | `0 failure(s), 0 warning(s)` |
| Live `127.0.0.1:18195/assets/usage-lockup.svg` | `200 OK` (`image/svg+xml`) | `200 OK` (`image/svg+xml`) |
| Live `127.0.0.1:18195/assets/usage-lockup-on-light.svg` | `200 OK` (`image/svg+xml`) | `200 OK` (`image/svg+xml`) |
