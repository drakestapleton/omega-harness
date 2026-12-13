# Omega Harness Daily Cross-Repo Alignment Rule Receipt (2026-12-13)

This dated observation (`2026-12-13`) records the addition of Drake's standing general rule requiring a daily cross-repo alignment check before starting, pivoting, or closing a milestone in `omega-harness` on DGX Spark AArch64.

- Canonical `LICENSE` SHA-256: `c4cdd93ac70fe25b664c71dff5380032ad3d6b0b4474c43ad4d0edf7c7881fb2` (`Apache-2.0 WITH LLVM-exception` + `NOTICE` verified on 2026-12-13).

## Changes Applied (2026-12-13)

1. Added `rule daily-ecosystem-alignment` (`date 2026-12-13`, `for all watchdog generic`, `order 29`, `boundary human`) to `rules/rules.txt` requiring a scan of recent commits across all workspace and bare Interplane repositories, `aien-architecture-mv/registry/MAGIC_REGISTRY.tsv`, the shared hive `BOARD.md`, and `DISCOVERY-BOARD.md` before starting, pivoting, or closing a milestone, preventing duplicate builds and cross-repo drift while respecting dirty sibling worktrees.
2. Added the matching standing rule to Section 1 (`Orient before acting`) of `skills/omega-harness/SKILL.md`.
3. Synchronized the same standing rule into the unlocked local Gemini and Pi workflow files outside this repository (keeping `/srv/aien-keep`-locked harnesses untouched until operator authorization).

## Verification Receipts (2026-12-13)

- `bash examples/gate.sh /home/drakestapleton/omega-mv/seed/out/omc`: `GATE PASS` (`132/132` with pinned `seed/out/omc`, exit 0 on 2026-12-13).
- `bash tools/check.sh /home/drakestapleton/omega-mv/seed/out/omc /home/drakestapleton/git/omega-mcp.git`: `CHECK PASS steps=24` (`guides check` 0 findings, `rules lint` 36 rules 0 findings, deterministic render, and all positive and negative controls passed, exit 0 on 2026-12-13).
- `tools/rules.om` overlay fit, render, and negative control (built with pinned `seed/out/omc` on 2026-12-13):
  - `fit` against local overlay: `fit generic /home/drakestapleton/.hermes.md 2215 of 31457 ok` (exit 0).
  - `render rules/rules.txt /dev/null generic HEAD`: includes `## Daily cross-repo alignment check (Drake standing rule, 2026-12-13)` (exit 0).
  - Negative control (`rules lint` on a scratch copy with a forbidden home-path token): refused with exit `1`.
- `node cli/dist/receipt-lint-cli.js docs/evidence/daily-alignment-rule-2026-12-13.md`: `PASS` (`0` errors, `0` warnings on 2026-12-13).
- `sha256sum -c docs/evidence/SHA256SUMS.txt` from repository root: `3/3 OK` (exit 0 on 2026-12-13).
