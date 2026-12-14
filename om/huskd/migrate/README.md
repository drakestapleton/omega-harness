# Rehearsing a registry or proof change with om-huskd

Run one bounded pass over an ordered catalog of public bare Git repositories. The extended Linux build reads committed objects, prepares an inert patch, replays native proofs with two negative controls, and calls the Mind4D format reader. It leaves working trees, refs, supervisor state, credentials and the original binaries alone.

## Build and run

Run `make -C om/huskd/migrate` from the Harness root with the compiler named by `PIN`. The output is `build/huskd-migration/om-huskd`. The original lifecycle commands continue through their existing dispatcher. The additional commands are listed by `migration-help`. `make -C om/huskd/migrate macos` builds the portable indexer, planner, digest-checked reader, compatibility tool and boundary fixture generator on Apple Silicon.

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

A status never authorizes a deployment. Exit 76 alone can also signal a stale head or a failed tool pin. Check the marker before interpreting it. Directory reuse fails with 73. Wrong arguments, malformed input, unreadable files, failed Git reads, I/O errors and capacity alarms fail closed. The run writes its five input snapshots, tool identities, seven TSV outputs, a patch and a summary. Do not publish those files. They can contain public source excerpts and local operational metadata. The Git grep capture stays in an anonymous file during a cycle.

## Run the whole maintenance pass

Use `maintain` when the result needs both an explanation of each held proof and a verified Mind4D graph. This one-shot Linux command includes the rehearsal. It writes only to a new private directory and launches no scheduler. It never modifies a branch, applies a patch, installs a supervisor or writes to an existing Mind4D image.

Build the three companion binaries with `make -C tests/format_graph test` in omega-mind4d. Use `format_graph`, `om4d` and `check` from the same output directory. Supply trusted, immutable absolute paths and independently approved SHA-256 values for all five tools. The kernel and store must belong to the same Evidentia build.

```sh
timeout -k 10 640 "$HUSKD" maintain "$OLD_REG" "$NEW_REG" "$OLD_SPEC" "$NEW_SPEC" "$PUBLIC_TSV" "$KERNEL" "$KERNEL_SHA" "$GRAPH" "$GRAPH_SHA" "$RUN" "$STORE" "$STORE_SHA" "$OM4D" "$OM4D_SHA" "$CHECK" "$CHECK_SHA"
```

1. The ordinary rehearsal writes every proposed edit and a separate patch of eligible edits. The original graph verdict remains authoritative. A locally eligible pair can coexist with a hold elsewhere.
2. The parent retains the digest of `objects/catalog.tsv` while collecting the rehearsal. Its own `explain` command reopens all object copies against that digest. A complete `diagnosis.tsv` must match its status, held row count, quarantine actions, pair counts and veto bounds. A digest refusal with exit 76 and an empty report stops the run.
3. The independent reader checks `nodes.tsv` and `edges.tsv`. The new `format.om4d` must import every row exactly once. The counts in the image must match. A second import must skip every row, add nothing and preserve all bytes. Both verification calls must succeed. The image is subject to the existing file limit of less than 16 MiB.
4. The final `check-heads` child reads `qualified.tsv` and checks the selected public branches again. The parent seals the checksums and atomically renames the marker only after all children finish. These reads describe a snapshot. Check heads again before any separate use of the patch.

A successful run can still return 76 or 78. Check the completed status and both checksum files. Inspect `queue.tsv` and `diagnosis.tsv` together. A missing proof has no quarantined bytes to diagnose. The graph can therefore contain a hold even when the report has zero held objects. A verified graph records holds and grants no promotion authority.

```sh
(cd "$RUN" && cat DONE && sha256sum -c SHA256SUMS && cd objects && sha256sum -c SHA256SUMS)
```

The isolated test is `make maintenance EV="$EV" GRAPH="$GRAPH" GRAPH_PIN="$GRAPH_SHA" OM4D="$OM4D" CHECK="$CHECK"`. The Makefile supplies the tested pins for the kernel, store, Mind4D and its independent reader. It covers six catalogs, malformed reports, stale heads, reuse, mismatched pins, silent tools and an injected import failure. `make macos` also builds `protocol.mac` for standalone report checks. The portable reader checks framing, counts and disposition. Object verification belongs to `explain`.

The [native model](proofs/Maintain.evp) checks the post-import conditions and mixed fixture counts. Its [slab](proofs/Maintain.omev2) is verified directly and through Bazinga. The [independent model](proofs/Maintain.lean) covers count conservation, hold precedence, the object bound, byte equality and head equality. Tool correctness and observation of Git branches remain executable tests.

