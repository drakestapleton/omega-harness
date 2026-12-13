# `rotor-audit` Specification: `W(F_4)` 4-Byte Double-Quaternion vs 8-Byte `4x4` `O(4)` Rotor Audit & Typed `ROTORLS1` Companion Surface

Status: `ACTIVE` (Milestone 2 / `EXP-AUDIT-02`)
Owning Repository: `omega-harness` (`om/rotor_audit/`)
Pinned Compiler: `/home/drakestapleton/omega-mv/seed/out/omc` (`SHA-256 6ac2b1e7bd9b37f8800a0199960f9cb8170707d9fc58f51f3f00125a2d070173`)
License: `Apache-2.0 WITH LLVM-exception`

## 1. Scope and Hard Safety Boundaries

`rotor-audit` is a 100% Pure Seeded OM-2 engine with zero C, zero `gcc`, zero Python, zero shell hot-path, and zero post-init heap allocation.

- **CPU-Only Execution Boundary:** `rotor-audit` performs zero GPU or VFIO syscalls and never touches PID `198589`, `/dev/vfio/20`, or Spark serving daemons (`:18090`, `:18091`, `:18098`, `:18097`). All `GB10_SM121_VFIO` rows are emitted strictly as `UNMEASURED` (`measurement_state = 0`, zero timing/traffic) and are never interpolated from CPU runs.
- **Zero Contamination of `OMLS01` Neural Readers:** `ROTORLS1` and `ROTOR_SURFACE_V1` are dedicated typed rotor-domain companion records. They never write to, alter, or repurpose `OMLS01` neural CE/strand-weight fields in `omega-loom` or `omega-mind4d`.
- **Cross-Target Determinism:** `build.sh` enforces `omega-inspector scan --strict` (`CLEAN`) on every `.om` file and compiles static Linux `aarch64` (`bin/rotor-audit`) and Linux `x86_64` (`bin/rotor-audit-x86_64`, verified under `qemu-x86_64`). Both binaries produce bit-identical group audits and identical Goldilocks causal trace hashes.

---

## 2. Exact `W(F_4) subset O(4)` Algebraic Encoding

The Weyl group `W(F_4)` has exact order `1,152`:
- `384` signed permutation matrices `B_4` (`Q_hat = 2Q` with entries in `{-2, 0, +2}`, `192` with `det = +1` and `192` with `det = -1`), containing all `24` elements of `S_4` including the `6` odd two-register swaps (`e_0 <-> e_1`, etc.).
- `768` dyadic half-integer Hadamard rotations (`Q = (1/2) Q_hat`, all `16` entries of `Q_hat` in `{-1, +1}`, `384` with `det = +1` and `384` with `det = -1`).
- Every matrix satisfies `Q_hat^T Q_hat = 4 I_4` (`ortho_drift = 0`) and `det(Q_hat) = 16 * det(Q) in {-16, +16}`.

### Arm A (`ARM_A_HURWITZ_2T`, Baseline Audit)
- Enumerates the `24` unit Hurwitz quaternions `2T` (scaled by `2`, `norm^2 = 4`).
- `2T x 2T / {+-1}` covers strictly `288` elements of `SO(4)` (`det = +1` only), missing `864` elements of `W(F_4)` and failing every odd `S_4` two-register swap (`s4_exact = 0`).

### Arm B (`ARM_B_DQ_4B`, Exact 4-Byte `u32` Double-Quaternion)
Bit layout of `u32`:
- `[11:0]`: `q_L` as `4 x 3-bit` two's-complement signed coordinates in `[-2..+2]` (`w=[2:0], x=[5:3], y=[8:6], z=[11:9]`).
- `[23:12]`: `q_R` as `4 x 3-bit` two's-complement signed coordinates in `[-2..+2]` (`w=[14:12], x=[17:15], y=[20:18], z=[23:21]`).
- `[24]`: coset bit `s` (`0 => q_tilde in 2*(2T)` with `norm^2 = 4`; `1 => q_tilde in sqrt(2)*(2O \ 2T)` with `norm^2 = 2`).
- `[25]`: parity bit `p` (`0 => det = +1`, `1 => det = -1`).
- `[31:26]`: zero reserved tag (`6` spare bits; total active payload `26 <= 32` bits).

Canonical double-cover representative: negate `(q_L, q_R)` iff the first non-zero coordinate of `q_L` is negative, yielding an exact `1,152 <-> 1,152` bijection with `Q_hat`.

Exact branchless composition `(q_L2, q_R2, s2, p2) * (q_L1, q_R1, s1, p1)`:
1. `p_out = p2 ^ p1`
2. Branchlessly swap `(q_L1, q_R1)` iff `p2 == 1` to obtain `(q_L1', q_R1')`
3. Exact integer Hamilton products `u_L = q_L2 * q_L1'`, `u_R = q_R2 * q_R1'`
4. `s_out = s2 ^ s1`, `k = 1 - (s2 & s1)`
5. Assert `(u & k) == 0` (exact zero remainder) on every coordinate, then `q_L_out = u_L >> k`, `q_R_out = u_R >> k`.

