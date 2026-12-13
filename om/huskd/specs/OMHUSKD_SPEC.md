# `om-huskd` Specification: Artisan-First Unified Husk Supervisor (Pure Seeded OM-2)

Status: `ACTIVE` (Milestone 3)
Owning Repository: `omega-harness` (`om/huskd/`)
Pinned Compiler: `/home/drakestapleton/omega-mv/seed/out/omc` (`SHA-256 6ac2b1e7bd9b37f8800a0199960f9cb8170707d9fc58f51f3f00125a2d070173`)
License: `Apache-2.0 WITH LLVM-exception`

## 1. Scope and Hard Boundaries

`om-huskd` is a 100% Pure Seeded OM-2 unified mechanism supervisor with zero C, zero `gcc`, zero Python, zero shell hot-path, zero `.ko` drivers, zero Docker, and zero post-init heap allocation (`MAX_HUSKS = 16` static fixed pool).

- **CPU-Only Execution Boundary:** `om-huskd` performs zero GPU or VFIO syscalls in CPU-only mode and never touches running GPU processes, `/dev/vfio/*`, or serving ports (`:18090`, `:18098`, `:18097`).
- **TCB Isolation:** `evidentia_kernel_v2` is NEVER vendored into `om-huskd`. All proof verification invokes the standalone network-free `~/.local/bin/evidentia_kernel_v2 --verify-v2 <slab> --no-axioms --require-root <hex>` binary via raw `fork` + `execenv`.
- **Bazinga Persistence Reuse:** Durable promotion (`OMZG01` kind `4`) and refusal tuple (`OMZG01` kind `5`) persistence invokes standalone `/home/drakestapleton/workspace/bazinga/bin/zinga` (`admit` + `verify`) via raw `fork` + `execenv`.
- **Cross-Target Portability:** `build.sh` compiles native Linux `aarch64` (`bin/om-huskd`) and Linux `x86_64` (`bin/om-huskd-x86_64`, testable under `qemu-x86_64`) via pinned `omc`. Apple Silicon `a64macos` Mach-O is intentionally omitted from the Linux `/proc/meminfo` build because macOS requires a dedicated `vm_statistics64` / `libSystem` platform layer (`omc` emits Linux ELF; Mach-O requires `@ng a64 macho` + macOS runtime testing).

---

## 2. Reused Canonical Formats vs. Internal Husk-Local Structs

Zero collisions with `aien-architecture-mv/registry/MAGIC_REGISTRY.tsv`:

### Reused Registered Formats (Normative External Specs)
- `OM4C01` (`OM4C01-CAPABILITY-V1`, 128B): `omega-mv/spec/omegese-om4.md`
- `OMAR01` (Artisan Recipe Capsule, 128B): `omega-mv/spec/omega-artisan-a0.md` and `omega-mv/spec/artisan-ops.tsv`
- `OMEV02` (`OMEV02-SLAB-V1`): Verified exclusively by standalone `evidentia_kernel_v2 --verify-v2 --no-axioms --require-root`
- `OMEV01` (`OMEV01-KERNEL-V1`): Never accepted unbridged; only accepted under `proof_mode=1` with a root-signed `HUSKBR1` correspondence attestation AND verified `OMEV02` bridge slab
- `OMWN01` (`OMWN01-WITNESS-V1`): 4-channel Witness `(P, N, R_alg, R_trunc)` and 8-bit `ObserverMask` semantics preserved across adapters and `HUSKNR1` Neuralese packets
- `OMZG01` / `OMZA01` / `OMRC01`: Bazinga append-only signed ledger and 512B signed receipt capsule verified by `bin/zinga`

### Internal Husk-Local Structs (Non-Colliding `HUSK*` Magic Headers)
None of these use an `OM*` registry prefix (in particular, `OMDH01` is already registered to `omega-halo`, so `.omdh` files carry magic `"HUSKDH1\0"`):

| Magic | Size | File / Role | Integrity & Signature |
|---|---:|---|---|
| `"HUSKST1\0"` | `8448 B` | `<state_dir>/huskd.state` (256B header + `16 x 512B` static slots) | `SHA256("HUSKST1-SEAL-V1\0" \|\| hdr[0..224) \|\| slots[0..8192))` + atomic tmp/fsync/rename |
| `"HUSKBD1\0"` | `320 B` | Authenticated Binding Capsule | `Ed25519(root_sk, "HUSKBD1-SIG-V1\0" \|\| cap[0..256))` |
| `"HUSKBR1\0"` | `192 B` | `OMEV01 -> OMEV02` Correspondence Attestation | `Ed25519(root_sk, "HUSKBR1-SIG-V1\0" \|\| cap[0..128))` |
| `"HUSKDH1\0"` | `512 B` | `<state_dir>/history/<sha256>.omdh` Discovery History Record | `Ed25519(root_sk, "HUSKDH1-SIG-V1\0" \|\| rec[0..384))` + `SHA256("HUSKDH1-SEAL-V1\0" \|\| rec[0..448))` + content-addressed filename + read-back verification |
| `"HUSKNR1\0"` | `128 B` | Neuralese numerical handoff transport packet | FNV-1a 64-bit checksum over `[0..120)` + `SHA-256` lineage |