```text
lean_version: 4.36.0
sorry_count: 0
native_decide_count: 0
axioms: [propext, Classical.choice, Quot.sound]
broken_model_controls: 5/5 refuted (REFUTED_AS_EXPECTED)
```

On 14 December 2026 a current-state pass using identical input versions selected 871 of 873 public entries after the reserved-name filter. The graph had 129 formats, 837 edges and 1,000 nodes. The strict gate replayed 40 proof files and rejected both mutants of each. Twelve files in four projects stayed quarantined. The second import added no rows and left the image byte-identical. Both patches were empty.

## What is checked

* `capture` and `index` bind each repository to a commit. Only Git builtins run in those repositories. Paths and raw matches are framed separately. An explicit terminal count rejects a capture cut between projects. The index distinguishes literal declarations, ordinary source, comments, archives and reference tables. Source coverage includes Omega, unit lists, specs, tabular references, Make, shell, native proof sources and Lean. The matcher also recognizes verifier calls without a literal. It cannot discover every computed or numeric identifier.
* `plan` compares seven-column magic registries. Exact markers and domain tags must be unique. Changes to owners, widths, specification paths, domains or status trigger a hold. Any byte difference between the two supplied OMEV02 specifications holds those consumers. Pilots and unknown literals are reports. New active markers require testing.
* `stage` first recomputes the plan and checks its ordered inventory. Only an unambiguous change of a fixed-width active marker with the same domain, length, owner, path and purpose is eligible. Protected proof names, self-reversing markers and reverse collisions are excluded. The source must match a simple Omega text declaration at the recorded line in the exact Git blob. A same-file reversed trailer changes with its header. Qualified strings, domains, comments, evidence, fixtures, nonliteral references and ambiguous layouts stay untouched. The patch carries whole-file context and both SHA-256 values. A stronger hold elsewhere in a project can veto a candidate. Only try a patch in a disposable tree with one subdirectory per project, at the recorded heads.
* `audit` reads each selected proof consumer's uncompressed `.omev2` blobs from Git. It asks the pinned native kernel to forbid axioms and check the root declared at offset 64. After a pass, both a last-byte change and a wrong required root must fail with 74. The file digest and the commit supply provenance. The declared root does not establish that a particular theorem was intended. Unsupported profiles, missing artifacts, negative fixtures and policy mismatches remain visible. This gate cannot distinguish a deliberately broken fixture from an accidental break by its filename.
* `cycle` runs the stages with fixed argument packets and gives the plan and proof audit to the checked Mind4D executable. A hold outranks a stage, a test, a report and a tracked dependency. Open `queue.tsv` first, then use `plan.tsv` for paths and lines and `proofs.tsv` for kernel and mutant exits. `nodes.tsv` and `edges.tsv` are isolated graph inputs. The status describes a snapshot. There is no watcher, scheduled job, consumer-script execution, archive move or automatic commit.

The buffers alarm at their declared bounds. In particular, a catalog can contain at most 4,096 projects, each registry at most 256 markers, the combined planner inputs must fit below 16 MiB, and each checksummed output must fit below 16 MiB. The Mind4D reader enforces its own limits for nodes, edges, paths and slug storage. Use smaller complete catalogs with separate manifests when an alarm fires.

## Project isolation and rollback

Use `rehearse` in place of `cycle` to copy the held proof bytes and proposed edits into an isolated directory. It uses the same arguments and exit codes. Only a completed rehearsal provides the two manifests and a project-filtered patch. Give it a private output location on stable local storage. Keep the directory private even when the catalog itself is public.

```sh
rc=0
timeout -k 10 180 "$HUSKD" rehearse "$OLD_REG" "$NEW_REG" "$OLD_SPEC" "$NEW_SPEC" "$PUBLIC_TSV" "$KERNEL" "$KERNEL_SHA" "$GRAPH" "$GRAPH_SHA" "$RUN" || rc=$?
case "$rc" in
  0) expected=UNCHANGED ;;
  76) expected=QUARANTINE ;;
  78) expected=TEST_REQUIRED ;;
  *) exit "$rc" ;;
esac
(
  cd "$RUN" &&
  grep -Fx "OM_HUSKD_CYCLE_COMPLETE dry_run=1 status=$expected" DONE &&
  sha256sum -c SHA256SUMS &&
  cd objects && sha256sum -c SHA256SUMS
) || exit 1
```

