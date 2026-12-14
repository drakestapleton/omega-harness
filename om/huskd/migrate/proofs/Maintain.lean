-- SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-- Independent model of the counters, disposition and final comparison.
-- Parsers, Git observations, process status and verification remain executable checks.
namespace Maintain

structure Import where
  added : Nat
  skipped : Nat

def accept (rows : Nat) (again : Bool) (r : Import) : Prop :=
  r.added + r.skipped = rows ∧
    (if again then r.added = 0 else r.skipped = 0)

theorem initial (n : Nat) (r : Import) (ok : accept n false r) :
    r.added = n ∧ r.skipped = 0 := by
  simp [accept] at ok
  omega

theorem replay (n : Nat) (r : Import) (ok : accept n true r) :
    r.added = 0 ∧ r.skipped = n := by
  simp [accept] at ok
  omega

theorem fixed (n : Nat) (a b : Import) (ha : accept n false a) (hb : accept n true b) :
    a.added = b.skipped ∧ a.skipped = b.added := by
  have := initial n a ha
  have := replay n b hb
  omega

def report (held pairs veto : Nat) : Nat :=
  if held ≠ 0 ∨ veto ≠ 0 then 76 else if pairs ≠ 0 then 78 else 0

def agree (localCode graph : Nat) : Prop :=
  (localCode = 76 → graph = 76) ∧ (localCode = 78 → graph ≠ 0)

theorem held (h p v g : Nat) (someHold : h > 0 ∨ v > 0)
    (ok : agree (report h p v) g) : g = 76 := by
  apply ok.1
  unfold report
  split <;> omega

theorem patch (h p v g : Nat) (hasPair : p > 0)
    (ok : agree (report h p v) g) : g ≠ 0 := by
  unfold report at ok
  split at ok
  · have := ok.1 rfl
    omega
  · split at ok
    · exact ok.2 rfl
    · omega

theorem noClear : agree (report 0 0 0) 76 := by
  simp [agree, report]

theorem limit (h p : Nat) (hh : h ≤ 4096) (hp : p ≤ 8192) :
    h + 2 * p ≤ 20480 := by omega

theorem uniquePairs (h a b : Nat) (eqTotals : h + 2 * a = h + 2 * b) : a = b := by
  omega

theorem mixed : report 1 4 3 = 76 ∧ 1 + 2 * 4 = 9 := by decide

def same (a b : List UInt8) : Prop :=
  a.length = b.length ∧ ∀ i (ha : i < a.length) (hb : i < b.length), a[i] = b[i]

theorem equalImage (a b : List UInt8) (check : same a b) : a = b :=
  List.ext_get check.1 (fun i ha hb => check.2 i ha hb)

theorem changed (a b : List UInt8) (different : a ≠ b) : ¬same a b :=
  fun check => different (equalImage a b check)

theorem current (before after : List (List UInt8))
    (ok : before.length = after.length)
    (matchRow : ∀ i (ha : i < before.length) (hb : i < after.length),
      same before[i] after[i]) : before = after :=
  List.ext_get ok (fun i ha hb => equalImage _ _ (matchRow i ha hb))

#print axioms initial
#print axioms replay
#print axioms fixed
#print axioms held
#print axioms patch
#print axioms noClear
#print axioms limit
#print axioms uniquePairs
#print axioms mixed
#print axioms equalImage
#print axioms changed
#print axioms current
end Maintain
