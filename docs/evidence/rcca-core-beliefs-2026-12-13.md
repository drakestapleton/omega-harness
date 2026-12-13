# Omega Harness Core Beliefs Alignment Receipt (2026-12-13)

This dated observation (`2026-12-13`) records the minimal, math-driven breadcrumb alignment of agent instructions, hooks, and memories across DGX Spark and MacBook from a single canonical source (`rules/CORE_BELIEFS.md`, mirrored to live Cortex space `core-beliefs`).

- Canonical `LICENSE` SHA-256: `c4cdd93ac70fe25b664c71dff5380032ad3d6b0b4474c43ad4d0edf7c7881fb2` (`Apache-2.0 WITH LLVM-exception` + `NOTICE` verified on `2026-12-13`).

## Changes Applied (2026-12-13)

1. Added single canonical beliefs source `rules/CORE_BELIEFS.md` (`12` lines, `1,167` bytes, live FNV-1a 64-bit `belief_hash=0xd6e08833610aa9fd`) and replaced the superseded `2026-11-11` GitHub-ban lines in `rules/rules.txt` (`rule interplane-first-github-sync` and `rule agents-publishing-identity`).
2. Updated Pure Seeded OM-2 `om/live_pulse.om` (compiled with pinned `seed/out/omc`, atomically installed to `~/.local/bin/omega-live-pulse`) to emit ultra-compact math-driven breadcrumbs (`<= 900 B`, zero formal proofs for data integrity):
   - Computes live FNV-1a 64-bit `belief_hash` over `rules/CORE_BELIEFS.md`, FNV-1a 64-bit `root` + `bare_mask` over the 9 canonical `~/git/*.git` repositories, and 4-bit `port_mask` over `:18140`, `:18080`, `:18090`, `:18091`.
   - Added `--claude-hook` (`SessionStart` JSON), `--stamp` (canonical `[BREADCRUMB belief_hash=0x...]` line), `--audit-file <path>` (automatic `DRIFT_HASH` and `DRIFT_LEGACY` detector returning `rc=75`), and `--sync-cortex` (idempotent Pure-OM-2 sync into Cortex space `core-beliefs`, entity `core-beliefs:current`).
3. Synced `rules/CORE_BELIEFS.md` into live Spark Cortex (`127.0.0.1:18080`, space `core-beliefs`, backed up `~/.config/cortex/cortex.log` first):
   - Pass 1: `CORTEX_SYNC_WRITTEN belief_hash=0xd6e08833610aa9fd delta=+1`.
   - Pass 2: `CORTEX_SYNC_IDEMPOTENT belief_hash=0xd6e08833610aa9fd delta=+0`.
   - Verified read-back (`GET /api/cortex/get`), positive search (`Interplane` -> `1` match in `0.04ms`), negative search (`zebra banana xylophone` -> `0` matches), and `/api/cortex/brain/usage` (`ftsIndexMismatches=0`, `supersedeIndexMismatches=0`, `alarms=[]`).
4. Wired unlocked local harnesses and aligned drifted memories (leaving all personal memories and locked keep paths untouched):
   - Spark: Claude Code (`~/.claude/settings.local.json` `SessionStart` -> `omega-live-pulse --claude-hook`), Codex (`~/.codex/hooks.json`), Antigravity (`~/.gemini/config/hooks.json` + stamped `~/.gemini/config/GEMINI.md`, `13,242 B`), Pi (`~/.pi/agent/extensions/live-pulse.ts` + stamped `~/.pi/agent/AGENTS.md`, `12,130 B`), updated `skills/aien-repositories/SKILL.md` (synced to `~/.agents/skills/aien-repositories/SKILL.md`), and stamped drifted Spark memory `github-mirror-under-drakestapleton.md` (backed up to `/tmp/belief-align-backups/`).
   - MacBook: installed Pure POSIX SSH-with-cache breadcrumb bridge `~/.local/bin/omega-live-pulse-mac`, updated `~/.config/ai/operator-contract.md` (`1,165 B`, symlinked by `~/.claude/CLAUDE.md` and `~/.codex/AGENTS.md`), wired `~/.claude/settings.local.json`, `~/.codex/hooks.json`, and `~/.gemini/config/hooks.json`, synced `~/.agents/skills/aien-repositories/SKILL.md`, aligned `~/.gemini/config/GEMINI.md` (`13,453 B < 16 KB`), and stamped `~/.codex/memories/memory_summary.md` (`34,613 B`, preserving full history).
