# Doc Fix Verification Receipt: `skills/aien-repositories/SKILL.md` (2026-12-13)

- **Date:** `2026-12-13`
- **Scope:** Mind4D `/api/holonomy` triage live-doc fix (CPU-only; strictly scoped to `skills/aien-repositories/SKILL.md` and evidence).
- **Changes:**
  - Removed retired `aienix` and `whole-system pins` from the `Architecture & Doctrine` row of `skills/aien-repositories/SKILL.md` (line 38).
  - Routed whole-system integration pins and releases to `sovereign-intelligence` in the `Public Sites, Front Door & Edge` row (line 41), citing ADR 0045 retirement of `aienix`.
- **Verification:**
  - `node ~/workspace/omega-harness/cli/dist/receipt-lint-cli.js check skills/aien-repositories/SKILL.md`: `PASS` (`errors=0 warnings=0`).
  - `node ~/workspace/omega-harness/cli/dist/receipt-lint-cli.js urls https://interplane.io/drakestapleton/omega-harness https://github.com/drakestapleton/omega-harness`: `HTTP 200` (`2/2 PASS`).
  - `shasum -a 256 -c docs/evidence/SHA256SUMS.txt`: `OK` from repo root.