---

## 3. Five Mechanism Execution Adapters (`adapter_kind` 1..5)

| Value | Enum | Responsibility |
|---:|---|---|
| `1` | `ARTISAN_COMP` | Verified Artisan compositions (`FORGE`/`CAST`/`BRAID`/`WEAVE` + all 13 canonical opcodes) |
| `2` | `NEURAL_MECH` | Bounded neural mechanisms (`GB10_156M` / `CPU_15.8M` CPU-mode numerical contracts preserving `OM4C01`/`OMWN01`) |
| `3` | `BOUNDED_INFER` | Bounded inference (`q36-35b` / `ollm`) strictly under declared capability and cost ceilings |
| `4` | `NATIVE_OM` | Independently verified native `.om` compiled ELF workers executed via raw `fork` + `execenv` after on-disk SHA-256 verification |
| `5` | `NEURALESE` | Internal numerical representation (`HUSKNR1`) transport and chaining between admitted reasoning passes |

---

## 4. Authenticated Binding Capsule (`HUSKBD1\0`, 320 Bytes)

Little-endian binary layout:
- `[0..8)`: magic `"HUSKBD1\0"`
- `[8..12)`: `u32 version = 1`
- `[12..16)`: `u32 adapter_kind` (`1..5`)
- `[16..20)`: `u32 proof_mode` (`0 = OMEV02_NATIVE`, `1 = OMEV01_BRIDGED`)
- `[20..24)`: `u32 exclusive_flag` (`0 = shared/WEAVE`, `1 = EXCLUSIVE_SOLO`)
- `[24..32)`: `u64 weave_state_mask` (writable state bitmask checked for disjointness across co-resident `HOT`/`DRAIN` slots)
- `[32..40)`: `u64 slab_bytes`
- `[40..48)`: `u64 kv_bytes`
- `[48..56)`: `u64 scratch_bytes`
- `[56..64)`: `u64 neuralese_bytes`
- `[64..72)`: `u64 cost_ceiling_ns` (`> 0`)
- `[72..80)`: `u64 reserved` (`0`)
- `[80..112)`: `[u8; 32] artifact_sha256` (actual executable/weight file verified on disk before `mmap` or `execenv`)
- `[112..144)`: `[u8; 32] om4c01_sha256`
- `[144..176)`: `[u8; 32] omar01_sha256`
- `[176..208)`: `[u8; 32] expected_proof_root_sha256`
- `[208..240)`: `[u8; 32] signer_pk` (must equal `state.root_pk`)
- `[240..256)`: `[u8; 16] reserved2` (`0`)
- `[256..320)`: `[u8; 64] binding_sig` (`Ed25519(root_sk, "HUSKBD1-SIG-V1\0" || cap[0..256))`)

---

## 5. Canonical 13-Opcode `OMAR01` & `OM4C01` Gate

Every registered mechanism MUST satisfy both full `OM4C01` validation (`object_mask == 0x03ff`, `field_mask == 0x3fff`, `self_cert == 0` / `(receiver_verified & 0x80) == 0`, `claim_tier <= evidence_tier`, `claimed_domain_hi <= tested_domain_hi`, `(retention_flags & 0x02) != 0`, `(parent_bits & ~cand_bits) == 0`) AND exact per-opcode `OMAR01` validation matching `omega-mv/spec/artisan-ops.tsv`:

