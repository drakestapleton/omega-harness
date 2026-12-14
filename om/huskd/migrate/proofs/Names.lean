-- SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-- Model the scanner after tokenization. A word is either untouched or rewritable.
-- The map and inverse satisfy the obligations checked by the fixture and oracle.
namespace LegacyNames

abbrev Bytes := List UInt8
abbrev Token := Bool × Bytes

def change (f : Bytes → Bytes) (t : Token) : Token :=
  if t.1 then (true, f t.2) else t

theorem untouched (f : Bytes → Bytes) (s : Bytes) :
    change f (false, s) = (false, s) := rfl

theorem undoWord (f g : Bytes → Bytes) (t : Token)
    (ok : t.1 = true → g (f t.2) = t.2) : change g (change f t) = t := by
  rcases t with ⟨b, s⟩
  cases b
  · rfl
  · simp only [change, ↓reduceIte]
    rw [show g (f s) = s from ok rfl]

theorem undoList (f g : Bytes → Bytes) (xs : List Token)
    (ok : ∀ t ∈ xs, t.1 = true → g (f t.2) = t.2) :
    (xs.map (change f)).map (change g) = xs := by
  induction xs with
  | nil => rfl
  | cons x xs ih =>
    simp only [List.map_cons]
    rw [undoWord f g x (ok x (by simp)), ih]
    exact fun t h => ok t (by simp [h])

theorem noCapture (f g : Bytes → Bytes) (x y : Bytes)
    (hx : g (f x) = x) (hy : g (f y) = y) (same : f x = f y) : x = y :=
  hx.symm.trans ((congrArg g same).trans hy)

theorem monotoneSlot (a next b : Nat) (step : next = a + 1) (skip : next ≤ b) :
    a < b := by omega

theorem fitsIndex (used free : Nat) (occupied : used ≤ 4096)
    (space : used + free = 8192) : 4096 ≤ free := by omega

theorem unclaimed (x : Nat) (used : Nat → Bool) (reserved : used x = true)
    (k : Nat) (fresh : used k = false) : k ≠ x := by
  intro e
  rw [e, reserved] at fresh
  contradiction

def restore (original expected candidate : Bytes) : Option Bytes :=
  if candidate = expected then some original else none

theorem restoreWhole (o e : Bytes) : restore o e e = some o := by
  simp [restore]

theorem failClosed (o e c : Bytes) (h : c ≠ e) : restore o e c = none := by
  simp [restore, h]

theorem noTrailing (o e : Bytes) (b : UInt8) : restore o e (e ++ [b]) = none := by
  apply failClosed
  intro eq
  have := congrArg List.length eq
  simp at this

theorem noTruncation (o e : Bytes) (b : UInt8) : restore o (e ++ [b]) e = none := by
  apply failClosed
  intro eq
  have := congrArg List.length eq
  simp at this

theorem mustMatch (o e c out : Bytes) (h : restore o e c = some out) :
    c = e ∧ out = o := by
  unfold restore at h
  split at h
  · exact ⟨by assumption, (Option.some.inj h).symm⟩
  · contradiction

#print axioms untouched
#print axioms undoWord
#print axioms undoList
#print axioms noCapture
#print axioms monotoneSlot
#print axioms fitsIndex
#print axioms unclaimed
#print axioms restoreWhole
#print axioms failClosed
#print axioms noTrailing
#print axioms noTruncation
#print axioms mustMatch
end LegacyNames