Exact isomorphism `Phi(q_L, q_R, s, p) -> Q_hat`:
- For column `j in {0, 1, 2, 3}`, `Q_hat[:, j] = (q_L * e_j^(p) * conj(q_R)) >> (1 - s)`, where `e_0^(p) = 1` and `e_j^(p) = (-1)^p e_j` for `j in {1, 2, 3}`.

### Arm C (`ARM_C_MAT_8B`, Exact 8-Byte `u64` `4x4` `O(4)` Matrix)
- `16 x 4-bit` two's-complement signed nibbles in `[-2..+2]`, row-major (`nibble(r, c)` at bit `(4*r + c) * 4`).
- Exact composition: `Q_hat_out = (Q_hat_2 * Q_hat_1) >> 1` with zero-remainder check on every dot product.
- Exhaustive Cayley closure verifies `Phi(compose_B(a, b)) == compose_C(Phi(a), Phi(b))` across all `1,152 x 1,152 = 1,327,104` ordered pairs (`0` mismatches, `0` remainder errors, `0` orthogonality drift).

---

## 3. Left-Acting Prefix Scan, 3 Corpora, Goldilocks Hash & Fail-Closed Mutants

- **Causal Left-Acting Scan:** `acc[0] = r[0]`, `acc[t] = r[t] * acc[t-1]` (`A (x) B = B * A`), associative and non-commutative.
- **Memory Traffic:** Reading `C * L` input rotors and writing `C * L` output rotors moves `2 * C * L * bytes_per_rotor` bytes (`8 * C * L` B for Arm B vs `16 * C * L` B for Arm C: exact `2x` memory traffic reduction).
- **3 Deterministic SHA-256 Seeded Corpora** (default `C = 64`, `L = 16,384` = `1,048,576` rotors; configurable `1 <= C <= 256`, `1 <= L <= 16,384`):
  1. `CORPUS-S4` (`corpus_id = 1`): Odd/even `S_4` register swaps (`e_0 <-> e_1`, `e_1 <-> e_2`, all 6 transpositions) and nested Dyck-4 push/pop blocks with exact inverses.
  2. `CORPUS-WF4` (`corpus_id = 2`): Unbiased rejection-sampled uniform stream across all `1,152` elements of `W(F_4)`.
  3. `CORPUS-ADVERSARIAL` (`corpus_id = 3`): Alternating `s = 0/1` coset flips, consecutive `s2 = s1 = 1` + `p2 = p1 = 1` steps, and non-axis dyadic Hadamard rotations.
- **Goldilocks Causal Trace Hash:** Exact modular arithmetic modulo `P = 2^64 - 2^32 + 1 = 18446744069414584321` folding every output `Q_hat` (`Phi(out_b)` vs `out_c`) so Arm B and Arm C match bit-for-bit across `aarch64` and `qemu-x86_64`.
- **3 Mandatory Fail-Closed Mutants:**
  - `MUT-01` (`mutant 1` / `--mut-01`): Flips scan compose order to `compose(acc, cur)` -> caught on `CORPUS-S4`, exits `71`.
  - `MUT-02` (`mutant 2` / `--mut-02`): Disables Arm B parity swap when `p2 == 1` -> caught on `CORPUS-S4`, exits `72`.
  - `MUT-03` (`mutant 3` / `--mut-03`): Forces coset shift `k = 1` unconditionally -> caught on `CORPUS-WF4` (`s2 = s1 = 1`), exits `73`.

---

## 4. Typed Companion Surface Formats (`ROTORLS1` Binary & `ROTOR_SURFACE_V1` JSON)

Zero collision with `MAGIC_REGISTRY.tsv` or `OMLS01`.

### `ROTORLS1` Binary Layout (Little-Endian)
- **Header (`64` bytes, `[0..64)`):**
  - `[0..8)`: magic `"ROTORLS1"`
  - `[8..12)`: `u32 version = 1`
  - `[12..16)`: `u32 header_bytes = 64`
  - `[16..20)`: `u32 record_stride = 160`
  - `[20..24)`: `u32 record_count` (`13` in standard CPU audit run)
  - `[24..28)`: `u32 schema_domain = 2` (`ROTORLS1_WF4_ROTOR`)
  - `[28..32)`: `u32 unmeasured_policy_code = 1` (`EXPLICIT_UNMEASURED_NEVER_INTERPOLATE`)
  - `[32..36)`: Artisan `BRAID` floor (`u16 obs = 0xf7`, `u8 wit = 0x3f`, `u8 ret = 0x07`)
  - `[36..40)`: Artisan `CAST` floor (`u16 obs = 0xb7`, `u8 wit = 0x2f`, `u8 ret = 0x0f`)
  - `[40..48)`: `u64 flags` (`bit 0 = cpu_only_run`, `bit 1 = hw_gpu_receipt_present`)
  - `[48..56)`: `u64 reserved0 = 0`
  - `[56..64)`: `u64 fnv1a_64` over `[0..56) || [64..total_bytes)`