Both commands retain raw `references.tsv`. When a rename is possible, `qualify` reads the pinned file and requires exactly one separate, unescaped `text` declaration of the registered domain. Missing or repeated tags, comments and prefixes cannot establish that match. The affected marker becomes an ordinary `source` reference in `qualified.tsv`, so planning places it on hold. A header or reversed trailer cannot also be a domain in either registry. Both commands pass the qualified rows to the planner, stager and verifier. A standalone `plan` on raw input has no access to Git and remains preliminary. Use `qualify` first. A direct `stage` with an unqualified edit fails. Discard any partial output.

Open `objects/catalog.tsv` for the repository, commit, original path, byte count and digest of each copy. The files have flat numbered names and mode 0600. Paths in the catalog are metadata. The output directory is mode 0700.

| Kind | Contents |
| --- | --- |
| QUARANTINE | Exact proof bytes from the pinned Git tree. Missing artifacts have a decision in `proofs.tsv` and no copy. |
| ORIGINAL | Source before an edit. |
| VETO | Reversible candidate excluded by a hold or test requirement anywhere in that project. |
| CANDIDATE | Reversible candidate that can proceed to consumer testing. |

The ordinary `candidate.patch` previews every qualified edit. Only `objects/eligible.patch` excludes vetoes. Each copy is read back to EOF, compared byte for byte and checked against a final-byte change or length mismatch. For every source pair the reverse transform must reproduce the saved original. The rehearsal rechecks every project head before closing the object manifest. It cannot lock the branch after that point. Revalidate the heads at use time. In a fresh disposable checkout, check the prepared patch with `git apply --check`, verify the changed bytes against the candidate, run the consumer's tests, and verify rollback against the original. Do not apply patches in a live checkout.

To recover a single copy with a digest pinned outside the run, use `"$HUSKD" copy-checked "$SHA" < "$OBJECT" > "$NEW_COPY"`. Use a fresh destination and check the exit code. The reader buffers the entire object before releasing bytes. A digest mismatch returns 76. An argument of the wrong length returns 64. A file of 16 MiB or more returns 75. Checksums detect changes relative to trusted inputs. They give no independent authority to the catalog.

A rehearsal accepts up to 4,096 proof blobs totaling at most 512 MiB and up to 8,192 queued declarations. Source files are limited to 4 MiB each and 64 MiB together. A group has at most 128 declarations. At most 20,480 payload files and 640 MiB of payload can be retained. Plan room separately for indexes, patches and manifests. As with `cycle`, provide a catalog that includes a proof consumer. An empty proof audit fails closed.

### Reproduction

Run `make qualification EV="$EV" GRAPH="$GRAPH" GRAPH_PIN="$GRAPH_SHA"` in this directory. It includes the paired and native verification suites. Fixtures cover a clean migration mixed with a held source, bad proof and missing proof, a proof-specification change, a stale head with no edits or proofs, declaration collisions, partial copies, the exact size boundary and a full rollback. The [native model](proofs/Rehearsal.evp) checks the gate premises and count identities with root `4cfb125d92f98073c32b0eb29a5b2f83c838dfaddde29f4d7cb17b47ae8962c7`. Four false terms must fail. The [Lean model](proofs/Rehearsal.lean) covers project vetoes, recovery of byte lists, domain counts and capacity bounds. See the [dependencies](proofs/rehearsal.txt). Both models assume the observations have been parsed correctly. Neither proves the Git implementation, source parser or consumer behavior.

```text
lean_version: 4.36.0
sorry_count: 0
native_decide_count: 0
axioms: [propext, Classical.choice, Quot.sound]
broken_model_controls: 7/7 refuted (REFUTED_AS_EXPECTED)
```

The 14 December 2026 trial shows why both checks matter. A proposed `OMRC01` rename encountered a mesh file with the same marker as a landing receipt and a different layout. The domain check removed the entire proposal. In a separate synthetic `OMQT01` change across 870 public pins it excluded three of eight earlier file proposals. The remaining five reversed cleanly but other references in the same repository vetoed the patch. Twelve held proof files and five pairs produced 22 verified copies. The eligible patch was empty. Nothing in the experiment moves, deletes or releases a source repository.

## Explaining quarantined proofs

