# omega-usage

Pure Seeded OM-2 token usage collector, verifier, and multi-host ledger merger under `omega-harness/om/usage/`.

## What This Unlocks

Continuously tracks your AI coding harness and local Spark serving token usage in the background with zero Python, zero C, and zero external dependencies, deduplicating streaming chunks and forked-thread counters so your numbers stay exact across MacBook and DGX Spark.

## Build & Verify

```sh
sh build.sh                # Linux AArch64 (Spark)
sh build.sh --target macos # macOS ARM64 Mach-O (MacBook)
sh tests/test_collect.sh   # Positive + NC-1..NC-4 negative controls
```

## CLI

```sh
./bin/omega-usage-collect check
./bin/omega-usage-collect scan --host spark --root "$HOME" --out ~/.local/state/omega-usage/spark
./bin/omega-usage-collect verify ~/.local/state/omega-usage/spark
./bin/omega-usage-collect merge dir_mac dir_spark dir_merged
```

On macOS Mach-O (which uses `getenv` config when invoked headless), set `OMEGA_USAGE_CMD`, `OMEGA_USAGE_HOST`, `OMEGA_USAGE_ROOT`, `OMEGA_USAGE_OUT`, and `OMEGA_USAGE_IN2` (or pass CLI flags via `argv`).