- **Record (`160` bytes each):**
  - `[0..4)`: `u32 record_id`
  - `[4..8)`: `u32 rep_kind` (`1=ARM_A_HURWITZ_2T`, `2=ARM_B_DQ_4B`, `3=ARM_C_MAT_8B`)
  - `[8..12)`: `u32 group_order` (`288` or `1152`)
  - `[12..16)`: `u32 bytes_per_rotor` (`4` or `8`)
  - `[16..20)`: `u32 corpus_id` (`0=GROUP_AUDIT`, `1=CORPUS-S4`, `2=CORPUS-WF4`, `3=CORPUS-ADVERSARIAL`)
  - `[20..24)`: `u32 exec_target` (`1=CPU_AARCH64`, `2=CPU_QEMU_X86_64`, `3=GB10_SM121_VFIO`)
  - `[24..28)`: `u32 measurement_state` (`0=UNMEASURED`, `1=MEASURED`)
  - `[28..32)`: `u32 hw_attestation_flags` (`0` unless attested GPU receipt)
  - `[32..40)`: `u64 seq_len`
  - `[40..48)`: `u64 channels`
  - `[48..56)`: `u64 p50_us` (`0` when `UNMEASURED`)
  - `[56..64)`: `u64 bytes_moved` (`0` when `UNMEASURED`)
  - `[64..72)`: `u64 mismatch_count`
  - `[72..80)`: `u64 ortho_drift`
  - `[80..88)`: `u64 s4_exact`
  - `[88..96)`: `u64 mutants_caught_mask` (`7` = all 3 caught)
  - `[96..104)`: `u64 goldilocks_hash` (`0` when `UNMEASURED`)
  - `[104..112)`: `u64 b4_count`
  - `[112..120)`: `u64 hadamard_count`
  - `[120..128)`: `u64 p50_ns` (`0` when `UNMEASURED`)
  - `[128..160)`: `[u8; 32] hw_receipt_sha256` (all-zero unless attested live GPU hardware receipt)

### Honesty & Tamper Enforcement (`verify-surface`)
- `rc = 74` (`RC_TAMPER`): Header mismatch, size mismatch, Artisan floor mismatch, or 1-byte tamper failing FNV-1a 64-bit checksum.
- `rc = 75` (`RC_HONESTY`): Any `UNMEASURED` row claiming non-zero timing/traffic/hash, any `GB10_SM121_VFIO` row claiming `MEASURED` without header + record attestation flags and non-zero `hw_receipt_sha256`, or a `cpu_only_run` surface missing explicit `GB10_SM121_VFIO` `UNMEASURED` rows.

---

## 5. CLI Reference & Exit Codes

| Subcommand | Purpose |
|---|---|
| `verify-group` | Generate all `1,152` `W(F_4)` elements, audit `288` Hurwitz `2T` baseline, verify `1,327,104/1,327,104` Cayley closure |
| `bench <out_dir> [channels] [seq_len]` | Benchmark Arm B vs Arm C across all 3 corpora (default `64 x 16384`), verify all 3 mutants, emit `rotor_surface.rotorls1` + `rotor_surface.json` |
| `mutant <1\|2\|3>` / `--mut-01\|--mut-02\|--mut-03` | Execute fail-closed mutant check (`rc = 71/72/73`) |
| `verify-surface <file>` | Verify `ROTORLS1` checksum (`rc = 74` tamper) and honesty guard (`rc = 75`) |
| `neg-fake-gpu <file>` | Negative control: forge `MEASURED` on `GB10_SM121_VFIO` + re-sign FNV-1a, proving honesty guard refuses with `rc = 75` |
| `self-test` | Full end-to-end group, closure, scan, mutant, tamper, and honesty self-check |

| Exit Code | Constant | Meaning |
|---:|---|---|
| `0` | `RC_OK` | Success |
| `1` | `RC_FAIL` | Verification failure or uncaught mutant |
| `2` | `RC_USAGE` | Invalid CLI usage/arguments |
| `62` | `RC_IO` | Filesystem I/O failure |
| `71` | `RC_MUT01` | `MUT-01` (flipped scan compose order) caught |
| `72` | `RC_MUT02` | `MUT-02` (disabled parity swap) caught |
| `73` | `RC_MUT03` | `MUT-03` (unconditional `k = 1` shift) caught |
| `74` | `RC_TAMPER` | `ROTORLS1` format or FNV-1a checksum tamper detected |
| `75` | `RC_HONESTY` | `ROTORLS1` honesty guard violation |