Use `explain` on an already completed rehearsal to distinguish a storage error from a logical check or a policy mismatch. The command reads a pinned object catalog and every listed copy. It runs no programs from the projects. The separate native store and kernel must be trusted, immutable executables matching the two expected digests. This diagnosis can take much longer than the initial strict check, which can stop at an axiom flag.

```sh
rc=0
timeout -k 10 900 "$HUSKD" explain "$RUN/objects" "$CATALOG_SHA" "$KERNEL" "$KERNEL_SHA" "$STORE" "$STORE_SHA" < "$RUN/objects/catalog.tsv" > "$NEW_REPORT" || rc=$?
```

Use the digest of `objects/catalog.tsv` recorded by the trusted rehearsal in its outer `SHA256SUMS`. Check the original `DONE` and both checksum lists as above. Capture the output in a fresh file outside the rehearsal. Only interpret a complete report with its `END` line, a matching catalog and a corresponding exit code. On invalid input the command can return 76 without the footer. Discard that output. An output I/O error can also leave a partial file.

* Every filename must equal the next flat number, starting at `b00000.dat`. The reader checks the digest and size of **every** object, including source pairs. The candidate or veto must have the same repository, head, path and length as the preceding original. It buffers all observations before emitting any report.
* For a held proof, the native store tests storage integrity. The kernel repeats the strict verification with the recorded root and zero axioms on full headers. Only a valid storage result, strict exit 73 and a mask from 1 through 7 permit the second kernel run with the slab's own standard axiom declarations. If that succeeds, a changed last byte and a wrong root must both return 74. All modifications are to an anonymous in-memory copy.
* `DECLARED_ONLY` records precisely that second success and both rejected controls. It cannot satisfy the strict gate. `CONTROL` indicates that a mutation did not fail as required. A dash means an observation was skipped or the mask is outside the supported range. `RECHECK` means a prior hold now returns zero under the strict kernel. Inspect the original mutant results and pins before drawing conclusions.
* `SHORT`, `STORAGE`, `UNSUPPORTED`, `TYPE` and the other labels describe tool results. A `TYPE` row alone cannot identify a version mismatch. Consult the original project's pinned verifier, root and reproduction notes. A valid storage fixture need never have represented a theorem.
* Every observation remains `QUARANTINE`. Exit 76 with a complete footer means this catalog has held proofs or vetoed pairs. With neither present, exit 78 means there are candidate pairs, and 0 means the object catalog is empty. These codes describe only the copied objects. Missing proofs and other source holds may have no copies. The parent `DONE`, `proofs.tsv` and `queue.tsv` remain authoritative for the run.

Reproduce with `make diagnostic EV="$EV" GRAPH="$GRAPH" GRAPH_PIN="$GRAPH_SHA"`. Use omega-evidentia at `61ed15d6327b2b7d549f6ea6c8b55175175ea467` for the fixture set and the kernel and store pins in the Makefile. The test includes `qualification`, six held objects and two source pairs. It also verifies that a stale catalog, a wrong store pin, an unpaired record, a changed head or name, and a damaged final copy all produce no report. The portable `reason` program reads exactly six tab-separated fields (columns 6 through 11 of one report row) and returns the label and unchanged disposition. It only checks the tuple's consistency. `make macos` builds `reason.mac` as well. The [valid cases](fixtures/reasons) and [refusals](fixtures/reasons-bad) are space-delimited test vectors.

[Hold.evp](proofs/Hold.evp) checks the policy and control premises and the concrete accounting identities. Root `d3501513aefce657e63dd4aa1cacc7c23a45af54f2711d4f802c5942edcd0b65` is checked natively and via Bazinga. The [Lean model](proofs/Hold.lean) checks the separation from admission, standard mask limits, observation slots and source pair equality. It starts from the verifier's observations and assumes correctly parsed fields. The kernel, byte handling and tool invocation still require the executable tests. See the [15 dependency reports](proofs/hold.txt).

```text
lean_version: 4.36.0
sorry_count: 0
native_decide_count: 0
axioms: [propext, Classical.choice, Quot.sound]
broken_model_controls: 5/5 refuted (REFUTED_AS_EXPECTED)
```

## Rehearsing a compiler downgrade

Use `names8` when a pre-existing OM-2 program hits the older compiler's eight-byte variable limit. This is a separate compatibility test. It has no repository write path. Keep the trusted original in a read-only checkout. Work with the full assembled source *before* adding any target header. Compile and run the original with the current pin first.

