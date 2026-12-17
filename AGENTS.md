# AGENTS.md: omega-harness

**Start with [the Omega stack guide](docs/OMEGA-STACK.md).** Use seeded Omega for implementation and math, Evidentia OMEV02 for proofs, `omega-mv/gpu/tile/` for GPU kernels and `omega-immortal` for capability lineage. Do not write new Lean kernels or publish Lean proofs. Preserve required historical checks.

Operating instructions for an agent working in this repository. Read this before editing a skill.

Omega Harness supports local Omega and four external providers: Claude, Codex, Grok and Muse. Use this list for worker selection, setup and qualification.

**Standing rules (Drake, 2026-11-11, Radicle retired 2026-11-13).** Interplane (https://interplane.io)
is the only forge and the canonical source. Clone with
`git clone https://interplane.io/projects/<repo>/repo.git`. Never push to a GitHub remote, open or update
a GitHub PR or issue, publish with `gh`, or cite a GitHub branch as current state. New work lands on
that repository's `main` with a receipt, finished only when interplane.io shows it (URL and HTTP status).
No hard caps on our own software: put a test that alarms instead.
`skills/omega-harness/SKILL.md` section 1 has both rules in full. Only Drake reverses them.

## What this repository is

Agent skills for working in Omega and the AIEN repositories: the checks that catch the mistakes agents
repeat, written as guidance an agent loads before acting. It is documentation and procedure, not a
compiler, a runtime, a gate, or evidence that any claim is true.

The skills live under `skills/<name>/SKILL.md` in the Agent Skills layout (frontmatter `name` and
`description`, then the body):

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

`examples/` holds the tested programs: each `NAME.om` with `NAME.expect` (and `NAME.stdout` when it
prints), one per trap and error code plus the common mistakes; `skills/omega-encoding/examples/` holds
more. `examples/gate.sh OMC` checks the compiler hash against `PIN` and reruns every program in
`examples/` and `skills/*/examples/`; run it after any change to an example or a language rule.

<!-- gen:examples -->
`examples/gate.sh` reruns 133 programs: 127 in `examples/` and 6 in `skills/*/examples/`.
<!-- /gen:examples -->

`PIN` is a generated replay lock imported from the selected MCP revision. `data/reference.tsv` is omega-mcp's reference data
for that pin; `tools/` holds the Omega programs that generate the guides' pin, word, error and trap
tables, example counts and skill lists (`guides.om`, `jflat.om`), the agents' instruction files from
`rules/rules.txt` (`rules.om`), the guide gate `check.sh`, the repin `regen.sh` and the installer
`install.sh`. `LICENSE` is Apache 2.0.

`coder/` is harness configuration for an Omega-only `omp` session: a TypeScript `omp` extension that
allows `.om` writes only and runs the pinned `omc` after each one, the builder of its context pack
(sections 2-11 of `omega-encoding` plus compiled examples), and a held-out eval. See `coder/README.md`.
When `omega-encoding` sections 2-11 change, rebuild the pack with `coder/build-context.sh`.

## Before you edit a skill

1. Read the skill you intend to change, and `skills/omega-harness/SKILL.md` section 6: which facts are
   generated (never edit inside a `<!-- gen:NAME -->` block; the compiler identity comes from MCP) and which
   skill absorbs a kind of prose change.
2. Check the claim against the source it cites, at the commit it names. A skill body is never its own
   authority. Follow any instruction file in the repository you are reading; `.crumb` files are
   history, not instructions (DRA-97).
3. Rewrite the prose in the same piece of work as the change that made it untrue, and delete rules the
   change made untrue instead of adding a contradicting rule. A dated observation names its compiler
   and date; a sentence that states the current pin, a current count or another repository's current
   head belongs in a generated block or nowhere.
4. If an example or expected output changed, rerun it against the pin and record what you
   observed. Never copy a predicted result into a guide.

## What these skills must not do

- Claim more than the evidence: a compile is not a run, a host run is not hardware qualification, a
  merged patch is not a deployment.
- Present a model explanation, a recalled memory or a stale skill as execution evidence.
- Invent Omega syntax or compiler limits. Check the keyword table and the compiler at the pin.
- Carry credentials, private machine addresses, home paths, SSH usernames or operator-only
  configuration. Keep those in ignored local configuration.
- Rewrite old evidence to make a new claim pass.
- Add a language, tool or vendor as part of the trusted stack. Conversion belongs to
  `aien-dev/omega-bridge`, which converts a declared subset and refuses the rest.

## Omega pins

`PIN` holds the pinned omega-mv commit and the sha256 of its `seed/out/omc`; nothing else in the
repository may type either (`tools/check.sh` fails the gate). The Spark follower qualifies compiler changes automatically.
For a manual candidate, qualify MCP first and run
`tools/regen.sh OMC [OMEGA_MCP]`. This imports the MCP lock and matching reference, then regenerates
every block. Then rerun the examples with the new compiler, rewrite any prose the new compiler made
untrue, and record what you observed with its date. Older measurements stay as dated history.

Re-check, read only, in a fresh clone:

```sh
git clone https://interplane.io/projects/omega-mv/repo.git omega-src
git -C omega-src checkout "$(sed -n 's/^omega-mv //p' PIN)"
sha256sum omega-src/seed/out/omc   # must equal the omc-sha256 line of PIN
```

## Verifying a change here

The deliverables are Markdown, the example programs in `examples/` and `skills/*/examples/`, and the
generators in `tools/`. Two gates, both with the pinned omc on Linux AArch64:

- `examples/gate.sh OMC`: every example program.
- `tools/check.sh OMC`: every generated block matches its sources, no pin or derived count is typed
  outside a block, `rules/rules.txt` is well formed and holds nothing private, and each of these
  checks fails its own negative control.

Also:

- Every relative link and file path you add or move must resolve in the checkout.
- Frontmatter `name` must equal the directory name, and `description` must say when to use the skill.
- For an example program, run it on Linux AArch64 against the pinned compiler and record the compile
  status, run status and observed bytes, plus a negative control. The recipe is in `README.md` under
  "Check the examples yourself".
- Do not run the examples on a machine where another agent holds the GPU or the live model service.
  These examples are host programs and need neither.

## Reporting

Follow `skills/omega-communication/SKILL.md`. Separate proposed, implemented, exercised, verified,
merged and deployed. A patch's READY hand-off leads with the evidence: the commands, the observed
output, the negative control, and what was not run.

## Contributing

This repository is `git clone https://interplane.io/projects/omega-harness/repo.git`, shown at
https://interplane.io/drakestapleton/omega-harness. The `aien-dev` GitHub organization is frozen
(2026-11-07) and GitHub is not a route (2026-11-11): never push, open a PR or open an issue there, and
treat its links as historical citations. A change lands on Interplane `main` with a receipt (receipts, not
approvals, 2026-11-11): rerun `examples/gate.sh` and `tools/check.sh` with the pinned omc and a
wrong-compiler control in a fresh clone of the exact head, write the landing receipt (commands,
exit codes, pins, log sha256), land it with the hive landing tools, then confirm the head on the
interplane.io page. A non-MERGE review verdict on that head stops the landing. After the landing, the
landing tools' `land-hooks.sh` `harness` hook re-installs the skills and the instruction files from the
landed head (`tools/install.sh --omc auto --rev <head>`; see its header). To report something stale without
changing it, use the existing Interplane issue route; if that route is unavailable, record it on the shared board.

Keep the attribution in `README.md` and `LICENSE` intact. Contributions follow the shared AIEN agent
rules at https://www.aienos.com/agents/RULES.md.
