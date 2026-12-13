# Omega Harness RCCA Live Pulse Mechanical Fix Receipt (2026-12-13)

This dated observation (`2026-12-13`) records the Pure Seeded OM-2 mechanical fix for stale-agent startup context across `omega-harness`, Codex, Antigravity, and Pi on DGX Spark AArch64.

- Canonical `LICENSE` SHA-256: `c4cdd93ac70fe25b664c71dff5380032ad3d6b0b4474c43ad4d0edf7c7881fb2` (`Apache-2.0 WITH LLVM-exception` + `NOTICE` verified on 2026-12-13).

## Changes Applied (2026-12-13)

1. Added Pure Seeded OM-2 `om/live_pulse.om` compiled with pinned `seed/out/omc` and atomically installed to `~/.local/bin/omega-live-pulse`:
   - Reads live canonical repository `refs/heads/main` (both loose refs and `packed-refs`) across `omega-mv`, `omega-loom`, `omega-mind4d`, `cortex`, `omega-verdant`, `omega-helix`, `omega-droids`, `omega-principia`, and `omega-harness`, explicitly tagging bare-only repositories such as `omega-verdant` as `[BARE-ONLY ~/git/omega-verdant.git] (Omega Studio)`.
   - Probes loopback TCP services on `127.0.0.1` (`18140`, `18080`, `18090`, `18091`) plus `--probe-port <port>` using non-blocking Linux AArch64 `socknew`/`connect`/`waitio`/`peername`.
   - Emits compact live tails of `BOARD.md` (last 4 non-empty lines) and `DISCOVERY-BOARD.md` (last 4 `NEW`/`PUBLISHED` entries), overridable via `OMEGA_PULSE_BOARD` and `OMEGA_PULSE_DISCOVERY`.
   - Supports `--raw`, `--codex-hook` (Codex `SessionStart` JSON with full string escaping), `--agy-hook` (Antigravity `PreInvocation` JSON with per-conversation deduplication under `~/.local/state/omega-live-pulse/seen_<id>`), and `--probe-port <port>`, failing safe with exit `0` when optional boards or refs are absent.
2. Added Pure POSIX test gate `tests/test_live_pulse.sh` covering `omega-inspector scan --strict`, pinned `omc` compilation, 3 positive controls (`--raw` speed/size/live fields, `--codex-hook` schema, `--agy-hook` Turn 1 emit / Turn 2 0-byte dedupe / new-session emit), and 3 negative controls (`--probe-port 19999` `DOWN`, missing boards `rc=0` + `UNAVAILABLE`, JSON quote/backslash escaping round-trip).
3. Updated `skills/aien-repositories/SKILL.md` to the `2026-12-13` canonical routing table (Interplane first + GitHub sync, Pure Seeded OM-2 standard, bare-only `omega-verdant` / Omega Studio, live `:18140` `omega-mind4d`, live `:18080` `cortex`, and `omega-live-pulse --raw` live verification) and synced it to `~/.agents/skills/aien-repositories/SKILL.md`.
4. Wired unlocked local harness hooks (leaving locked keep paths completely untouched):
   - Codex: `~/.codex/hooks.json` (`SessionStart` -> `omega-live-pulse --codex-hook`, timeout 5s, backed up to `~/.codex/hooks.json.bak-livepulse`).
   - Antigravity: `~/.gemini/config/hooks.json` and `~/.agents/hooks.json` (`PreInvocation` -> `omega-live-pulse --agy-hook`, timeout 5s, backed up to `*.bak-livepulse`).
   - Pi: `~/.pi/agent/extensions/live-pulse.ts` (`before_agent_start` -> `omega-live-pulse --raw` once per session, timeout 3s) and Rule 22 in `~/.pi/agent/AGENTS.md`.
   - Fixed local rule overlay `~/.config/omega-harness/local.rules` (`~/.gemini/GEMINI.md` -> `~/.gemini/config/GEMINI.md` and added `~/.pi/agent/AGENTS.md`).

## Verification Receipts (2026-12-13)

- `omega-inspector scan --strict --json om/live_pulse.om`: `rc=0`, `verdict="CLEAN"`, `functions=57`, `edges=111`, `max_regs=15`, `reg_over=0`, `spill_regs=0`, `decl_after_fn=0`, `nested_new=0`, `eager_bounds=0`, `unbounded_while=0`, `call_cycles=0`, `err16_syntax=0`.
- `sh tests/test_live_pulse.sh`: `LIVE_PULSE_GATE PASS (elapsed_ms=3, raw_bytes=1603, pos=3/3, neg=3/3)`:
  - Positive Control 1 (`--raw`): `elapsed_ms=3` (`< 250ms`), `raw_bytes=1603` (`<= 2200B`), live `omega-mind4d@7b79c5738`, `omega-verdant@fd32bdff1 [BARE-ONLY ~/git/omega-verdant.git] (Omega Studio)`, `:18140 UP`, `:18080 UP`, `DISC-20261213-018`.
  - Positive Control 2 (`--codex-hook`): valid single-object `SessionStart` JSON (`1705` bytes).
  - Positive Control 3 (`--agy-hook`): Turn 1 `1683` bytes valid `injectSteps` JSON, Turn 2 same ID `0` bytes, Turn 1 new ID `1683` bytes.
  - Negative Control 1 (`--probe-port 19999`): `127.0.0.1:19999 DOWN`.
  - Negative Control 2 (missing boards): `rc=0`, valid JSON containing `UNAVAILABLE`.
  - Negative Control 3 (JSON escaping): temp discovery line containing `"` and `\` round-trips cleanly via `jq`.
- `sh tools/check.sh ~/omega-mv/seed/out/omc ~/git/omega-mcp.git`: `CHECK PASS steps=25` (`guides check` 0 findings, `rules lint` 0 findings, deterministic render, all controls passing).
- `jq empty ~/.codex/hooks.json ~/.gemini/config/hooks.json ~/.agents/hooks.json`: exit `0`.
- `node cli/dist/receipt-lint-cli.js check skills/aien-repositories/SKILL.md docs/evidence/rcca-live-pulse-2026-12-13.md`: `RECEIPT_LINT PASS` (`0` errors, `0` warnings).
- `sha256sum -c docs/evidence/SHA256SUMS.txt` from repository root: 100% `OK`.
