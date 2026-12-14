# Rehearsing a registry or proof change with om-huskd

Run one bounded pass over an ordered catalog of public bare Git repositories. The extended Linux build reads committed objects, prepares an inert patch, replays native proofs with two negative controls, and calls the Mind4D format reader. It leaves working trees, refs, supervisor state, credentials and the original binaries alone.

## Build and run

Run `make -C om/huskd/migrate` from the Harness root with the compiler named by `PIN`. The output is `build/huskd-migration/om-huskd`. The original lifecycle commands continue through their existing dispatcher. The additional commands are listed by `migration-help`. `make -C om/huskd/migrate macos` builds just the portable indexer and planner on Apple Silicon.

Build `format_graph` in the companion omega-mind4d checkout with `make -C tests/format_graph`. Use the two absolute executable paths and the approved SHA-256 values from their build receipts. The source of the public catalog must be trusted. Supply just two tab-separated columns, the public repository name and branch name, one per line. No header. Use the same catalog order throughout the run. Never feed a private inventory. The scanner additionally excludes names and branches containing the reserved substrings pearl, crypto or private.

From the directory containing the bare repositories, with a fresh output path outside that directory, run the following command. The filenames for the old and current registry and specification are inputs. For a current-state check use the same pair twice.

```sh
timeout -k 10 180 "$HUSKD" cycle "$OLD_REG" "$NEW_REG" "$OLD_SPEC" "$NEW_SPEC" "$PUBLIC_TSV" "$KERNEL" "$KERNEL_SHA" "$GRAPH" "$GRAPH_SHA" "$RUN"
```

Only a directory with a complete `DONE` marker and matching `SHA256SUMS` is a result. A timeout, input error, digest mismatch, changed selected head, or interrupted pipeline can leave a private directory without that marker. Discard such output. Always use a new directory on retry.

| Completed status | Exit | Meaning |
|---|---|---|
| UNCHANGED | 0 | No hold, test or staged edit. Informational reports can remain. |
| QUARANTINE | 76 | At least one consumer or proof observation needs attention. |
| TEST_REQUIRED | 78 | There is staged work or a new format requires tests. |

A status never authorizes a deployment. Exit 76 alone can also signal a stale head or a failed tool pin. Check the marker before interpreting it. Directory reuse fails with 73. Wrong arguments, malformed input, unreadable files, failed Git reads, I/O errors and capacity alarms fail closed. The run writes its five input snapshots, tool identities, six TSV outputs, a patch and a summary. Do not publish those files. They can contain public source excerpts and local operational metadata. The Git grep capture stays in an anonymous file during a cycle.

## What is checked

* `capture` and `index` bind each repository to a commit. Only Git builtins run in those repositories. Paths and raw matches are framed separately. An explicit terminal count rejects a capture cut between projects. The index distinguishes literal declarations, ordinary source, comments, archives and reference tables. Source coverage includes Omega, unit lists, specs, tabular references, Make, shell, native proof sources and Lean. The matcher also recognizes verifier calls without a literal. It cannot discover every computed or numeric identifier.
* `plan` compares seven-column magic registries. Exact markers and domain tags must be unique. Changes to owners, widths, specification paths, domains or status trigger a hold. Any byte difference between the two supplied OMEV02 specifications holds those consumers. Pilots and unknown literals are reports. New active markers require testing.
* `stage` first recomputes the plan and checks its ordered inventory. Only an unambiguous change of a fixed-width active marker with the same domain, length, owner, path and purpose is eligible. Protected proof names, self-reversing markers and reverse collisions are excluded. The source must match a simple Omega text declaration at the recorded line in the exact Git blob. A same-file reversed trailer changes with its header. Qualified strings, domains, comments, evidence, fixtures, nonliteral references and ambiguous layouts stay untouched. The patch carries whole-file context and both SHA-256 values. A stronger hold elsewhere in a project can veto a candidate. Only try a patch in a disposable tree with one subdirectory per project, at the recorded heads.
* `audit` reads each selected proof consumer's uncompressed `.omev2` blobs from Git. It asks the pinned native kernel to forbid axioms and check the root declared at offset 64. After a pass, both a last-byte change and a wrong required root must fail with 74. The file digest and the commit supply provenance. The declared root does not establish that a particular theorem was intended. Unsupported profiles, missing artifacts, negative fixtures and policy mismatches remain visible. This gate cannot distinguish a deliberately broken fixture from an accidental break by its filename.
* `cycle` runs the stages with fixed argument packets and gives the plan and proof audit to the checked Mind4D executable. A hold outranks a stage, a test, a report and a tracked dependency. Open `queue.tsv` first, then use `plan.tsv` for paths and lines and `proofs.tsv` for kernel and mutant exits. `nodes.tsv` and `edges.tsv` are isolated graph inputs. The status describes a snapshot. There is no watcher, scheduled job, consumer-script execution, archive move or automatic commit.

The buffers alarm at their declared bounds. In particular, a catalog can contain at most 4,096 projects, each registry at most 256 markers, the combined planner inputs must fit below 16 MiB, and each checksummed output must fit below 16 MiB. The Mind4D reader enforces its own limits for nodes, edges, paths and slug storage. Use smaller complete catalogs with separate manifests when an alarm fires.

## Verification

`make verify EV="$EV"` here rebuilds both Linux targets, scans each source and the assembled program, and checks an additional migration-only slice because the Inspector function table covers only the first 256 functions. It exercises the original usage error, a two-project patch round trip, the compiled migrated program, a stale head and malformed inputs. It reconstructs the native slab from the induction and arithmetic sources, verifies the pinned root directly and via Bazinga, and rejects the wrong-root theorem. The independent Lean check compares all 13 theorem reports against `proofs/axioms.txt` and refutes a broken gate. These are models of the edit and acceptance rules. Git, parser correctness and consumer compatibility still require executable checks.

`make paired EV="$EV" GRAPH="$GRAPH" GRAPH_PIN="$GRAPH_SHA"` also checks a stable pass, a held patch, destination reuse and an incorrect graph digest. Neither test target needs access to the production supervisor.

On 14 December 2026, a catalog pass after the companion reader landed covered 869 eligible repositories and 835 distinct dependencies. The strict kernel replayed 17 files and both mutants of each were refused. Twelve files in four projects were held. The registry and specification were unchanged, so the patch was empty. A separate synthetic change to a fixed-width marker staged eight header and two footer replacements across three projects. All eight original files were recovered byte for byte in a disposable checkout. This exercise does not change the live registry.