5. Extended `tests/test_live_pulse.sh` with 4 positive controls and 5 negative controls (including automatic FNV-64 hash drift detection on mutated `CORE_BELIEFS.md`).

## Verification Receipts (2026-12-13)

- `omega-inspector scan --strict --json om/live_pulse.om`: `rc=0`, `verdict="CLEAN"`, `functions=94`, `edges=174`, `max_regs=13`, `reg_over=0`, `spill_regs=0`, `decl_after_fn=0`, `nested_new=0`, `eager_bounds=0`, `unbounded_while=0`, `call_cycles=0`, `err16_syntax=0`.
- `sh tests/test_live_pulse.sh`: `LIVE_PULSE_GATE PASS (elapsed_ms=2, raw_bytes=844, pos=4/4, neg=5/5)`:
  - POS-1 (`--raw`): `elapsed_ms=2`, `raw_bytes=844` (`<= 900 B`), `belief_hash=0xd6e08833610aa9fd`, `root=0xc9a82b2b2a379840`, `bare_mask=0x10`, `port_mask=0x7`.
  - POS-2 (`--claude-hook`, `--codex-hook`): valid `SessionStart` JSON (`930 B` each).
  - POS-3 (`--agy-hook`): Turn 1 `908 B`, Turn 2 same ID `0 B`, new ID `908 B`.
  - POS-4 (`--stamp`, `--audit-file`): `rules/CORE_BELIEFS.md`, `rules/rules.txt`, `skills/aien-repositories/SKILL.md`, and all Spark Claude/Codex memory files `BELIEF_AUDIT_CLEAN` (`rc=0`).
  - NEG-1 (`--audit-file` legacy phrase): `BELIEF_AUDIT_DRIFT_LEGACY` (`hits=1`, `rc=75`).
  - NEG-2 (`--audit-file` mutated `CORE_BELIEFS.md`): `BELIEF_AUDIT_DRIFT_HASH` (`expected=0xc5d111938f38644b found=0xd6e08833610aa9fd`, `rc=75`).
  - NEG-3 (`--probe-port 19999`): `127.0.0.1:19999 DOWN`.
  - NEG-4 (missing beliefs/boards): `rc=0`, valid JSON with `BELIEFS: UNAVAILABLE`, `board="UNAVAILABLE"`, `disc=UNAVAILABLE`.
  - NEG-5 (JSON escaping): quotes and backslashes round-trip cleanly through `jq`.
- MacBook live checks: `omega-live-pulse-mac --raw` (`844 B`), `--claude-hook` (`SessionStart`), `--codex-hook` (`SessionStart`), `--agy-hook` (`turn1=908 B`, `turn2=0 B`), `jq empty` pass on all 3 hook files, and MacBook `memory_summary.md` `BELIEF_AUDIT_CLEAN belief_hash=0xd6e08833610aa9fd`.
- `sh tools/check.sh ~/omega-mv/seed/out/omc ~/git/omega-mcp.git`: `CHECK PASS steps=25`.
- `node cli/dist/receipt-lint-cli.js check rules/CORE_BELIEFS.md skills/aien-repositories/SKILL.md docs/evidence/rcca-core-beliefs-2026-12-13.md`: `RECEIPT_LINT PASS` (`0` errors, `0` warnings).
- `sha256sum -c docs/evidence/SHA256SUMS.txt` from repository root: 100% `OK`.
