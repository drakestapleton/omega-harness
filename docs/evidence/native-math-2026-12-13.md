# Native math routing and interval check

On 2026-12-13 the harness rendered the native calculation rule for agents, Claude, Codex, OMP, watchdog and generic readers. The compact prompt also named the native skill. With a 40-character head the compact prompt measured 1,827 bytes, including its final newline.

[Agent conductor instructions](../../skills/omega-native-math/references/agent-conductor.md) · [Reproduction](../../skills/omega-native-math/SKILL.md) · [Compiler identity](../../PIN)

## Observations

The Linux AArch64 host ran `examples/gate.sh "$OMC"`, `tools/check.sh "$OMC" "$MCP"` and `sh tools/test_stage3.sh` with the compiler and reference data identified by PIN and data/SOURCE. The example gate passed 133/133, the guide gate passed 25 steps and five law-gate negative controls passed. This was CPU work in a disposable Linux VM. Both changed Omega units passed strict inspector scans with no call cycles or register overflow. The existing rules unit reported two register warnings and three eager-bound indicators. The TypeScript CLI tests passed 33/33, including both overclaim corrections.

The source SHA-256 of `examples/margin.om` under the new skill was `5dd8f7df3b8d7694c629856bb24b07b6feea3aca69ca8742b9d0ccabba0caabf`. Its executable was identical on the two Linux compiler builds.

| Check | Observed bytes or SHA-256 | Exit |
|---|---|---|
| Linux AArch64 margin | `46295b6488d3c3a3120fd95429b6f13dbe7f199897ea76031781ea43d4c52ec5` | 0 |
| Apple Silicon compiler, a64macos | `31e72871859828e19493d7395b9c70ff52e6f318bf1a8739863536d1897e2a72` | 0 |
| Ad-hoc signed margin on Apple Silicon | `6905746bfdb0c6db9be407426f21ede69f515de9f2374fed3fb09296dbb292a2` | 0 |
| Three digits `951` | `Y` and LF | 0 |
| Three digits `952` | `N` and LF | 73 |
| Nondigit, short and long inputs | Empty stdout | 76 |

The three digits encode integer baseline, trial and maximum absolute error, all in the same unit. A smaller trial must win even at opposite extremes. With input `952`, the endpoints can both equal 7.

## Independent proof checks

The native Evidentia kernel accepted `separated` with no axioms, proof SHA-256 `6d66668cb61775c46c9d76fc25944282a6d2d01b7e3be92b4250559c44bbe2af`. A negative control removing the strict one-unit margin was rejected at verification with exit 76. Both specifications passed the frontend. The submitted Lean 4 model independently checked strict improvement, the endpoint equivalence, overflow bound and touching-interval witness.

- `sorry_count=0`, `native_decide_count=0`.
- Union of dependencies from `#print axioms` was `axioms=[propext, Classical.choice, Quot.sound]`.
- The broken model asserting that 5 + 2 is strictly below 9 − 2 was refuted by `decide`.

The proof covers the integer guard. The parser, compiled program and rule selection were checked by execution. This evidence does not certify arbitrary symbolic operations or the installation state of any other agent.
