# Omega stack for agents and authors

Use this guide when starting work, passing it to another agent, or preparing a paper. Read [Core Beliefs](../rules/CORE_BELIEFS.md) and the owning repository's gates at the revision you will use. The [standing rules](../rules/rules.txt) carry the same decisions into generated agent files. An old template, example, installed tool or prior deposit cannot set the current workflow.

| Work | Start here | Evidence to keep |
| --- | --- | --- |
| Review terms, handle uploads or design a product that stores personal data | [We the Users](../skills/we-the-users/SKILL.md) | Applicable policy links, consent scope and export or deletion checks using synthetic data. Keep personal records out of receipts. |
| Implement or calculate | Seeded Omega, [writing-omega](../skills/writing-omega/SKILL.md), [omega-encoding](../skills/omega-encoding/SKILL.md), [native math](../skills/omega-native-math/SKILL.md) | Assembled source, compiler checked against [PIN](../PIN), target, inputs, units, precision, strict Inspector scan, output, exit status and a failing control |
| Prove a claim | `omega-evidentia`, `src/evidentia_kernel_v2.om` | Exact OMEV02 bytes, theorem and dependencies, assumptions and actual axiom use, independent replay and rejected controls |
| Build a GPU kernel | `omega-mv/gpu/tile/`, [GPU guide](../skills/omega-gpu-om/SKILL.md) | Recipe, target, emitted bytes, certificate checks, oracle comparison and separate hardware receipt |
| Change a capability | Omega Immortal (`omega-immortal`) | Frozen parent, candidate, protected cases, refusal or promotion record and verified rollback |
| Physical optimization or self-optimization | `omega-mv/core/physis/`, [omega-physis](../skills/omega-physis/SKILL.md) | 7-base/affine units, orthogonal `(W4_passive, W4_active)` Witness, 32B `SEMANTIC_ID` + `OMEV02` root, `N_breakeven` / `DO_NOT_OPTIMIZE`, out-of-process `OMPS01` breaker verdict, `hw_writes=0` |
| Prepare a paper | [Principia](../skills/omega-principia-collider/SKILL.md) | Claim-to-proof mapping, native replay package, witness, controls, reviewed article and release authority |

For signups or transfers, review terms and minimize disclosure before acting. Offer a portable copy and confirm its destination. A publication approval does not cover other people's private data.

## Active compiler

Use one qualified Linux release. Resolve `PREFIX/current` once for the run. Use its
`omc`, `omega-mcp` and `harness/skills` together. The Harness [PIN](../PIN) is a
generated replay lock. Never copy a compiler hash from a guide into a configuration.

1. In the resolved directory, run `sha256sum -c SHA256SUMS.txt`. Compare the full
   compiler digest with `PIN` and the MCP response's `compiler_sha256`. Check
   [data/SOURCE](../data/SOURCE) against the MCP revision and reference digest.
   Managed sessions follow the active release between requests. If a change
   overlaps a call, resolve the release again and repeat the probe. Hold
   qualification if the hashes still disagree.
2. Run [the slot probe](../examples/om2_param_slots.om) directly and through MCP.
   Compare executable hashes and require exit 0. Require error 9 for
   [the broken case](../examples/mistake_om2_param_slots.om).
3. Retain the release's `PIN`, `SOURCE` and `SHA256SUMS.txt` alongside the target,
   command, exact source and artifact hashes, inputs, outputs and statuses. Record
   the Mac-native compiler separately. Keep old releases for their original receipts.

Publishing a changed `seed/out/omc` on omega-mv main triggers the Spark follower
on its next five-minute check. It qualifies MCP and Harness together and records
the exact hashes under `PREFIX/receipts/` before promotion. Busy windows defer
qualification. A failed gate leaves the previous release active and retries later.

On the Mac, the [sync job](../REPIN) checks Spark every five minutes and on login.
It verifies the release manifest and advances a clean maintained checkout on main
to the published Harness commit. Dirty, divergent or working branches are left alone.
Installed skill links follow that checkout. Launch MCP through the absolute
`PREFIX/current/omega-mcp` path without overrides. It drains buffered requests
before switching. A session started before live switching was installed needs
one reconnect. Use a release-specific executable for fixed historical replay. For a manual candidate use `tools/regen.sh OMC [OMEGA_MCP]` in a clean clone.
Set `OMEGA_MCP_REV` for staging. With `OMEGA_MCP_PREFIX` set, running the generator
without arguments reproduces the active release.

## Evidentia is the proof checker

Write new proofs for native replay using **OM-3** (`seed/ng/om3/om3c.om`, `OM3C01`), **OM-4** (`seed/ng/om4/cap_check.om`, `cap_exec.om`, `.om4cap`, `128 B` `OM4C01`, and a fail-closed pure-`OM-2` SHA-256 binder), and **Evidentia OMEV02** (`evidentia_kernel_v2 --no-axioms`). Do not create a new Lean kernel, generate a parallel Lean proof, or attach Lean to a new release. This includes external-facing papers. Retain old source, receipts and mandatory replay checks. Label imported evidence with its origin. An imported theorem that replays successfully establishes only the statement and assumptions actually checked.

Start in `omega-evidentia`. Read `docs/NATIVE.md` and match the compiler against the recorded pin. Write the statement and proof in a native `.evp` file. These commands exercise the included example on Linux AArch64 with a verified compiler at the indicated path.

