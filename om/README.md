<!-- SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception -->

# `omega-harness/om` — Pure Seeded-Omega Agentic Harness (`q36-chat`)

`omega-harness/om` is a standalone, pure seeded-Omega (`OM-2`) agentic coding and verification harness targeting both **Linux AArch64** (statically linked ELF with zero dynamic library dependencies, built via `omc`) and **macOS ARM64** (Mach-O executable linked only against `/usr/lib/libSystem.B.dylib`, built via `@ng a64 macho`).

There are zero `.py`, `.js`, `.ts`, `.c`, or `.h` source files under `om/`.

## Architecture

| Module | Role |
|---|---|
| `om/src/defs.om` | Shared buffer capacities, protocol limits, Darwin/Linux ABI constants, and OS globals. |
| `om/src/cli_defs.om` | CLI configuration globals, compact JSON tool schemas (<= 12 KiB budget), diagnostic tables, and constants (`SUB_MAX=8`, `CAND_MAX=8`, `CLI_HIST_CAP=128`). |
| `om/src/os_linux.om` | Native Linux AArch64 syscall layer: sockets, `poll`, non-blocking TCP, `fork`/`execve`/`waitpid`, parallel worker fan-out, async background tasks, monotonic clock, directory traversal, `realpath`. |
| `om/src/os_macos.om` | Native Darwin ARM64 `libSystem.B.dylib` layer with matching OS interface. |
| `om/src/json.om` | Streaming JSON/SSE parser, tool-call accumulator, and split `<think>`/`<tool_call>` tag filter. |
| `om/src/http.om` | HTTP/1.1 client with chunked transfer decoding, persistent keep-alive socket reuse, transparent reconnect on peer close, and 500 KiB request ceiling guard. |
| `om/src/tools.om` | Core file, search, shell, git, and async background task tools; atomic multi-hunk `edit_file`; zero-silent-truncation spill-to-disk (>16 KiB); `--sandbox` realpath containment. |
| `om/src/omega_loop.om` | Compiler-in-the-loop diagnostics (`OMC_DIAGNOSTICS=2`, line/snippet extraction, error codes 1..30, runtime trap 101..106 decoding), `--omega-verify` / `--omega-only`, and speculative parallel `verify_candidates` with vacuous-test mutant detection. |
| `om/src/subagent.om` | Isolated parallel `q36-chat --subagent` execution (`spawn_subagent`, `spawn_parallel_subagents`), depth-2 recursion guard, read-only enforcement, and detached `git worktree` diff capture with automatic cleanup. |
| `om/src/principia.om` | `omega-inspector`, Evidentia proof replay, historical verification, Collider and dry-run Principia publishing. |
| `om/src/parallel.om` | Read-only tool batch classifier and concurrent multi-process fan-out preserving deterministic result ordering. |
| `om/src/context.om` | 64-bit FNV-1a KV-prefix hash tracking, two-stage zero-drop rolling compaction (stale tool output pruning + summary folding), structured step tracker, lazy `SKILL.md` auto-discovery, and resumable JSON sessions. |
| `om/src/cli.om` | Entrypoint, CLI parser, agent loop with duplicate tool-call loop guard, streaming renderer, and interactive REPL. |
| `om/tests/unit_tests.om` | Pure-OM unit tests (JSON/SSE, tag filter, OS layer, parallel worker speedup, background tasks). |
| `om/tests/mock_router.om` | Pure-OM loopback HTTP/1.1 + SSE + keep-alive mock server for deterministic E2E and Tier A benchmarks. |
| `om/bench/run_bench.sh` | Reproducible POSIX `sh` benchmark suite (Tier A deterministic offline + Tier B optional `--live` model evaluation). |

## Native Tools (30)

