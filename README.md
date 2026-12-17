# Omega Harness

**Start with [the Omega stack guide](docs/OMEGA-STACK.md).** Use seeded Omega for implementation and math, Evidentia OMEV02 for proofs, `omega-mv/gpu/tile/` for GPU kernels and `omega-immortal` for capability lineage. Do not write new Lean kernels or publish Lean proofs. Preserve required historical checks.

Agent skills for working in Omega, the language of intelligence (`.om`) powering AienOS, and in the AIEN repositories. An agent that loads these skills finds the actual source before acting, writes `.om` code that the seeded compiler accepts, runs what it builds, and reports its status without overstating it.

Skills can't make agents flawless. What these do is turn the mistakes agents keep repeating into checks they must run before they claim anything: stale syntax, guessed compiler limits, compiling without running, labeling host-only runs as qualified, and choosing the wrong repository.

<!-- gen:skills -->
37 skills, each `skills/<name>/SKILL.md`; the use column is the skill's own frontmatter `description`:

| Skill | Use |
|---|---|
| `skills/aien-repositories/SKILL.md` | Route AIEN tasks to the canonical owning repository and authoritative architecture or roadmap docs. Use when choosing a repo or checking ownership. |
| `skills/aienos-web-deploy/SKILL.md` | Build, verify, and deploy pure-Omega static pages, Ask Aien drawer, and chat gateway updates for aienos.com. Use when editing or shipping aienos.com. |
| `skills/astra-cortex/SKILL.md` | Query Astra's live Cortex store (wsp-bind-64 semantic IDs, distinguishing witnesses, Lean proof hashes, CXNEUR01 neuron bindings, and manifest integrity) strictly read-only via the Pure Seeded OM-2 astra-cortex MCP server. |
| `skills/audit-receipt-linter/SKILL.md` | Enforce 2026-11-28 audit floors (RLWE HES, ZK-STARK, Lean 4), GPU scope labels, XID telemetry, and HTTP 200 URL checks via omega-receipt-lint. |
| `skills/cortex/SKILL.md` | Query and store notes in Spark Cortex (Pure Seeded OM-2 on 127.0.0.1:18080 with live :18081 semantic encoder, incremental FTS, supersedes filtering, Company Brain, and Musical Score) for aien-sources, aien-lessons, and omega-conductor-score. |
| `skills/interplane-web-deploy/SKILL.md` | Build, verify, and deploy static and dynamic forge, galaxy, and research pages for interplane.io. Use when editing or shipping interplane.io. |
| `skills/lean-verify/SKILL.md` | Replay an existing Lean artifact only for required historical checks or an explicit independent audit. Use Evidentia OMEV02 for new proofs. |
| `skills/nvidia-gb10/SKILL.md` | Load before touching the Spark GB10 GPU: chip lock, spark-window timing, shared model service, memory guards, and bare-metal/VFIO safety. |
| `skills/omega-c-to-om-migration/SKILL.md` | Migrate legacy C modules, tools, and tests in omega-mv to pure seeded OM-2 using Spark AArch64 omc, qualifying .om replacements before retiring C. |
| `skills/omega-communication/SKILL.md` | Format Omega status claims, receipts, PR attributions, handoffs, and corrections precisely using narrow evidence labels and negative controls. |
| `skills/omega-droids/SKILL.md` | Build and run pure seeded OM-2 droids, encode and replay Helix OMG rules, and verify OLLMSP02 strand sampling, crystallization, and Spark safe drafts. |
| `skills/omega-encoding/SKILL.md` | Write, review, and explain seeded Omega (.om) syntax, types, traps, bounds, host I/O, wire layouts, and compiler errors at the current PIN. |
| `skills/omega-game-kit/SKILL.md` | Build seeded Omega games with fixed-point physics, Evidentia checks, WattCBF, replay and WebGPU or WebGL2 rendering. |
| `skills/omega-gpu-om/SKILL.md` | Start GPU kernel work in omega-mv/gpu/tile. Use for Tile IR, target emission, host controls and Blackwell GB10 integration in seeded Omega. |
| `skills/omega-handbook/SKILL.md` | Complete formal human-readable Omega handbook covering architecture, 4-strand seed bootstrap, OM-1/OM-2/OM-3, omc/ng/ΩIR, memory/effects, Zero-CUDA GPU, Helix/Hive Shield, SI stack, and gates. |
| `skills/omega-harness/SKILL.md` | Use for seeded Omega work, Evidentia OMEV02 proofs, Tile GPU kernels, Omega Immortal lineage, reproducible checks and release boundaries. |
| `skills/omega-helix-dev/SKILL.md` | Build, verify, benchmark, and release the pure-Omega omega-helix repository across macOS ARM64, DGX Spark GB10, Linux x86_64, and CI. |
| `skills/omega-helix-rlvr/SKILL.md` | Run and extend the pure seeded-Omega Proof-Carrying Evolutionary Helix and closed-loop RLVR + OLLMSP01 specialist training factory on GB10. |
| `skills/omega-inspector/SKILL.md` | Run pure seeded OM-2 causal trace auditing, minimax poset bisection, static .om hazard scanning, 672-byte OMSC01 capsule verification, and local HUD inspection via omega-inspector. |
| `skills/omega-macos-macho/SKILL.md` | Cross-compile pure Omega (.om) programs to native Apple Silicon ARM64 Mach-O binaries using Omega NG, AppKit/Foundation, and ad-hoc codesign. |
| `skills/omega-multi-target-ir/SKILL.md` | Build and verify table-driven pure OM-2 multi-target IR compilers targeting Apple Silicon, Linux ELF, WebAssembly, Vulkan SPIR-V, Xe, and SM121. |
| `skills/omega-native-math/SKILL.md` | Use native Omega for calculations and counterexamples. Replay OMEV02 proofs with Evidentia and check theorem scope, dependencies and negative controls. |
| `skills/omega-ng-simd-parallel/SKILL.md` | Compile and benchmark parallel pure-Omega compute kernels using Omega NG 128-bit AArch64 NEON SIMD and 20-core Grace workers on DGX Spark. |
| `skills/omega-physis/SKILL.md` | Build, verify, and apply the permanent Pure-OM-2 Omega Physis physical optimization engine (omega-mv/core/physis/) across physical graphs, dimensional units, Witness (W4_passive, W4_active), forward/inverse/counterfactual solvers, observer-directed elimination, Evidentia OMEV02 verification, and governed self-optimization (core/physis/self/). |
| `skills/omega-principia-collider/SKILL.md` | Prepare Principia papers with the Antigravity layout, claim-specific Evidentia OMEV02 proofs and release checks. Hold incompatible publication routes. |
| `skills/omega-si2-stack/SKILL.md` | Build and verify the pure OM-2 Sovereign Intelligence 2.0 stack: ΩIR v2 purity contracts, OMEGA-MEMO, counterfactual replay, physics, and mesh. |
| `skills/omega-turing-swarm/SKILL.md` | Run Turing gain (MDL held-out compression) scoring and matched Active vs Random Experiment Selection protocols in discovery, hypothesis-testing, or measurement-invention /swarm runs using pure seeded OM-2 turing_score.om. |
| `skills/omega-verdant-dev/SKILL.md` | Build, verify, serve, and audit the pure seeded-OM-2 omega-verdant stack across vTensor, AQM, Studio HTTP/SSE, macOS HUD, WASM SIMD, and GB10. |
| `skills/omegese-wire/SKILL.md` | Implement and route Omegese Wire frames, Trinary Doctrine trits, signed 3-digit codebook messages, R45 Omegese, and bot-wire wake hygiene. |
| `skills/pi5-omega-edge/SKILL.md` | Operate, benchmark, and harden the pure OM-2 web, TLS 1.3, and SNI edge proxy stack on Raspberry Pi 5 hub. Use before touching Pi 5 edge services. |
| `skills/spark-baremetal-efi/SKILL.md` | Build, verify, and safely USB-stage pure OM-2 bare-metal Aienux SPARK.EFI images and MacBook controllers for DGX Spark without touching UEFI NVRAM. |
| `skills/spark-h2h-benchmark/SKILL.md` | Run, verify, and package fair side-by-side LLM inference benchmarks comparing pure seeded Omega against external engines on DGX Spark GB10. |
| `skills/spark-model-serving/SKILL.md` | Operate and troubleshoot the pure OM-2 multi-model serving router, 35B/CPU servers, Open WebUI, and MacBook SSH tunnels on DGX Spark. |
| `skills/spark-q38-stress/SKILL.md` | Replay the physical Spark GB10 Qwen four-layer, eight-stream stress test and paged-attention suite and compare metrics against prior runs. |
| `skills/we-the-users/SKILL.md` | Use for signups, service terms, third-party uploads, portable copies and products that store personal data. Check consent, export and deletion. |
| `skills/writing-omega/SKILL.md` | Portable quick guide to valid .om syntax, generated word/trap/error tables, common mistakes, and tested examples at the pinned compiler. |
| `skills/yang-mills-gb10-lean/SKILL.md` | Run the GB10 lattice suite and interval checks. Consult the archived Yang Mathlib bridge for required replay only. New claims use Evidentia OMEV02. |
<!-- /gen:skills -->

