-- SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-- Model the decision for one project after its observations are parsed.
-- Bytes are whole lists. No hash equality is treated as byte equality.
namespace Rehearsal
abbrev Bytes := List UInt8

inductive Mark where
  | observe
  | candidate
  | needTest
  | quarantine

def blocks : Mark → Bool
  | .observe | .candidate => false
  | .needTest | .quarantine => true

def route (marks : List Mark) (before after recovered : Bytes) : Option Bytes :=
  if marks.any blocks then none
  else if before = recovered then some after else none

theorem veto (m : Mark) (xs : List Mark) (found : m ∈ xs) (bad : blocks m = true)
    (o a r : Bytes) : route xs o a r = none := by
  have h : xs.any blocks = true := List.any_eq_true.mpr ⟨m, found, bad⟩
  simp [route, h]

theorem held (xs : List Mark) (h : Mark.quarantine ∈ xs) (o a r : Bytes) :
    route xs o a r = none := veto .quarantine xs h rfl o a r

theorem needTest (xs : List Mark) (h : Mark.needTest ∈ xs) (o a r : Bytes) :
    route xs o a r = none := veto .needTest xs h rfl o a r

theorem isolated (pre post : List Mark) (o a r : Bytes) :
    route (pre ++ Mark.quarantine :: post) o a r = none :=
  held _ (by simp) o a r

theorem committed (xs : List Mark) (o a r out : Bytes)
    (ok : route xs o a r = some out) :
    xs.any blocks = false ∧ r = o ∧ out = a := by
  unfold route at ok
  split at ok
  · contradiction
  · rename_i clean
    split at ok
    · exact ⟨Bool.eq_false_iff.mpr clean, Eq.symm (by assumption), (Option.some.inj ok).symm⟩
    · contradiction

theorem untouched (o a : Bytes) : route [.observe,.candidate] o a o = some a := by
  simp [route, blocks]

theorem truncated (xs : List Mark) (o a : Bytes) (b : UInt8) :
    route xs (o ++ [b]) a o = none := by
  have h : o ++ [b] ≠ o := by
    intro e
    have c := congrArg List.length e
    simp at c
  simp [route, h]

theorem trailing (xs : List Mark) (o a : Bytes) (b : UInt8) :
    route xs o a (o ++ [b]) = none := by
  have h : o ≠ o ++ [b] := by
    intro e
    have c := congrArg List.length e
    simp at c
  simp [route, h]

theorem swappedLast (xs : List Mark) (o a : Bytes) (b c : UInt8) (different : b ≠ c) :
    route xs (o ++ [b]) a (o ++ [c]) = none := by
  simp [route, different]

theorem copies (q a v : Nat) (hq : q ≤ 4096) (groups : a + v ≤ 8192) :
    q + 2 * (a + v) ≤ 20480 := by omega

theorem payloadCap (q s : Nat) (hq : q ≤ 536870912) (hs : s ≤ 67108864) :
    q + 2*s ≤ 671088640 := by omega

theorem slot (q g : Nat) (h : q ≤ 4096) (hg : g < 8192) :
    q + 2*g + 1 < 20480 ∧ q + 2*g + 2 - 2 = q + 2*g := by omega

theorem distinct (q a b : Nat) (h : a < b) :
    q + 2*a + 1 < q + 2*b := by omega

theorem inverseAt (f g : Bytes → Bytes) (x : Bytes) (h : g (f x) = x) :
    route [.candidate] x (f x) (g (f x)) = some (f x) := by
  simp [route, blocks, h]

-- The scanner saturates at two matches. A file with exactly one
-- matching domain may reach the ordinary project gate.
def bump (count : Nat) : Nat := if count < 2 then count + 1 else count

theorem saturated (count : Nat) :
    bump (min count 2) = min (count + 1) 2 := by
  unfold bump
  split <;> omega

theorem unique (count : Nat) : min count 2 = 1 ↔ count = 1 := by omega

def qualified (count : Nat) : Mark :=
  if min count 2 = 1 then .candidate else .quarantine

theorem requireDomain (count : Nat) (h : count ≠ 1)
    (pre post : List Mark) (o a r : Bytes) :
    route (pre ++ qualified count :: post) o a r = none := by
  have b : qualified count = .quarantine := by simp [qualified, unique, h]
  rw [b]
  exact isolated pre post o a r

theorem keepsBinding (o a : Bytes) :
    route [qualified 1] o a o = some a := by
  simp [route, qualified, blocks]

#print axioms saturated
#print axioms unique
#print axioms requireDomain
#print axioms keepsBinding
#print axioms veto
#print axioms held
#print axioms needTest
#print axioms isolated
#print axioms committed
#print axioms untouched
#print axioms truncated
#print axioms trailing
#print axioms swappedLast
#print axioms copies
#print axioms payloadCap
#print axioms slot
#print axioms distinct
#print axioms inverseAt
end Rehearsal
