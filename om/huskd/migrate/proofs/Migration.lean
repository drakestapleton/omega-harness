-- SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-- Independent model of stage.om, audit.om and the plan framing check.
-- A snapshot supplies already parsed declarations and kernel exit codes.
namespace Migration

def replay (good payload root : Nat) : Prop :=
  good = 0 ∧ payload = 74 ∧ root = 74

theorem requireBoth {r p t : Nat} (h : replay r p t) : p = 74 ∧ t = 74 := h.2

theorem requireGood {r p t : Nat} (h : replay r p t) : r = 0 := h.1

theorem noSurvivor {r p t : Nat} (h : replay r p t) : p ≠ 0 ∧ t ≠ 0 := by
  unfold replay at h
  omega

def swap (old new v : List UInt8) : List UInt8 :=
  if v = old then new else if v = old.reverse then new.reverse else v

theorem width (old new v : List UInt8) (w : old.length = new.length) :
    (swap old new v).length = v.length := by
  unfold swap
  split
  · subst v; exact w.symm
  · split
    · subst v; simp [w]
    · rfl

theorem reversePair (old new : List UInt8) (h : old.reverse ≠ old) :
    swap old new old.reverse = new.reverse := by simp [swap, h]

theorem exactForward (old new : List UInt8) : swap new old (swap old new old) = old := by
  simp [swap]

theorem exactFooter (old new : List UInt8) (a : old.reverse ≠ old) (b : new.reverse ≠ new) :
    swap new old (swap old new old.reverse) = old.reverse := by
  rw [reversePair old new a, reversePair new old b]

theorem otherText (old new v : List UInt8) (a : v ≠ old) (b : v ≠ old.reverse) :
    swap old new v = v := by simp [swap, a, b]

theorem truncated (seen expected n : Nat) (hn : 0 < n) (h : seen + n = expected) :
    seen ≠ expected := by omega

theorem fullRows (edits : Nat) (h : edits < 8192) :
    7 * edits + 6 < 57344 := by omega

theorem segments (f : Nat) (h : f < 512) : 8 * f + 7 < 4096 := by omega

theorem wrongRoot : ¬ replay 0 74 0 := by unfold replay; decide
theorem wrongWidth : ¬ (([0, 1] : List UInt8).length = ([0] : List UInt8).length) := by decide

#print axioms requireBoth
#print axioms requireGood
#print axioms noSurvivor
#print axioms width
#print axioms reversePair
#print axioms exactForward
#print axioms exactFooter
#print axioms otherText
#print axioms truncated
#print axioms fullRows
#print axioms segments
#print axioms wrongRoot
#print axioms wrongWidth
end Migration
