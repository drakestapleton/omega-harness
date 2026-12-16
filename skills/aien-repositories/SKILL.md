---
name: aien-repositories
description: "Route AIEN tasks to the canonical owning repository and authoritative architecture or roadmap docs. Use when choosing a repo or checking ownership."
---

# AIEN: Canonical Repository Routing and Ownership

Use this guide when choosing an AIEN repository, verifying where a capability lives, or making a cross-repository status claim. This is routing knowledge, not permission to publish, merge, rename repositories, access hardware, or change a live service.

**Source snapshot: 2026-12-13.** Always verify live heads, `[BARE-ONLY]` canonical repos, live loopback services, and current board tails by running `omega-live-pulse --raw` (installed from `omega-harness/om/live_pulse.om`) before quoting any commit SHA or service status.

## Distribution, Language, and Canonical Forge Policy

- **Interplane is canonical first, then GitHub sync:** Canonical first-party repositories live on Interplane (`https://interplane.io/drakestapleton/<repo>`, writable bare store `git/<repo>.git` on the host). Land and verify commits with bundled evidence on Interplane `main` first, confirm HTTP 200 on the Interplane project page, and then sync `main` to `https://github.com/drakestapleton/<repo>` where mirrored. Radicle (`rad`) is retired history.
- **Pure Seeded Omega (OM-2) first-party standard:** Both rapid prototyping and production code in first-party repositories are written in Pure Seeded Omega (`.om`) compiled with the pinned AArch64 compiler (`omega-mv/seed/out/omc`) and audited clean with `omega-inspector scan --strict`. C/gcc, Python rapid prototyping, and Node/shell hot-path scaffolding are retired in first-party repos. CUDA++ is retired; GPU paths use pure `.om` Zero-CUDA drivers and kernels.
- Read `rules/CORE_BELIEFS.md` and `docs/OMEGA-STACK.md` at the checked-out Harness revision. Compare the live stamp before trusting installed guidance.
- **Bare-only canonical repositories:** Not every canonical repository has a checked-out working tree in the workspace directory. For example, `omega-verdant` (**Omega Studio**) is maintained canonically in bare store `git/omega-verdant.git` and served on Interplane. Always inspect bare git stores via `omega-live-pulse --raw` before assuming a repo does not exist.
- **Open-source license floor:** First-party public code repositories carry `Apache-2.0 WITH LLVM-exception` plus the canonical `NOTICE` reserving Drake Stapleton's marks. Third-party upstream mirrors keep their upstream licenses untouched.

## Canonical Core Repository Routing Table (2026-12-13)

