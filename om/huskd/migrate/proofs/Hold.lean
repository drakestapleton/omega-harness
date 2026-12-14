-- SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-- The model starts after the pinned tools return their observations.
namespace Hold
structure Observation where
  storage : Nat
  strict : Nat
  mask : Nat
  declared : Nat
  changed : Nat
  wrong : Nat

def permitted (v : Observation) : Prop :=
  v.storage = 0 ∧ v.strict = 73 ∧ 1 ≤ v.mask ∧ v.mask ≤ 7

def declaredOnly (v : Observation) : Prop :=
  permitted v ∧ v.declared = 0 ∧ v.changed = 74 ∧ v.wrong = 74

def migration (v : Observation) : Prop :=
  v.strict = 0 ∧ v.changed = 74 ∧ v.wrong = 74

theorem disjoint (v : Observation) (h : declaredOnly v) : ¬migration v := by
  intro m
  exact absurd (h.1.2.1.symm.trans m.1) (by decide)

theorem bothMutants (v : Observation) (h : declaredOnly v) :
    v.changed = 74 ∧ v.wrong = 74 := h.2.2

theorem noStorage (v : Observation) (h : v.storage ≠ 0) : ¬declaredOnly v :=
  fun seen => h seen.1.1

theorem invalidMask (v : Observation) (h : v.mask = 0 ∨ 8 ≤ v.mask) :
    ¬permitted v := by
  rintro ⟨_,_,lo,hi⟩
  omega

theorem controlFailure (v : Observation) (bad : v.changed ≠ 74 ∨ v.wrong ≠ 74) :
    ¬declaredOnly v := by
  intro good
  obtain ⟨x,y⟩ := bothMutants v good
  exact bad.elim (· x) (· y)

theorem differentKernel (v : Observation) (h : v.strict = 75 ∨ v.strict = 85) :
    ¬permitted v := by
  rintro ⟨_,why,_⟩
  omega

theorem narrower (v : Observation) (h : declaredOnly v) :
    permitted v ∧ v.strict ≠ v.declared := by
  refine ⟨h.1, ?_⟩
  rw [h.1.2.1,h.2.1]
  decide

theorem slots (i j : Nat) (hi : i < 4096) (hj : j < 6) :
    6 * i + j < 24576 := by omega

theorem noOverlap (a b s t : Nat) (lt : a < b) (small : s < 6) :
    6 * a + s < 6 * b + t := by omega

-- Two adjacent source records have identical repository, head, path and size.
structure File where
  repo : List UInt8
  head : List UInt8
  path : List UInt8
  bytes : Nat

def aligned (x y : File) : Prop :=
  x.repo = y.repo ∧ x.head = y.head ∧ x.path = y.path ∧ x.bytes = y.bytes

theorem binding (x y : File) (ok : aligned x y) : x = y := by
  cases x
  cases y
  simp [aligned] at ok
  rcases ok with ⟨rfl,rfl,rfl,rfl⟩
  rfl

theorem differentHead (x y : File) (h : x.head ≠ y.head) : ¬aligned x y :=
  fun ok => h ok.2.1

def status (held veto pairs : Nat) : Nat :=
  if held ≠ 0 ∨ veto ≠ 0 then 76 else if pairs ≠ 0 then 78 else 0

theorem veto (n v p : Nat) (h : n > 0 ∨ v > 0) : status n v p = 76 := by
  unfold status
  split <;> omega

theorem needTest (p : Nat) (h : p > 0) : status 0 0 p = 78 := by
  simp [status, Nat.ne_of_gt h]

theorem empty (n v p : Nat) (h : status n v p = 0) :
    n = 0 ∧ v = 0 ∧ p = 0 := by
  unfold status at h
  split at h
  · contradiction
  · split at h <;> omega

theorem sample : declaredOnly ⟨0,73,4,0,74,74⟩ := by
  simp [declaredOnly, permitted]

#print axioms disjoint
#print axioms bothMutants
#print axioms noStorage
#print axioms invalidMask
#print axioms controlFailure
#print axioms differentKernel
#print axioms narrower
#print axioms slots
#print axioms noOverlap
#print axioms binding
#print axioms differentHead
#print axioms veto
#print axioms needTest
#print axioms empty
#print axioms sample
end Hold