### File, Search, Shell & Git (10)
1. `read_file` — Paginated file reader (`start_line`, `end_line`, `byte_offset`, `max_bytes`, `line_numbers`, `next_start_line`, `next_byte_offset`).
2. `write_file` — Atomic file write with parent directory creation; enforces `--omega-only` and runs in-loop `auto_compile` under `--omega-verify`.
3. `edit_file` — Atomic single-hunk, `replace_all`, or multi-hunk (`edits[]`) validation before write; zero bytes written on missing target or overlapping spans.
4. `list_dir` — Bounded directory listing.
5. `glob_files` — Recursive glob matcher skipping `.git` and build noise.
6. `grep_search` — Fast workspace search.
7. `run_shell` — Bounded shell execution with automatic spill-to-disk when output exceeds 16 KiB (`spilled:true`, `spill_path`, head+tail preview, zero silent truncation) and optional async `background:true`.
8. `git_status` — Native read-only `git status --short --branch` (neutralizes `core.fsmonitor`, `core.hooksPath`, `diff.external`, `core.pager`, `core.sshCommand`).
9. `git_diff` — Native read-only `git diff --no-ext-diff --no-textconv` with hardened git config overrides and `--sandbox` path containment.
10. `git_log` — Native read-only `git log --no-ext-diff --no-textconv` with hardened git config overrides and `--sandbox` path containment.

### Async Background Tasks (4)
11. `task_list` — List active/exited background tasks.
12. `task_status` — Read live status and log output of a background task.
13. `task_input` — Deliver stdin bytes to a running background task.
14. `task_kill` — Terminate a background task cleanly.

### Omega Compiler-in-the-Loop & Speculative Verification (3)
15. `omc_compile` — Compile `.om` with structured diagnostics (`error_code`, `line`, `source_snippet`, `meaning`, `fix`).
16. `omc_run` — Compile and execute `.om` binary, reporting `compile_ms`, `binary_bytes`, `exit_code`, stdout/stderr, and decoded Omega runtime trap names (`102 DIV0`, `103 BOUNDS`, etc.).
17. `verify_candidates` — Compile and test up to 8 `.om` candidates plus 1 negative-control mutant in parallel; rejects vacuous tests (`vacuous_test:true`, `winner_idx:-1`) whenever the mutant passes.

### Parallel Subagents (2)
18. `spawn_subagent` — Launch an isolated `q36-chat --subagent` child with `--role`, `mode` (`read-only` or `write`), and optional detached `workspace: "worktree"` (stages and captures full patch content including new untracked files, spills diffs >16 KiB to disk before removing the worktree, and keeps the worktree on spill failure).
19. `spawn_parallel_subagents` — Fan out up to 8 concurrent `q36-chat --subagent` processes in deterministic order.

### Context, Steps & Lazy Skills (3)
20. `update_steps` — Atomic structured checklist (`pending`, `in_progress`, `done`, `skipped`, `failed`).
21. `list_skills` — Auto-discover workspace and harness `SKILL.md` frontmatter without bloating the system prompt.
22. `load_skill` — Paginated `SKILL.md` loader with traversal rejection.

### Principia, Omega Inspector & Evidentia Verification (8)
23. `omega_inspector_scan` — Static hazard scan on `.om` (`--strict`).
24. `omega_inspector_inspect` — Artifact/capsule inspection.
25. `omega_inspector_bisect` — Trace bisection with OMSC01 capsule emission.
26. `omega_inspector_verify_capsule` — Cryptographic OMSC01 capsule verification.
27. `lean_verify` — Historical replay only. The checker refuses `sorry`, `axiom`, `native_decide`, `unsafe`, and `@[implemented_by]`.
28. `collider_run` — Bounded Principia Collider execution with strict argument sanitization.
29. `principia_gate` — Checks the paper and calls `publish_bundle.sh --verify-proof` with `evp_path`. The publisher compares and independently replays the sibling `.omev2`.
30. `principia_publish` — Defaults to dry run. Supply `stem` and `evp_path`. Live publication requires explicit authorization.

## CLI Flags & REPL Commands

