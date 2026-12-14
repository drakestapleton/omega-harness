# Principia article layout verification

On 14 December 2026 I checked the Antigravity article template against the [source of Paper 591](https://zenodo.org/records/25147237/files/datacenter_gpu_h2h_moe_122b_om2.tex) and [Paper 600, version 1.0.1](https://doi.org/10.5281/zenodo.25171756). The procedure is in the [Collider skill](../../skills/omega-principia-collider/SKILL.md#standing-article-format).

## Reproduce the check

On Linux AArch64, set `OMC` to the compiler identified by [PIN](../../PIN) and `PRINCIPIA_DIR` to the Principia tree at `88d8b9d55614017a67326f30a74c21c6c4210708`. The layout command reads only its argument. It needs no queue entry, credentials or network.

```sh
sh om/build.sh discovery
om/bin/discovery-safety-test
om/bin/discovery-fulfill --check-layout "$PRINCIPIA_DIR/paper/omega_strand_congruence.tex"
om/bin/discovery-fulfill --check-layout "$PRINCIPIA_DIR/paper/datacenter_gpu_h2h_moe_122b_om2.tex"
```

The safety suite passed all 20 checks, including two invocations of the layout command and edits to the actual S9 output. Papers 589, 590, 591 and 600 version 1.0.1 returned `PRINCIPIA_LAYOUT_PASS` and exit 0. The first edition of 600 from Principia revision `3ea75a22` and the earlier generated single-column article both returned 79. Missing and extra arguments returned 3. A missing file returned 4.

## Publication boundary

I ran two offline, held Collider jobs against the same synthetic evidence and the same capsule. With the new generator the job passed all nine gates and stopped on the publication hold. Substituting the previous S9 program stopped the job at `gate7_article_layout` after six passes, with detail 79 and process exit 50. Neither job produced a deposit. The capsule, CFF and Zenodo metadata were identical. I inspected both an ordinary filename and a long one in the rendered PDFs. Both fit the columns. Every real paper still requires visual inspection.

| Artifact | SHA-256 |
| --- | --- |
| Held fixture capsule | `0b4573f837e01272379630b7692dd5d652b69a4eafabaea8f7035d9a479b8ea3` |
| Held fixture TeX | `8af2541a8b8365991133d02f3441e856323e1e38c5caef05687f8ad79dee8060` |
| Held fixture PDF | `2c9eca7efdcd84826b11ef1b7def932be8a25d45de5a5be8b1f27dbac6090689` |
| Assembled publisher source | `c3e8185e625f6b840ce45664848ab8d22a4509896d99ff4d532fbd779ef8ddef` |
| Linux AArch64 publisher | `266047183e47dee80dd1aa651f95bdc135cc764fb50283bac36769609e41739c` |
| Linux AArch64 safety suite | `e939414edcc9cf56dd0b8221929e7d54a92e603816c7e5edcd669cac36a836f3` |

## Scope of verification

* The command-line builds matched the Omega MCP compiler and both binary digests at the project pin. The session's default MCP used an older pin, so I used a local MCP build at the revision in [data/SOURCE](../../data/SOURCE).
* Inspector in OM-2 mode reported `CLEAN` on all five changed discovery modules. Strict scans of the concatenated programs returned 5 on the parent and the revision. They report declarations following functions across included units, a spill and a Witt XOR warning. The additional template strings increased the declaration count. Both full programs compiled and ran.
* The same layout functions on Apple Silicon accepted all four references and rejected the earlier Paper 600 with exit 79. The native probe used compiler SHA-256 `31e72871859828e19493d7395b9c70ff52e6f318bf1a8739863536d1897e2a72`. The complete publisher ran on Linux. The Mac compiler rejected the existing Darwin `libcall` and the separate NG front end could not lower a buffer in the existing custom-file copier.
* The guide gate on parent `32a4eb5e` flagged copied compiler hashes and a matrix comment. Both builds now read the same project pin. Rebuilding the husk supervisor and rotor audit for ARM64 and x86-64 reproduced all four tracked binaries. Both scripts refused a different compiler with exit 2. The CPU rotor group check passed and the three mutants returned 71, 72 and 73.
* The examples, guide and CLI tests passed. Both the examples and guide gate rejected the wrong compiler with exit 2. The source guard checks a specific TeX convention. It cannot establish that arbitrary TeX renders correctly, that a PDF is readable or that scientific claims are valid.

## Independent check of command order

The following Lean 4.36.0 model takes the significant events through the first document terminator as input. It models the ordering requirement separately from byte recognition and rendering. I checked it with warnings treated as errors and inspected each theorem. All three reported `axioms=[propext]`, with 0 sorry and 0 native_decide. For the negative control I removed the preamble condition from `admit`. Lean rejected the proof and the example for an invalid preamble, exit 1. Evidentia has no visual rendering obligation here.

```lean
/- Independent model of Gate 7 on already recognized, significant commands.
   List ends at the first document terminator. A conflicting command at any point
   before it is represented by overrideFormat. Tokenization, the other eight
   gates, PDF rendering and human legibility are outside this result. -/
namespace PrincipiaLayout
inductive Event where
  | title | author | date | version | opening | abstractEnd | finish | overrideFormat
  deriving DecidableEq
open Event
def template : List Event :=
  [title, author, date, version, opening, abstractEnd, finish]

def consume : List Event → List Event → Bool
  | [], [] => true
  | e :: es, f :: fs => if e = f then consume es fs else false
  | _, _ => false

def admit (preamble : Bool) (stream : List Event) : Bool :=
  preamble && consume template stream

theorem consume_exact (wanted actual : List Event) :
    consume wanted actual = true ↔ wanted = actual := by
  induction wanted generalizing actual with
  | nil => cases actual <;> simp [consume]
  | cons a rest ih =>
    cases actual with
    | nil => simp [consume]
    | cons b xs =>
      by_cases h : a = b
      · subst b
        simp [consume, ih]
      · simp [consume, h]

theorem ordered (b : Bool) (s : List Event) :
    admit b s = true ↔ b = true ∧ s = template := by
  unfold admit
  rw [Bool.and_eq_true, consume_exact, eq_comm (a := template) (b := s)]

theorem no_override (b : Bool) (prefixPart suffixPart : List Event) :
    admit b (prefixPart ++ overrideFormat :: suffixPart) ≠ true := by
  intro h
  have eqn := ((ordered _ _).mp h).2
  have present : overrideFormat ∈ prefixPart ++ overrideFormat :: suffixPart := by simp
  rw [eqn] at present
  simp [template] at present

example : admit true template = true := by decide
example : admit true [author, title, date, version, opening, abstractEnd, finish] = false := by decide
example : admit false template = false := by decide

#print axioms consume_exact
#print axioms ordered
#print axioms no_override
end PrincipiaLayout
```