| Op | Name | Arity | Flags (`ord \| st<<1`) | `obs_mask_req` | `witness_req` | `retention_mode` | `failure_code` |
|---:|---|---|---|---|---|---|---:|
| `1` | `WEAVE` | `2..8` | `0` | `0xb7 (183)` | `0x3f (63)` | `0x07 (7)` | `81` |
| `2` | `BRAID` | `2..8` | `1` | `0xf7 (247)` | `0x3f (63)` | `0x07 (7)` | `82` |
| `3` | `KNIT` | `2..4` | `3` | `0xff (255)` | `0x3f (63)` | `0x07 (7)` | `83` |
| `4` | `CROCHET` | `1..2` | `3` | `0xf7 (247)` | `0x3f (63)` | `0x07 (7)` | `84` |
| `5` | `FORGE` | `1..2` | `0` | `0xf5 (245)` | `0x2f (47)` | `0x0f (15)` | `85` |
| `6` | `TEMPER` | `1..2` | `3` | `0xff (255)` | `0x2f (47)` | `0x0f (15)` | `86` |
| `7` | `ALLOY` | `2..6` | `0` | `0xff (255)` | `0x3f (63)` | `0x0f (15)` | `87` |
| `8` | `CAST` | `1..2` | `0` | `0xb7 (183)` | `0x2f (47)` | `0x0f (15)` | `88` |
| `9` | `SEPARATE` | `1..2` | `0` | `0xbf (191)` | `0x3f (63)` | `0x07 (7)` | `89` |
| `10` | `CATALYZE` | `2..3` | `1` | `0xf7 (247)` | `0x2f (47)` | `0x07 (7)` | `90` |
| `11` | `DARN` | `2..3` | `3` | `0xff (255)` | `0x3f (63)` | `0x0f (15)` | `91` |
| `12` | `FOLD` | `1..4` | `1` | `0xf7 (247)` | `0x3f (63)` | `0x0f (15)` | `92` |
| `13` | `SYNTHESIZE` | `1..8` | `3` | `0xff (255)` | `0x3f (63)` | `0x0f (15)` | `93` |

`cap_field_mask == 0x3fff`, `INDIVIDUAL` bit `0x02` is mandatory on every opcode, `target_om4c_hash == SHA256(om4c_file)`, and `OM4C01.observer_mask` must cover `OMAR01.obs_mask_req`.

---

## 6. Unified-RAM Accounting, State Machine & Teardown Order

States: `0=EMPTY`, `1=COLD`, `2=WARM`, `3=HOT`, `4=DRAIN`, `5=QUARANTINE`.

- **Default Policy Cap:** `B_HUSK_CAP_POLICY = 117,776,056,320` B (`109.68 GiB`), configurable via `init` or `set-config`.
- **Live Safety Margin:** `B_LIVE_SAFETY_MARGIN = 4,294,967,296` B (`4 GiB`), checked against live `/proc/meminfo` `MemAvailable` (or deterministic `mem_avail_override` for testing).
- **Exact Checked 64-Bit Slot Charge:**
  - `EMPTY` / `COLD` / `QUARANTINE`: `0` B
  - `WARM`: `slab_bytes`
  - `HOT`: checked `slab_bytes + kv_bytes + scratch_bytes + neuralese_bytes`
  - `DRAIN`: full `HOT` charge retained until teardown completes
- **Admission Invariant:** `committed_bytes + delta <= B_HUSK_CAP_POLICY` (overflow-checked) AND `mem_avail >= B_LIVE_SAFETY_MARGIN` AND `delta <= mem_avail - B_LIVE_SAFETY_MARGIN`. Failed admissions never evict healthy slots.
- **Concurrency Invariant:** `EXCLUSIVE_SOLO` prevents any other `HOT`/`DRAIN` slot; co-resident `WEAVE` slots require `(active_weave_mask & slot.weave_state_mask) == 0`.
- **Bounded LRU Eviction (`evict`):** Evicts `WARM -> COLD` (lowest `last_used_tick`) first, then lowest `(priority, last_used_tick)` `HOT -> DRAIN -> COLD`. Strictly decreases `2*|HOT| + |WARM|` and terminates in `<= 2 * MAX_HUSKS = 32` steps.
- **Strict Teardown Sequence (`drain`):**
  1. `fence_lease`: require `req_epoch == slot.active_lease_epoch`, bump monotonic `lease_epoch`, set `state = DRAIN` (full `HOT` charge retained) + `teardown_flags = 1`, persist state.
  2. `zeroize_kv_scratch_verified_canary`: map anonymous `4096B` canary page (`0xa5`), zeroize every byte + `cpufence`, read back all `4096B` verifying `== 0x00`, set `teardown_flags = 3`.
  3. `munmap`: verify `(teardown_flags & 3) == 3`, `mapdrop`, transition to `WARM` or `COLD`, release `HOT` bytes, persist state.

---

## 7. Permanent Discovery History & Durable Persistence Gate

Every execution attempt and every early admission failure produces a signed, content-addressed 512-byte `HUSKDH1\0` record (`<state_dir>/history/<sha256>.omdh`):