```text
Options:
  --url, -e <url>         Router URL (default http://127.0.0.1:18090)
  -m, --model <id|alias>  Model ID or alias (w4-mtp, swarm-4, swarm-8, w4, fp8, inkling, cpu)
  --spark-host <host>     SSH host for tunnel & Spark Lean (default spark)
  --principia-dir <dir>   Omega Principia root (default ~/workspace/omega-principia)
  -p, --prompt <text>     Single-shot non-interactive prompt
  --think / --no-think    Toggle enable_thinking (default off)
  --math                  Enable Omega Principia math & Evidentia verification mode
  --tools <scope>         all | code | math | off (default all)
  --no-tools              Disable tool schemas
  -y, --yolo              Approve all tool executions automatically
  --auto-edit             Auto-approve file edits (prompt/refuse shell)
  --sandbox               Restrict file tools to starting workspace directory
  --omega-verify          Auto-compile .om files on write_file/edit_file in-loop
  --omega-only            Enable --omega-verify and restrict writes to .om & NOTES.md
  --subagent              Non-interactive structured subagent mode
  --role <name>           Prepend role directive to system prompt
  --read-only             Enforce read-only tool dispatch
  --subagent-depth <N>    Subagent recursion depth guard (refuses spawn at >=2)
  --cwd <dir>             Chdir into <dir> before initializing workspace
  --publish-live          Allow live Zenodo minting in principia_publish
  --max-tokens <N>        Max completion tokens (default 8192)
  --max-turns <N>         Max agent tool turns (default 16)
  --compact-bytes <N>     Auto-compaction byte threshold (default 360000)
  --no-keepalive          Disable HTTP/1.1 keep-alive connection reuse
  --resume <name>         Resume saved session from .omega-harness/sessions/
  --session <name>        Auto-save session on turn completion
  --no-tunnel             Do not auto-spawn SSH tunnel
  --status, --health      Query GET /health and exit
  --models                Query GET /v1/models and exit
  --pin                   Show pinned omega-mv commit & omc sha256 from PIN
  --skills                List omega-harness skills
  -v, --version           Print version and exit
  -h, --help              Print this help and exit

REPL Commands:
  /help /health /status /models /model <id|1-N|alias> /think [on|off] /tools [all|code|math|off]
  /math [on|off] /mode [prompt|auto-edit|yolo] /verify [on|off] /max <N> /compact /save [name]
  /resume [name] /steps /clear /history /quit /exit /skills /skill <name> /pin /compile <file.om>
  /run <file.om> /inspect-scan <file.om> /inspect <file> /bisect <file> /verify-capsule <file.omp>
  /lean <file.lean> /pnp <cmd> /collide [args] /principia <stem> [tex] [proof.evp]
  /publish <stem> <proof.evp> [--live]
```

## Build, Install, Test & Benchmark

```sh
# Build all pure-OM targets (Linux AArch64 static ELF via omc; macOS ARM64 Mach-O via @ng)
sh om/build.sh all

# Atomic cross-platform install (defaults to ~/.local/bin; override with Q36_INSTALL_DIR)
Q36_INSTALL_DIR=/tmp/q36-test sh om/install.sh

# Full offline verification suite (build, purity, omega-inspector --strict, unit tests, E2E + negative controls)
sh om/tests/run.sh

# Strict static hazard scan across all .om files
OMEGA_INSPECTOR_STRICT=1 sh scripts/check-omega-inspector.sh om/src/*.om om/tests/*.om

# License & NOTICE verification
sh scripts/check-license.sh

# Tier A deterministic offline harness benchmark (writes om/bench/last_run.json)
sh om/bench/run_bench.sh

# Tier B negative control (exits 3 with "NOT_RUN: no --endpoint given")
sh om/bench/run_bench.sh --live

# Tier A + Tier B live model agentic coding benchmark (requires uncontested endpoint)
sh om/bench/run_bench.sh --live --endpoint http://127.0.0.1:18090 --model qwen3.6-35b-a3b-w4-mtp
```

## Empirical Benchmark Results

