# Milestone 2 Evidence Receipt: Pure Seeded OM-2 Loopback HTTP Server (`omega-usage-httpd`) and AienOS Dashboard

## What This Unlocks

You can now inspect your deduplicated token usage, cache hit ratio, estimated API cost equivalent, and local Spark `q36-35b` serving totals in a calm, zero-tracker AienOS dashboard served locally on `127.0.0.1:18195` by a Pure Seeded OM-2 HTTP/1.1 binary that refuses to serve any tampered ledger.

## Scope & Hardware Telemetry

- Scope Label: `CPU_ONLY_PASS`
- GPU Workload: `NOT_RUN` (local loopback HTTP/1.1 server & static AienOS UI)
- `XID_DELTA=0`
- The compiler digest is the `omc-sha256` value in [PIN](../../../../PIN), Git blob `abc0215812bcdf360488276b8dc5955b2586e355` at measurement time.

## Build, Brand, & Static Analysis Parity

| Artifact / Check | Result | Digest / Count |
| :--- | :--- | :--- |
| `omega-inspector scan --strict` (`om/usage/src/*.om`) | `CLEAN` | `11/11` modules (`0` `decl_after_fn`, `0` `reg_over`, `0` `param_over6`, `0` `call_cycles`) |
| Spark Linux `omega-usage-collect` (`sh build.sh`) | `PASS` | `d31e67e5e7f08c0aabe927ae5c293a2cbf2f4e5e3284040bb14c406f7d15fd48` |
| Spark Linux `omega-usage-httpd` (`sh build.sh`) | `PASS` | `b63d8d69ab4b08c5d7cc0953a5bc28c7371bee95573e06a024123d9e4e52ed3e` |
| MacBook Mach-O `omega-usage-collect` (`sh build.sh --target macos`) | `PASS` | `4e6de75b44eada57a325e7f30bc2f66b75688d249f4acfe8fe4f858f79c7e10a` |
| MacBook Mach-O `omega-usage-httpd` (`sh build.sh --target macos`) | `PASS` | `064347761fe7082e5c41fb9d9f8f5c28f79274815df5ae6613604355257d4e41` |
| `aienos-brand/scripts/brand-check.sh ui` | `PASS` | `0 failure(s), 0 warning(s)` (official SVGs, tokens only, 0 external URLs) |

## Verification & Negative Controls (`test_httpd.sh` + `test_collect.sh`)

| Check | Description | Spark (`a64linux`) | MacBook (`a64macos`) |
| :--- | :--- | :--- | :--- |
| `H1` | `omega-usage-httpd check` self-test | `PASS` | `PASS` |
| `H2` | `GET` / `HEAD` routes (`200`), security headers (`nosniff`, `CSP`), SVG assets, and TSV APIs | `PASS` | `PASS` |
| `H3` (`NC-6`) | `POST /api/health` refused with `405 Method Not Allowed` (`Allow: GET, HEAD`) | `PASS` | `PASS` |
| `H4` (`NC-7`) | Traversal `/../etc/passwd` and missing routes return `404` | `PASS` | `PASS` |
| `H5` (`NC-5`) | 1-byte tamper in `daily.tsv` rejected fail-closed (`503` on `/api/health` & `/api/daily.tsv`) | `PASS` | `PASS` |
| `H6` | Zero external network URLs in `ui/index.html` & `ui/assets/components.css` | `PASS` | `PASS` |
| `test_httpd.sh` | `timeout --kill-after=10s 120s sh tests/test_httpd.sh` | `pass=6 fail=0` | `pass=6 fail=0` |
| `test_collect.sh` | `timeout --kill-after=10s 120s sh tests/test_collect.sh` | `pass=9 fail=0` | `pass=9 fail=0` |