```sh
"$HUSKD" names8 < unit.om > forward.map
"$HUSKD" names8-undo < unit.om > reverse.map
"$HUSKD" names8-apply < unit.om > short.om
"$HUSKD" names8-restore < unit.om 3< short.om > restored.om
cmp unit.om restored.om
```

The two maps are for inspection. The original remains essential for rollback. Two originals that differ only in a renamed variable can produce identical shortened bytes. Verify the original against the selected Git blob or assembly digest. The restore command recomputes the mapping and compares all candidate bytes, including the end of the file. An extra, missing or changed byte returns 76 with empty stdout. Only an exact match releases the original. Ignore output on any error.

The scanner reads an LF source smaller than 8 MiB with `om2` as the first directive. It finds names on text, global, constant and loop declarations, formal parameters and assignment left sides. It shortens identifiers of 9 through 63 bytes in discovery order. Repeated words share an alias. It reserves existing `hnNNNNNN` tokens even in notes and literal text, then uses unused numbers from 000000 through 008191. Notes and the quoted portion of a text declaration stay byte-identical. It refuses malformed captured names, carriage returns, NULs, more than 4,096 distinct long names and alias exhaustion with exit 65. This is a token pass on valid units. It does not validate the language or fix unrelated backend limits.

Require an identical executable from the original and candidate at the current pin and target. Compare the candidate with the independent `seed/ng/front/rename.om` output using the forward map when nonempty. Run both the intended workload and its negative controls with the legacy build. Hold any mismatch or compiler failure. The proof model assumes tokenization and a left inverse at each transformed name. It checks the resulting non-capture and rollback properties. Compiler equivalence remains an executable check.

`make names-test names-proof EV="$EV"` checks a full map, both overflow paths, a collision, changed notes, changed literals, stale content, truncation and trailing data. It rebuilds the [native model](proofs/Names.evp), checks its root directly and via Bazinga, breaks the width equation and checks [12 Lean statements](proofs/Names.lean) and two false variants. With trusted local copies of the historical compiler and independent source, `make names-legacy LEGACY_OMC="$OLD_OMC" RENAME_SRC="$MV/seed/ng/front/rename.om"` also verifies their digests and exercises the legacy executable. The ordinary tests do not need the older compiler.

In the 14 December 2026 rehearsal, 20 of 21 assembled units needed a map. All 20 matched the independent forward pass, reproduced the current executable and restored exactly. The historical compiler initially rejected all 20 with error 13. Sixteen then compiled successfully. The graph reader still returned 12, the supervisor and downloader returned 3, and chat returned 16. A separate full Forge assembly also encountered error 12. Those cases remain held. The historical build of the streaming verifier replayed seven real receipts, and its generator reproduced both ROMs and both RTL sources byte for byte.

The compatibility proof has [per-theorem dependencies](proofs/names.txt) and native root `85ec8ab99879efa98f9d8762d4d5b5f0b53df7c3ac09fb24b1f9647c1234bc1d`. The two broken cases reverse the slot ordering and accept an appended byte.

```text
lean_version: 4.36.0
sorry_count: 0
native_decide_count: 0
axioms: [propext, Classical.choice, Quot.sound]
broken_model_controls: 2/2 refuted (REFUTED_AS_EXPECTED)
```

## Verification

`make verify EV="$EV"` here rebuilds both Linux targets, scans each source and the assembled program, and checks an additional migration-only slice because the Inspector function table covers only the first 256 functions. It exercises the original usage error, a two-project patch round trip, the compiled migrated program, a stale head and malformed inputs. It reconstructs the native slab from the induction and arithmetic sources, verifies the pinned root directly and via Bazinga, and rejects the wrong-root theorem. The independent Lean check compares all 13 theorem reports against `proofs/axioms.txt` and refutes a broken gate. These are models of the edit and acceptance rules. Git, parser correctness and consumer compatibility still require executable checks.

`make paired EV="$EV" GRAPH="$GRAPH" GRAPH_PIN="$GRAPH_SHA"` also checks a stable pass, a held patch, destination reuse and an incorrect graph digest. Neither test target needs access to the production supervisor.

On 14 December 2026, a catalog pass after the companion reader landed covered 869 eligible repositories and 835 distinct dependencies. The strict kernel replayed 17 files and both mutants of each were refused. Twelve files in four projects were held. The registry and specification were unchanged, so the patch was empty. An earlier synthetic change to a fixed-width marker, before the domain check, staged eight header and two footer replacements across three projects. All eight original files were recovered byte for byte in a disposable checkout. This exercise does not change the live registry.