**Tier A Provenance (`MEASURED`, `VERIFIED` on NVIDIA DGX Spark, Linux `aarch64`):**
- **Committed Receipt:** `om/bench/receipt-tier-a.json` (SHA-256: `1698dedc70d9d28128ba5840f9335c85b040868375ac5aeed1405eaf25c2bc9d`)
- **Timestamp:** `2026-12-10T17:39:57Z`
- **Branch / Code Commit:** `feat/omega-harness-next-gen` @ `027f19fc4754056d70466f8068951a419904ddc0`
- **`omc` SHA-256:** `6ac2b1e7bd9b37f8800a0199960f9cb8170707d9fc58f51f3f00125a2d070173` (`om/build/.omc-linux`)
- **Binary Sizes:** `q36-chat` = `547,044` bytes (static AArch64 ELF, 0 dynamic deps), `mock-router` = `181,512` bytes, `unit-tests` = `158,500` bytes
- **macOS ARM64 (`Darwin`) Status:** Cross-platform `om/build.sh` and `om/install.sh` implemented; Darwin build/benchmark is `NOT_RUN` on this Linux host.

### Tier A — Deterministic Offline Harness Microbenchmarks (`VERIFIED`, receipt `om/bench/receipt-tier-a.json`)

| Benchmark | Measured Median | Min / Max | Key Metric / Speedup |
|---|---:|---:|---|
| **A1. Cold Startup (`q36-chat --help`, 20 runs)** | **1.600 ms** | 1.230 / 1.960 ms | **10.656x faster** than bare `node -e "process.exit(0)"` (17.050 ms median) |
| **A2. Parallel vs Serial Tools (4-way, 5 runs)** | **12.695 ms** vs 25.266 ms | par 11.560 / 15.788 ms | **1.990x** speedup (`read_file` + `grep_search` + `list_dir` + `git_status`) |
| **A2. Parallel vs Serial Tools (8-way, 5 runs)** | **13.332 ms** vs 44.824 ms | par 12.829 / 15.895 ms | **3.362x** speedup (2x each read-only tool) |
| **A2. OS Parallel Worker Fan-Out (4 x 250 ms, 3 runs)** | **250.000 ms** | 250.000 / 250.000 ms | **4.000x** speedup vs 1000 ms sequential baseline |
| **A3. Parallel Subagents (3-way, 5 runs)** | **26.547 ms** | 22.906 / 33.485 ms | **8.849 ms/subagent** amortized wall time |
| **A3. Parallel Subagents (8-way, 5 runs)** | **49.821 ms** | 43.636 / 52.198 ms | **6.228 ms/subagent** amortized wall time |
| **A4. Speculative `verify_candidates` (8 + 1 mutant, 5 runs)** | **63.085 ms** | 52.188 / 68.525 ms | **126.813 cands/s** (**142.665 compiles+runs/s**), `winner_id=c8_win`, `mutant_rejected=true` |
| **A5. 20-Turn Keep-Alive & KV Stability (5 runs)** | **79.160 ms** (3.958 ms/turn) | 8.027 / 108.970 ms | **1.082x** vs no-KA (85.622 ms, `ka_reuses=0`); KA: `ka_reuses=21`, `kv_hits=19`, `kv_misses=0` (**100.0% KV-prefix stability**) |
| **A6. 70-Turn Zero-Drop Compaction (140 msgs > 128 cap, 3 runs)** | **298.026 ms** (4.258 ms/turn) | 289.468 / 360.661 ms | `compactions=1`, `ka_reconnects=1`, zero dropped turns verified |
| **A6. 64 KiB Output Spill-to-Disk (67,200 B, 5 runs)** | **13.765 ms** | 13.594 / 14.994 ms | `67,200 / 67,200` bytes preserved verbatim on disk |

### Tier B — Live Spark GB10 Agentic Coding Evaluation (`EXERCISED`, unarchived session measurement)

