/- Independent model for df_pay_starts_known_kv.
   In a fixed payload, known k means that df_pay_is_known_key accepts the
   k bytes starting at the candidate word. Space is 32 and '=' is 61.
   A loop bound is consumed before testing a byte, including the delimiter.
   This models one lookahead. It makes no assumption about the key table. -/
namespace IntakeBoundary

def reference (known : Nat → Bool) (k : Nat) : List Nat → Bool
  | [] => false
  | c :: cs =>
    if c = 32 then false
    else if c = 61 then known k
    else reference known (k+1) cs

def scan (known : Nat → Bool) (k : Nat) (bytes : List Nat) (fuel : Nat) : Option Bool :=
  match bytes, fuel with
  | [], _ => some false
  | _ :: _, 0 => none
  | c :: cs, n + 1 =>
    if c = 32 then some false
    else if c = 61 then some (known k)
    else scan known (k+1) cs n

theorem sufficient (known : Nat → Bool) (k : Nat) (bytes : List Nat) (fuel : Nat)
    (h : bytes.length ≤ fuel) :
    scan known k bytes fuel = some (reference known k bytes) := by
  induction bytes generalizing k fuel with
  | nil => cases fuel <;> rfl
  | cons c cs ih =>
    cases fuel with
    | zero => simp at h
    | succ n =>
      have hs : cs.length ≤ n := Nat.le_of_succ_le_succ h
      by_cases space : c = 32
      · simp [scan, reference, space]
      · by_cases equal : c = 61
        · simp [scan, reference, equal]
        · simp [scan, reference, space, equal, ih (k+1) n hs]

theorem loader (known : Nat → Bool) (bytes : List Nat) (start : Nat)
    (fits : bytes.length ≤ 8100) :
    scan known 0 (bytes.drop start) 8192 = some (reference known 0 (bytes.drop start)) := by
  apply sufficient
  rw [List.length_drop]
  exact Nat.le_trans (Nat.sub_le _ _) (Nat.le_trans fits (by decide))

def word (n : Nat) := List.replicate n 97 ++ [32, 61]
def noKey (_ : Nat) := false

theorem oldShort : scan noKey 0 (word 63) 64 = some false := by decide
theorem oldDigest : scan noKey 0 (word 64) 64 = none := by decide
theorem newDigest : scan noKey 0 (word 64) 8192 = some false := by decide
theorem oldEnd : scan noKey 0 (List.replicate 64 97) 64 = some false := by decide
theorem keyDetected : scan (fun n => n == 4) 0 [108,101,97,110,61] 8192 = some true := by decide
theorem unknown : scan noKey 0 [114,99,61,54,49] 8192 = some false := by decide

#print axioms sufficient
#print axioms loader
#print axioms oldShort
#print axioms oldDigest
#print axioms newDigest
#print axioms oldEnd
#print axioms keyDetected
#print axioms unknown
end IntakeBoundary