| Repository | Canonical Role & Owned Subsystems | Key Wire / Proof / Entry Points |
|---|---|---|
| `omega-mv` | Core Omega language and compiler (`omc`, `ng`), OM-1 through OM-4, Tile GPU compiler (`gpu/tile/`), Zero-CUDA GPU planners, TLS 1.3 (`om/tls`), and Omega Artisan symbolic synthesis, casting, sealing, breaker, and master gate (`A0..A2`, `A6..A9`, `A10`) | `seed/out/omc`, `tests/artisan/gate_all_a0_a10.sh`, `artisan_breaker`, `OMEV01`, `OM4C01`, `OMAR01` |
| `omega-immortal` | Omega Immortal capability contracts, protected checkpoints, refusal history and promotion | `OMUM01`, `OMIA01`, `OMPT01`, `OMGN01` |
| `omega-evidentia` | Native proof checking and dependency replay for new work and papers | `OMEV02`, `evidentia_kernel_v2 --verify-v2` |
| `omega-loom` | Pure-OM-2 `.sp2` specialist strand composition, Mobius interference, outward-rounded certification (`M0..M13`), and Omega Artisan neural weaving, landscapes, FORGE/DARN, and blind neural discovery (`A3..A5`, `A9`) | `tests/gate_all.sh`, `tests/gate_a9.sh`, `OMLOOM01`, `OMLS01`, `OMAR01` |
| `omega-mind4d` | Live 4D semantic graph engine (`OM4D02`), HTTP/SSE observatory daemon (port `18140`), and interactive Artisan Composition Surface (`/api/artisan/surface`) with Studio bridge | `OM4D02`, `:18140`, `/api/artisan/surface` |
| `omega-verdant` | **Omega Studio** desktop/HUD/WASM application, vTensor/AQM stack, and `OM4D02`/`OMLS01` Studio bridge. **Canonical bare repo (`git/omega-verdant.git`, `[BARE-ONLY]` when no workspace checkout is present)** | `git/omega-verdant.git`, `OM4D02`, `OMLS01` |
| `cortex` | Live Pure-OM-2 `CXLOG001` memory store and `Cortex Lattice` daemon (port `18080`) with semantic encoder, supersession filtering, and structured spaces (`science-atlas`, `artisan`, `aien-sources`, `aien-lessons`) | `CXLOG001`, `:18080`, `/api/cortex/` |
| `omega-helix` | Pure-OM-2 evolutionary Helix, RLVR specialist training factory, `ollm` / `q36-35b` Zero-CUDA inference, and `OLLMSP02` strand crystallization | `OLLMCK01..03`, `OLLMSP02` |
| `omega-droids` | Autonomous Pure-OM-2 droids, Omegese wire frames, Helix OMG rules, and non-English Tier-1 droid coordination | `OMDR`, `OLLMSP02` |
| `omega-principia` | Proof-carrying `OMSC01` scientific collider, Owl Library (`docs/library.json`), and Zenodo publication pipeline | `OMSC01`, `docs/library.json` |
| `omega-harness` | Cross-harness rules, skills, `omega-live-pulse` (`om/live_pulse.om`), `omega-execution-guard`, `omega-law-gate`, and `omega-receipt-lint` | `om/live_pulse.om`, `tools/check.sh`, `cli/dist/receipt-lint-cli.js` |

## Additional Ecosystem Repositories

| Area | Repositories | Owns |
|---|---|---|
| Architecture & Doctrine | `aien-architecture-mv` | `PLAN_AUTHORITY.md`, `ROADMAP.md`, `registry/MAGIC_REGISTRY.tsv`, ADRs |
| Kernel & Bare Metal | `aienux` | Bare-metal Aienux kernel, `SPARK.EFI`, scheduling, IPC, capabilities |
| Inspection | `omega-inspector` | Static `.om` hazard scanner, 672-byte `OMSC01` capsule verifier |
| Public Sites, Front Door & Edge | `aienos.com`, `interplane.io`, `sovereign-intelligence` | Public static/edge pages, Interplane forge frontend, Sovereign Intelligence front door, whole-system integration pins and releases (supersedes retired `aienix` per ADR 0045) |

Historical per-repository path notes are archived in [references/repo-dossier.md](references/repo-dossier.md). Treat `github.com/aien-dev/*` slugs and Radicle RIDs in older documents as historical provenance only.

## Working Doctrine and Status Discipline

> Weights suggest. Programs explain. Omega verifies. Physics authorizes. Evidence teaches.

- **Component code and verified receipts win** over stale READMEs, old skill snapshots, or model memory.
- **Keep evidence levels distinct:** Separate `PROPOSED`, `IMPLEMENTED`, `VERIFIED`, `QUALIFIED`, `MERGED`, and `DEPLOYED`. Never label `NOT_RUN` or `BLOCKED_HARDWARE` as `PASS`.
- **Keep GPU workload scopes distinct:** Follow `audit-receipt-linter` (`receipt-lint-cli.js`) to separate microkernel scope tags, full-workload scope tags, `XID_DELTA=0` telemetry, and blocked or unexecuted verdicts honestly.
- **Refresh live truth before acting:**
  1. Run `omega-live-pulse --raw` to inspect live canonical repo heads (including `[BARE-ONLY]` bare repos), live loopback service health (`18140`, `18080`, `18090`, `18091`), and recent `BOARD.md` / `DISCOVERY-BOARD.md` entries.
  2. Check `aien-architecture-mv/registry/MAGIC_REGISTRY.tsv` before introducing any new binary magic header.
  3. Verify external public URLs return HTTP 200 and run `receipt-lint-cli.js` before landing receipts or documentation updates.