The skills use the Agent Skills layout (`skills/<name>/SKILL.md` with `name` and `description` frontmatter), so any agent that reads that layout picks them up.

## Native mathematics

[Copy the agent conductor instructions](skills/omega-native-math/references/agent-conductor.md),
[copy the math instructions](skills/omega-native-math/references/instructions.md) or open the
[worked example](skills/omega-native-math/SKILL.md). Use native Omega for calculations, the
Evidentia kernel for supported proof obligations and Lean 4 as an independent check of the model.

## Human-Directed Agentic Engineering

Development follows Human-Directed Agentic Engineering (HDAE): humans define goals, architecture, constraints, acceptance criteria and stopping points; agents implement, execute checks, diagnose failures and revise within those boundaries. Human review retains responsibility for claims, acceptance and release decisions. These skills make the agent's inner loop explicit without transferring the human's authority to a model.

For the documented method and systems-software case study, see Gregory M. Kurtzer, *Ginux: Building an Independent Kernel That Runs Linux Userspace through Human-Directed Agentic Engineering* (2026), [doi:10.5281/zenodo.23682548](https://doi.org/10.5281/zenodo.23682548). Project authorship, compiler pins and historical evidence remain unchanged.

## Install

One command installs the skills from Interplane `main` and records the head it installed in
`DIR/.installed-from-omega-harness`; the same command with `--check` exits 1 when `main` has moved past
that head or an installed skill was edited:

```sh
git clone https://interplane.io/projects/omega-harness/repo.git omega-harness
omega-harness/tools/install.sh --skills ~/.agents/skills            # pick the directory for your agent
omega-harness/tools/install.sh --skills ~/.agents/skills --check    # is the installed head current?
```

`install.sh` takes `main` from that Interplane repository, so the clone only provides the script. It replaces only this repository's skills in that
directory. On a Linux AArch64 machine with an overlay (`~/.config/omega-harness/local.rules`, never
published), `tools/install.sh --omc OMC` also renders and installs the agents' instruction files that the
overlay names (`omp` `RULES.md`, Claude Code `CLAUDE.md`, Codex and home `AGENTS.md`) from
`rules/rules.txt`; after a landing on main, the landing tools' `land-hooks.sh` `harness` hook re-runs it
from the landed head.

**Interplane is the only forge (Drake, 2026-11-11).** This repository is shown at
https://interplane.io/drakestapleton/omega-harness, and its Interplane `main` is the canonical source.
Never push to a GitHub remote, open or update a GitHub PR or issue, publish with `gh`, or cite a GitHub
branch as current state. The `aien-dev` GitHub organization has been frozen since 2026-11-07; its
`github.com/aien-dev/...` links below are historical citations of the commits they name, not live
destinations. Only Drake reverses this rule.

| Agent | Skill directory |
|---|---|
| oh-my-pi (`omp`) | `~/.omp/agent/skills/` or a project's `.omp/skills/` |
| Claude Code | `~/.claude/skills/` or a project's `.claude/skills/` |
| Codex and other Agent Skills readers | `~/.agents/skills/` or a project's `.agents/skills/` |

Install into the directory your agent reads with the command above.

`omp` can also read them in place. Add the clone's `skills` directory to `skills.customDirectories` in `~/.omp/agent/config.yml`. Once installed, agents load a skill automatically when the task matches its description. In `omp` you can also invoke one directly with `/skill:omega-harness`.

## Conversion

The November 6 local Mac model experiment has explicit
[runtime receipts and an open host-language migration boundary](skills/omega-harness/SKILL.md#2-implement-in-the-actual-language).
Omega inference inside an Aienux firmware guest does not make the temporary
C++ browser adapter Omega, and firmware-hosted emulation does not establish
standalone-kernel or native Apple Silicon support. These are unmerged experiment
branches; they do not change the compiler pin or supported language.

These skills cover working in Omega itself. Conversion between Omega and other languages belongs to [`omega-bridge`](https://interplane.io/drakestapleton/omega-bridge). It converts a declared, checked subset and refuses to attempt universal conversion. You can run an MCP server in front of it if you want automated conversion, but that wrapper doesn't let it convert anything beyond that subset.

Merged [omega-bridge #32](https://github.com/aien-dev/omega-bridge/pull/32) localizes private
ABI1/ABI2 runtime symbols so independent generated translation units link without collisions.
[#33](https://github.com/aien-dev/omega-bridge/pull/33) adds conservative integer-scalar
freestanding output without pthread, mmap, heap or TLS; [#35](https://github.com/aien-dev/omega-bridge/pull/35)
extends finite aggregate frame/output pools with checked refusal. Section 2 pins main
`2efdd48cd0c7c232064d5870e77660a5a75966e1` and records host evidence and negative controls.
Merged host-exercised source is not deployment or GPU qualification.

Merged [omega-bridge #36](https://github.com/aien-dev/omega-bridge/pull/36) (merge
`2ed42c3818e72da321c3218d22d7662be607633c`, 2026-11-01) adds an explicitly pinned
`bridge-seeded` frontend for portable checked C/Python and C declarations.
Section 2 records head `3dc4a00e9966770cce58bdedb401c3b3932c35ee`, compiler and converter
hashes, canonical composition and binary32 limits, the import-free scalar profile,
and exercised differential/refusal controls. Consumer host acceptance is separately
recorded. This does not replace baseline gates or depend on a native x86 Omega compiler.

The merged [omega-mv WebAssembly backend (#787)](https://github.com/aien-dev/omega-mv/pull/787)
is a compiler backend for the existing scalar OSC IR v1 wire format, not a foreign-source
converter. Its seeded Omega writer and read-only Node oracle boundary are documented in
`omega-encoding` section 0 and `omega-harness` sections 2-3. Backend merge:
`3364a1dfd0ca50c1b82bf19ba34932d8bc10a7a9`; boolean IR prerequisite #786:
`87489da90a1a7a750fd4a7f9eeb005b1221721f6`.

The [SPIR-V backend (#804)](https://github.com/aien-dev/omega-mv/pull/804)
merged as `3a10bd29fb7debdcf2c8f5cb58680cc74cb5b1f3`: an Omega-written OpenCL Kernel
emitter, a PoCL CPU parity gate and a minimal OpenCL IL demo. `omega-harness`
section 3 records the exact exercised source, toolchain, ABI, refusal boundary
and evidence. CPU execution is not GPU or DPC++ qualification.

The Neuralese supplement ([#919](https://github.com/aien-dev/omega-mv/pull/919), merged by
train r1 #971 as `f56a372a`) keeps Omega's name and proposes model/decoder-bound
representations that decode into explicit Omega operations on the ordinary checked
path. `omega-harness` section 2 and `omega-communication` record its pin, native host
codebook evidence and trust boundary. The learned experiment is PROPOSED / NOT_RUN; the
bounded reference is MERGED and IMPLEMENTED / EXERCISED on the host, not hardware
QUALIFIED or deployed.

## Host-only NL1R diagnostics

`omega-harness` documents the separate capacity and task-conditioned experiments
under [aien-train #39](https://github.com/aien-dev/aien-train/issues/39), with exact
frozen source/compiler pins, independent judge custody, actual carrier/context
budgets and retained negative results. Constructive capacity, learned recovery,
heldout performance and production execution authority are separate claims.
These host experiments do not qualify device execution or deployment.

## Pure Seeded-Omega Terminal CLI (`om/`)

[`om/`](om/) builds `q36-chat`, a native Apple Silicon Mach-O terminal CLI compiled 100% from pure seeded Omega (`.om`) via `@ng a64 macho` (`libSystem.B.dylib` only — zero Python, zero Node, zero C/Rust):

- **Daily Chat, Swarm & Reasoning Toggle:** Connects to Spark's `omega-router` (`127.0.0.1:18090`, auto-managing an `ssh` tunnel when needed), streams SSE deltas, toggles `enable_thinking` (`--think` / `--no-think` / `/think`), and switches live across `qwen3.6-35b-a3b-w4-mtp`, `qwen3.6-35b-a3b-swarm-4`, `qwen3.6-35b-a3b-swarm-8`, `qwen3.6-35b-a3b-w4`, `qwen3.6-35b-a3b-fp8`, `inkling-2-mini`, and `omega-llm-15.8m-om2`.
- **Agentic Coding & Local Principia Math Mode (`--math`):** Drives native Qwen3.6 OpenAI `tools`/`tool_calls` round-trips for local workspace tools (`read_file`, `write_file`, `edit_file`, `list_dir`, `glob_files`, `grep_search`, `run_shell`, `omc_compile`, `omc_run`), **Omega Inspector** (`omega_inspector_scan`, `omega_inspector_inspect`, `omega_inspector_bisect`, `omega_inspector_verify_capsule`), **Lean 4** (`lean_verify`, enforcing zero `sorry`, zero `native_decide`, standard core axioms, and broken-model negative controls), **Pure-OM Collider** (`collider_run`), and **Omega Principia** publication checks (`principia_gate`, `principia_publish` defaulting strictly to `--dry-run`).

```sh
sh om/build.sh                  # compiles om/bin/{unit-tests,mock-router,q36-chat}
sh om/install.sh                # installs ~/.local/bin/q36-chat
sh om/tests/run.sh              # purity, strict omega-inspector, unit tests, mock E2E & negative controls
sh om/tests/live_e2e.sh         # live Spark :18090 verification (under ~/handoffs/BOARD.md CLAIM/RELEASE)
```

## Check the examples yourself

The examples run on Linux AArch64 hosts only. [`examples/`](examples/) holds each `NAME.om` with
`NAME.expect` (and `NAME.stdout` when it prints): every trap, one refusal per error code, the common
mistakes, the known defects, and `execenv`. `examples/gate.sh` refuses any compiler but the one pinned
in [`PIN`](PIN), then compiles and runs every program here and in `skills/*/examples/`:

<!-- gen:examples -->
`examples/gate.sh` reruns 133 programs: 127 in `examples/` and 6 in `skills/*/examples/`.
<!-- /gen:examples -->

<!-- gen:pin -->
| Pin (`PIN`) | Value |
|---|---|
| omega-mv commit | `67a26bb1be47f8f3af0eb03d22da56092f8408cf` |
| `seed/out/omc` sha256 | `6ac2b1e7bd9b37f8800a0199960f9cb8170707d9fc58f51f3f00125a2d070173` |
| reference data | `data/reference.tsv`: omega-mcp's `data/reference.json` for this pin, with 203 keyword-table entries (82 host words), 30 compiler error codes, 14 traps and 13 topics |
<!-- /gen:pin -->

```sh
git clone https://interplane.io/projects/omega-mv/repo.git omega-src
git -C omega-src checkout "$(sed -n 's/^omega-mv //p' PIN)"
sha256sum omega-src/seed/out/omc   # must equal the omc-sha256 line of PIN
examples/gate.sh omega-src/seed/out/omc
tools/check.sh omega-src/seed/out/omc   # the generated guide blocks and the rules source
```

It prints `PASS name` or `FAIL name: reason` per program and ends with a line like this one
(exit 0), `GATE FAIL ...` (exit 1), or a hash refusal (exit 2):

<!-- gen:gateline -->
```text
GATE PASS examples=133 pass=133 fail=0 omc=6ac2b1e7bd9b37f8800a0199960f9cb8170707d9fc58f51f3f00125a2d070173
```
<!-- /gen:gateline -->

The `omega-encoding` skill (section 0 and section 13) records how the pinned compiler was established,
the earlier pins and their negative controls. The [original arithmetic audit](examples/WOLFRAM.md)
is retained as dated evidence. Use the native math workflow above for new checks.

## Keeping it current

**Nothing here is maintained by hand that can be generated.** The compiler pin is written once, in
`PIN`; the pin tables, the word, error and trap tables, the example counts and the skill lists are
generated from it, from omega-mcp's reference data for that pin and from this repository, by
`tools/guides.om`, and `tools/check.sh` fails the landing when one of them is stale or typed by hand.
Repinning is editing `PIN` and running `tools/regen.sh`. The agents' standing rules are one source,
`rules/rules.txt`, rendered into each agent program's instruction file by `tools/rules.om`. What people
and agents still write is prose: explanations, method, rules and dated observations with their
evidence. When your change makes that prose untrue, rewrite it in the same piece of work and land it on
Interplane `main` with a receipt (`examples/gate.sh` and `tools/check.sh` on a fresh clone of the exact
head, the landing receipt, then the new head on https://interplane.io/drakestapleton/omega-harness).
Never push to github.com. If you can't make the change, say what is now stale. `omega-harness` section 6
has the full map. Contributions follow the
[shared AIEN agent rules](https://www.aienos.com/agents/RULES.md).

The [native GPU realization guidance](skills/omega-communication/SKILL.md#native-gpu-realization-records-2026-10-28) distinguishes quantization indexes, canonical artifact identity, session residency and independent qualification. It tracks the CUDApp #26 work without treating host fixtures or unmerged components as production admission.

Written by Drake Stapleton with AIEN agents. Apache License 2.0.