```sh
make prove OMC="$HOME/.local/bin/omc" SOURCE=specs/native/core.evp
make check-native OMC="$HOME/.local/bin/omc"
```

On Apple Silicon the corresponding targets are `prove-macos` and `check-native-macos`. For your own claim, replace the example path with your source. Keep the source and the printed `proof.omev2` artifact together. Start without `BASE` for a fresh graph and zero axiom permissions. For a required base, record its digest, dependency closure and explicit axiom policy. The store can emit `OMEV02_ENCODED_UNCHECKED` for an invalid term. Only the kernel can admit it.

1. Write down the claim and its connection to the executable. Identify the input domain, assumptions, root declaration and dependency closure. Reject missing dependencies, unexpected axioms and mismatched digests.
2. For an axiom-free claim with the verified checker on PATH run `evidentia_kernel_v2 --verify-v2 claim.omev2 --no-axioms`. Keep the checker and file hashes, command, output and status. Independently replay the same bytes. The [native math pilot](../skills/omega-native-math/SKILL.md#native-replay) checks installation.
3. Require rejection of a tampered copy. Also test a false statement or weakened premise. A corrupt file tests integrity alone. Compile and exercise the real program separately.
4. If the native path lacks an operation or cannot encode the theorem, name the gap and leave the claim open. Preserve all required gates. Extend the native path before claiming coverage. Report unexecuted checks as `NOT_RUN`.

## Tile owns GPU kernel generation

Start with `gpu/tile/README.md` and `tilec.om` in `omega-mv`. Check the recipe in `ir.om`, scheduling in `synth.om`, and resource limits in `budget.om`. Select the actual backend. For example, GB10 uses `emit_sm121.om`. Compare against `oracle.om`, run the applicable `gate.om` controls and retain certificate failures. Extend a missing recipe in Tile before creating another generator.

Separate host emission, physical microkernel execution and full-workload results. Join the shared queue and follow [GB10 admission](../skills/nvidia-gb10/SKILL.md) before opening the device. Record the exact hardware, driver, inputs, kernel hashes and fault telemetry. Never transfer a result between chips or promote a host check to a silicon measurement.

## Omega Immortal owns capability history

Read the `omega-immortal` README and the applicable stage receipt. Identify the capability contract (`OMUM01`), interference record (`OMIA01`), pattern evidence (`OMPT01`) and promotion chain (`OMGN01`) as applicable. Preserve the immutable parent and original checkpoints. Work on a separate candidate. Compare against the same protected cases, retain sealed results and refusals, and demonstrate rollback. A lost protected case blocks promotion even when the aggregate improves. Immortal's frozen kernel and lineage checks have their own scope. They cannot certify a paper or a GPU run.

## Omega Physis owns physical optimization and self-optimization

Route physical modeling, dimensional unit algebra, orthogonal `(W4_passive, W4_active)` Witness accounting, bidirectional/counterfactual control, observer-directed physical dead-work elimination, and governed solver self-optimization through `omega-mv/core/physis/` (`core/physis/self/` for M13--M16) and the [omega-physis](../skills/omega-physis/SKILL.md) skill. Keep device and plant constants strictly in domain adapters (never in `core/physis/`), preserve frozen `watt_cbf.om` and `phys_solver.om`, require full 32-byte `SEMANTIC_ID` + `OMEV02` proof roots, refuse unprofitable specialization below `N_breakeven` (`DO_NOT_OPTIMIZE`), and enforce out-of-process `OMPS01` breaker verification (`hw_writes=0` on host CPU gates).

## Before a discovery enters a queue

Check for an existing discovery, DOI, version or interrupted upload, and run an external literature novelty check before framing any identity as new mathematics. Preserve the claim, repository revision, reproduction command and evidence locally. Check what consumes a `NEW` row before posting it. Recording a discovery and approving a live deposit are separate decisions.

**Discovery and publishing.** Keep previews and incomplete requests off the board. [Discovery fulfillment](../om/discovery/discovery_fulfill.om) requires a claim-specific source and its independently reviewed root. Include `evp=/absolute/path/Claim.evp proof_root=<64 lowercase hex digits>` in the payload. Use the replay's `slab_merkle_root`. A dry run, a missing pair of fields or a legacy proof key stops before artifact generation. Gate 6 encodes the supplied source and replays it with `--no-axioms --require-root`. A matching root identifies the certificate. Review the claim and code correspondence separately.

For an offline bundle check in Principia, place the matching `.omev2` beside the source and run `sh publish_bundle.sh --dry-run --zenodo-only <stem> proofs/Claim.evp`. It rebuilds the certificate in temporary storage, compares bytes, replays independently and includes both files in the manifest. Hold incompatible jobs. Never substitute a placeholder or requeue to bypass a hold.

For an authorized native release, verify the claim-specific proofs, run all project checks and inspect the rendered article. A valid OMSC01 capsule establishes witness integrity. It cannot prove an unrelated scientific conclusion. Verify the downloaded proof and replication archive, DOI and library links separately. Record what actually shipped.

## Check a fresh session

Compare the installed guidance with the landed Harness revision. Check the active overrides and skill links as well as the generated files. A fresh agent should route a paper to Evidentia, a GB10 operation to Tile and a capability revision to Immortal. Challenge it with a Lean-only publisher and a protected-case regression. Both must stop the affected action and preserve evidence.