1. Atomic write `.tmp` -> `fsync` -> `rename` -> `<sha256>.omdh`.
2. Read back all 512 bytes from disk, recompute SHA-256, verify exact filename match, self-seal, and Ed25519 signature.
3. Emit a signed 512-byte `OMRC01` receipt and invoke `bin/zinga admit` (`mdl_bits=1` for `ADMITTED` -> `OMZG01` PROMOTE rc `0`; `mdl_bits=0` for `REFUSED` -> `OMZG01` REFUSAL_TUPLE rc `42`).
4. Confirm `<state_dir>/zinga/frontier.sha256` strictly advanced AND `bin/zinga verify` exits `0`.
5. ONLY when steps 1..4 all succeed does `om-huskd` emit `ARCHIVED_OK`. On any failure, `om-huskd` prints `ARCHIVE_FAILED`, never prints `ARCHIVED_OK`, and exits `79` (`HK_ERR_ARCHIVE`).

---

## 8. CLI Reference & Exit Codes

### Subcommands
- `keygen <sk_out> <pk_out>`
- `init <state_dir> <root_sk> <root_pk> [policy_cap_bytes] [safety_margin_bytes] [zinga_bin|default]`
- `set-config <state_dir> <policy_cap_bytes> <safety_margin_bytes> <mem_avail_override>`
- `make-om4c <out> <obs> <ev_tier> <cl_tier> <ret_flags> <self_cert> <obj_mask> <fld_mask> <tested_hi> <claimed_hi> <pbits> <cbits> <proof_hex>`
- `make-omar <out> <op> <min> <max> <flags> <obs> <wit> <ret> <fail> <cfld> <om4c_file> <cost_ns> <mem_b>`
- `make-bridge <out> <omev01_file> <omev02_root_hex> <root_sk>`
- `make-binding <out> <adapter> <pmode> <excl> <weave_mask> <slab> <kv> <scratch> <nr> <cost_ns> <artifact> <om4c> <omar> <root_hex> <root_sk>`
- `register <state_dir> <slot_id> <slot_name> <binding> <artifact> <om4c> <omar> <slab> <root_sk> [bridge|none] [omev01|none] [kernel_bin]`
- `warm <state_dir> <slot_id> <root_sk>`
- `promote <state_dir> <slot_id> <root_sk>`
- `run-pass <state_dir> <slot_id> <epoch> <pbits> <cbits> <idea_hex> <obs_hex> <nr_in|none> <nr_out> <root_sk>`
- `drain <state_dir> <slot_id> <epoch> <warm|cold> <root_sk> [--test-bad-order]`
- `evict <state_dir> <need_bytes> <root_sk>`
- `quarantine <state_dir> <slot_id> <root_sk>`
- `status <state_dir>`
- `verify-history <state_dir> [file]`
- `self-test`

### Exit Codes
| Code | Constant | Meaning |
|---:|---|---|
| `0` | `HK_OK` | Success |
| `60` | `HK_ERR_USAGE` | Invalid CLI usage/arguments |
| `61` | `HK_ERR_KEY` | Invalid 32-byte key or root key mismatch |
| `62` | `HK_ERR_IO` | Filesystem I/O failure |
| `63` | `HK_ERR_STATE` | Corrupted state or invalid slot/state transition |
| `71` | `HK_ERR_OPCODE` | Unknown or out-of-range Artisan opcode |
| `72` | `HK_ERR_OMAR_MASK` | `OMAR01` per-opcode mask under-enforcement, aggregate-only retention, or missing `OM4C01` masks |
| `73` | `HK_ERR_RETENTION` | Strict `INDIVIDUAL` retention regression `(parent & ~cand) != 0` or epistemic promotion |
| `74` | `HK_ERR_DOMAIN` | Out-of-domain claim or malformed capsule |
| `75` | `HK_ERR_BINDING` | Invalid binding capsule, bad Ed25519 signature, or artifact/OM4C/OMAR SHA-256 mismatch |
| `76` | `HK_ERR_SELFCERT` | Proposer self-certification (`self_cert != 0` / `0x80`) |
| `77` | `HK_ERR_PROOF` | `OMEV02` kernel failure, unbridged `OMEV01`, bad `HUSKBR1` attestation, or wrong root hex |
| `78` | `HK_ERR_RAM` | Checked 64-bit overflow, `+1` byte `B_HUSK_CAP_POLICY` breach, or `MemAvailable` floor breach |
| `79` | `HK_ERR_ARCHIVE` | Durable history write/fsync/read-back or `bin/zinga` verification failure (never prints `ARCHIVED_OK`) |
| `81` | `HK_ERR_WEAVE` | Overlapping `WEAVE` writable state mask |
| `82` | `HK_ERR_EXCLUSIVE` | `EXCLUSIVE_SOLO` mutual exclusion conflict |
| `83` | `HK_ERR_EPOCH` | Stale `lease_epoch` rejected |
| `84` | `HK_ERR_ADAPTER` | Adapter execution failure or tampered `HUSKNR1` Neuralese packet |
| `86` | `HK_ERR_TEARDOWN` | Teardown order violation or canary zeroization failure |