- **Receipt Provenance:** Run window `2026-12-10T17:11:47Z`..`17:25:05Z` on `feat/omega-harness-next-gen` @ `5f5f21b03ca9bbd521fffe509202186888cad383`, corroborated by `~/handoffs/BOARD.md` CLAIM/RELEASE `omega-harness-p5-bench2`. The raw `om/bench/last_run.json` (gitignored) from that live run was overwritten by a subsequent Tier A rerun, so the table below is recorded as an **unarchived session measurement** rather than a committed JSON receipt. Re-running `sh om/bench/run_bench.sh --live --endpoint http://127.0.0.1:18090 --model qwen3.6-35b-a3b-w4-mtp --out <receipt.json>` on an uncontested endpoint produces a fresh JSON receipt.
- **Endpoint / Model:** `http://127.0.0.1:18090`, `qwen3.6-35b-a3b-w4-mtp` (`--think`, `--max-tokens 4096`), VFIO holder PID `254889` untouched, `NVIDIA_MODS=0`.
- **Note on `qwen3.6-35b-a3b-om2`:** Probed first; `qwen3.6-35b-a3b-om2` wraps responses in router-side ```` ```om ```` text and does not emit native OpenAI `tool_calls`. `qwen3.6-35b-a3b-w4-mtp` emits native `tool_calls` cleanly (~56–71 tok/s).
- **Arms:** **Baseline** = single-turn `--no-tools --max-turns 1` (no `--omega-verify`); **Next-Gen** = `--yolo --omega-verify --omega-only --max-turns 10` (full tools + in-loop compiler diagnostics).

| Task | Baseline (Pass / Compile / Test / Turns / Wall) | Next-Gen (Pass / Compile / Test / Turns / Wall / KV Hits) |
|---|---|---|
| `t1_prime_sum` (greenfield OM-2) | FAIL (`0/0`, 1 turn, 61.28 s) | FAIL (`0/0`, 4 turns, 155.87 s, `kv_hits=3`) |
| `t2_struct_edit` (edit existing `struct Rect`) | FAIL (`0/0`, 1 turn, 54.57 s) | **PASS** (`1/1`, 9 turns, 141.50 s, `kv_hits=8`) |
| `t3_fix_err_trap` (fix error 3 + trap 103 `BOUNDS`) | FAIL (`0/0`, 1 turn, 64.30 s) | **PASS** (`1/1`, 7 turns, 60.56 s, `kv_hits=6`) |
| `t4_multifile_patch` (read 3 files + greenfield OM-2) | FAIL (`0/0`, 1 turn, 63.80 s) | FAIL (`0/0`, 6 turns, 46.52 s, `kv_hits=5`) |
| `t5_verify_candidates` (greenfield OM-2 + mutant) | FAIL (`0/0`, 1 turn, 84.64 s) | FAIL (`0/0`, 1 turn, 59.47 s, `kv_hits=0`) |
| **Total** | **0 / 5** | **2 / 5** (**2 / 2** on existing-file OM-2 bugfix tasks) |

**Key empirical observations from Tier B:**
1. **100% live KV-prefix stability:** Across all 22 follow-up turns in Next-Gen sessions (`3 + 8 + 6 + 5`), `kv_misses=0` (`kv_hits=22/22`).
2. **Compiler-in-the-loop lift:** On `t2_struct_edit` and `t3_fix_err_trap`, single-turn Baseline scored `0/2` while Next-Gen (`--omega-verify` + `edit_file` + `omc_run`) solved both (`2/2`), fixing both compiler error 3 and runtime bounds trap 103 in `60.56 s` (faster than Baseline's failing 64.30 s attempt).
3. **Keep-alive vs live router:** `ka_reuses=0` on live `:18090` because `omega-router` currently sends `Connection: close`; when the server supports HTTP/1.1 keep-alive (Tier A5), `q36-chat` reuses sockets across all turns (`ka_reuses=21`).
4. **Greenfield OM-2 ceiling:** `qwen3.6-35b-a3b-w4-mtp` was not pretrained on seeded OM-2 syntax; without invoking `load_skill("writing-omega")` on greenfield tasks (`t1`, `t4`, `t5`), it still emits non-OM-2 idioms.
