---
name: omega-principia-collider
description: "Use for new discoveries and for writing, revising or publishing Principia papers with the Antigravity template, Collider, Zenodo and Owl Library."
---

# Omega Principia Auto-Collider & Discovery Board Skill (`omega-principia-collider`)

## When to Trigger
Activate automatically whenever a task produces a **verified, never-before-documented discovery** in mathematics, physics, bare silicon, cryptography, formal verification, or Pure Seeded Omega (`OM-2`) systems engineering (for example: zero-C TLS 1.3 edge, driverless SMMUv3/VFIO BAR0 unlock, non-English Omegese droids, trillion-graph register colliders, new complexity or lattice bounds).

For existing papers, apply the article format and release checks without opening a new discovery. Skip new intake for routine bugfixes, copy edits, renames, duplicates already recorded in `~/workspace/omega-principia/docs/library.json`, or unverified prototypes.

## Standing article format

Use the Antigravity two-column article for every new or revised Omega Principia paper unless Drake requests a different format. Apply this rule to commissioned manuscripts, corrections and automatically generated articles. A layout correction stays on the original discovery and Zenodo concept.

* Start with [the LaTeX source of Paper 591](https://zenodo.org/records/25147237/files/datacenter_gpu_h2h_moe_122b_om2.tex). [Paper 600, version 1.0.1](https://doi.org/10.5281/zenodo.25171756) shows the same layout with proofs and figures. Keep `\documentclass[10pt,twocolumn]{article}`, `\usepackage[margin=0.52in]{geometry}`, centered bold title, author, AIEN (Omega Principia), ORCID, date and version. Use `\maketitle`, a first-column abstract, black numbered headings and plain page numbers. Omit custom running headers, colored headings and full-width abstracts.
* Make the S9 translator emit the final source. Fit equations, tables, figures and reproduction commands to the column. Preserve the mathematical argument, evidence boundaries, controls, references and accurate AI disclosure. Include the capsule witness values and hashes when the paper reports a stage chain.
* Run `discovery-fulfill --check-layout paper/<stem>.tex` on Spark before upload. This read-only check enforces the template in the emitted source. Gate 7 also runs it for supplied and generated translators. Fix a mismatch in S9 and regenerate the source. A requested alternate layout needs a separate review against Drake’s chosen reference.
* Compare the rendered first page with the reference. Inspect every page for clipping, overflow and illegible type. Check a known wrong layout as a negative control when changing the template. A successful build alone cannot establish a visual match.
* After an authorized release, check that Zenodo previews the exact reviewed PDF. Download and checksum the files, unpack and replay the archive, then follow the live Owl links for PDF, LaTeX, replication ZIP, Zenodo, Lean proof and reproduction guide. Verify that each opens the intended version and that the downloads match the release. Record site publication separately from the deposit.

## Step 0: Mandatory Discovery Board Intake (`~/handoffs/DISCOVERY-BOARD.md`)
Before closing a task or pivoting away from a novel discovery, **every agent MUST log it on the permanent Discovery Board** (`~/handoffs/DISCOVERY-BOARD.md`, never 24-hour rotated like `BOARD.md`) so the always-on Principia monitor droid can prepare collider runs and Zenodo publication automatically:
1. **Deduplicate first:** Check `~/handoffs/DISCOVERY-BOARD.md` and `~/workspace/omega-principia/docs/library.json` (or run `~/.local/bin/discovery-board check <stem_or_keyword>`) to confirm the discovery has never been documented or already queued.
2. **Post a `NEW` entry atomically:** Use `~/.local/bin/discovery-board post <reporter> <pillar> <stem_hint> "<claim + repo/commit/repro/evidence paths>"` (or append under `flock ~/handoffs/DISCOVERY-BOARD.md.lock`).
3. **Full schema, state machine, and droid monitor contract:** See [references/discovery-board.md](references/discovery-board.md) (`NEW` -> `TRIAGED` -> `COLLIDER_PREP` -> `GATE_PASS` -> `PUBLISHED` | `DUPLICATE` | `REJECTED`).

## Mandatory 6-Step `OMSC01` Publication Pipeline
Work inside `~/workspace/omega-principia` (Spark: `/home/drakestapleton/workspace/omega-principia`; MacBook: `/Users/drakestapleton/workspace/omega-principia`, symlinked at `~/workspace/zenodo`):

1. **`omega-inspector` Static, Causal & Capsule Audit:**
   - Audit every `.om` source file with `omega-inspector scan <file.om> --strict --json` (`rc=0` `CLEAN`), inspect discovery/run traces with `omega-inspector inspect`, and verify sealed 672-byte `.omp` capsules with `omega-inspector verify-capsule` (`rc=0` `PASS`; `rc=61` on 1-bit tamper). Use [omega-native-math](../omega-native-math/SKILL.md) for numerical and symbolic checks. Verify supported proofs with the native Evidentia kernel.
   - Persist verbatim receipts in `receipts/omega_inspector_<stem>_checks.md`.
2. **Pure-`OM-2` Witness Engine & 5-Node Bit-Exact Capsule:**
   - Write `src/omsci_<stem>.om` in pure seeded `OM-2` sealing a 672-byte `OMSC01` capsule `paper/<stem>.omp` with Goldilocks $\mathbb{F}_p$ `omh08_x0` + 10-stage digest chain and runtime negative controls (`rc=61..66`).
   - Verify bit-identical `.omp` SHA-256 across **5 independent physical nodes (`ARM64` + `x86_64`)** via `sh verify_node.sh`: Apple Silicon MacBook (`a64macos`), DGX Spark Grace (`aarch64`), Raspberry Pi 5 `hub` (`aarch64`), GitHub Actions `ubuntu-latest` (`x86linux`), and GitLab CI `x86_64` (`x86linux`).
3. **Formal Lean 4.36.0 Proof (`0 sorry`, `0 native_decide`):**
   - Write `proofs/<Stem>.lean` and verify on Spark (`~/.elan/bin/lean`) with `0 sorry`, `0 native_decide`, standard core axioms `[propext, Classical.choice, Quot.sound]`, and **`>= 3` broken-model negative controls (`neg_ctrl_*`)**.
   - Record the actual dependency list for each theorem. For example, write `axioms=[propext]` only when that is the sole dependency. For each negative control, explain what the checker rejected and keep the output.
4. **Fail-Closed Outer Translator (`S9 PUBLISH`), Claim-to-Proof Honesty & Prose Hygiene Gate:**
   - Write `src/omsci_<stem>_publish.om` emitting `paper/<stem>.tex`, `paper/<stem>.zenodo.json`, and `paper/<stem>.cff` **only** after verifying the 672-byte `.omp` capsule (`rc=61` on 1-bit tamper).
   - **Strict Claim-to-Proof & Novelty Gate:** Titles and abstracts MUST state only what is actually proved in the attached `.lean` file (no overclaiming open conjectures or unformalized facets; explicitly distinguish re-formalization of prior results from genuinely new theorems).
   - **No Stack-Exclusion Litany & Unslopped Prose in Papers (Standing Rule, Drake 2026-12-11):** Never insert defensive tool-exclusion lists (`zero CUDA, zero C, zero libc, zero PyTorch`, `zero gcc`, `zero Python`) into paper titles, abstracts, prose, or Zenodo descriptions. Unrelated tooling has nothing to do with mathematics or science; only mention removing a dependency when the paper itself is literally about Omega or specifically about removing that exact dependency. Also keep all paper prose and Zenodo descriptions unslopped: zero em-dashes (`—` or LaTeX `---`), zero en-dashes (`–` or LaTeX `--` in prose/ranges), and zero spaced prose hyphens (` - ` outside math). Use commas, colons, parentheses, or short sentences instead. Mechanically enforced by `src/omsci_paper_lint.om` inside `publish_bundle.sh` (`rc=77` for stack litany, `rc=78` for AI dashes; explicit `--allow-stack-litany` only when the paper's subject is Omega or removing those dependencies).
   - Enforce **strict sole-author first-person singular voice (`I`/`my`/`me`, zero `we`/`our`/`us`/`ourselves`)** for `Stapleton, M. Drake` (`ORCID 0009-0002-6890-7111`) with transparent `AI Tooling Disclosure` (never AI co-authors), and **`OVERFULL_HBOX: 0`** in `tectonic`.
   - Wire into `gate.sh` and `SHA256SUMS.txt` and pass `sh gate.sh`.
5. **Self-Contained Live Zenodo Preprint Publish (Zenodo-only, no alphaXiv):**
   - Run `sh publish_bundle.sh --dry-run --zenodo-only --attach <replication.zip> <stem> <proof.lean>` with the final PDF and TeX. Include any extra files with additional `--attach` flags. Verify the author, version, license, file list and checksums. For an authorized release, repeat the same command without `--dry-run`. `publish_bundle.sh` auto-attaches every cited `src/*.om` source file, generates & verifies a 100% per-record `SHA256SUMS.txt` (including `.pdf`, `.tex`, `.omp`, `.lean`, and all `.om` files), enforces `"publication_type": "preprint"`, canonical `"Stapleton, M. Drake"`, `isSupplementedBy` repo link, and automatic `actions/newversion` on revisions. Confirm HTTP 200 on the live Zenodo record.
6. **Auto-Sync the Owl *Library of Liberty* & Live Public Sites:**
   - Add the new paper to `src/omsci_library_gen.om`, `sync_library.sh`, `README.md`, and `RECEIPT.md` (`audit_metadata` YAML + `broken_model_controls`).
   - Run `sh gate.sh` and `node ~/workspace/omega-harness/cli/dist/receipt-lint-cli.js all README.md RECEIPT.md` (`0` errors, `100%` HTTP 200).
   - Land `omega-principia` on Interplane (`spark:git/omega-principia.git`) and verify the public head. Follow the project’s current release policy for any authorized mirror. Spark's `post-update` hook + 30-min `omega-library-autosync.timer` automatically run `~/.local/bin/omega-library-autosync` (`scripts/sync_library_sites.sh`) to verify live Zenodo DOIs, refresh ORCID `/papers/`, sync Forge `omega-principia`, and republish `/library/` + front-page live counts on both `interplane.io` and `www.aienos.com`.
   - If the paper originated from `~/handoffs/DISCOVERY-BOARD.md`, post the closing `PUBLISHED` transition (`doi=10.5281/zenodo.<id> omp_sha256=<hash> paper=<stem>`) via `~/.local/bin/discovery-board state <DISC_ID> PUBLISHED ...` so the monitor droid marks the item complete and never re-queues it.
