---
name: omega-verdant-dev
description: >-
  Build, verify, serve, and audit the standalone 100% pure seeded-Omega (OM-2)
  omega-verdant stack (3D raster, VTK/vTensor, vRAM, AQM, Verdant codecs,
  pure-OM HTTP/SSE Studio server, macOS AppKit HUD, WASM v128 SIMD128, Grace
  20-core NEON, GB10 SM121, and SI 2.0). Use when modifying or verifying
  ~/workspace/omega-verdant.
---

# omega-verdant Pure-Omega Runbook

## 1. Compiler Pin & Zero-C Purity
- Keep `~/workspace/omega-verdant` 100% free of `.c`, `.h`, `.cu`, `.ptx`, `.rs`, `.py`, and `node_modules`.
- Locked `omc` digests live in `om/omc.lock` (`darwin-arm64` `~/.local/bin/omc`, Spark `linux-aarch64` extracted from `git -C ~/git/omega-mv.git show main:seed/out/omc`).
- Rebuild all 13 binaries: `sh om/build.sh` (builds macOS Mach-O or Linux AArch64 static ELF + `omega-verdant-serve`).
- Full M1–M4 verification gate (local & Spark): `sh scripts/gate-all.sh`.

## 2. Dual-OS Pure-OM Server & Zero-Framework Web Studio
- `om/server/serve_core.om` shares all HTTP/1.1 + JSON + SSE routes across `serve_macos.om` (`@ng a64 macho`) and `serve_linux.om` (concatenated into `omega_verdant_serve.om` for `omc`).
- Binds strictly `127.0.0.1` (default `18770`, override with `OMEGA_PORT=<port>` for isolated tests; `OMEGA_SERVE_TEST=1` runs headless self-tests).
- `web/{index.html,studio.css,studio.mjs,webgl2.mjs}` must stay zero-`node_modules`, zero-external-URL, and pass `node --check`.

## 3. Native macOS HUD, WASM v128 & Silicon Receipts
- **macOS HUD:** `sh om/macos/build-macos-hud.sh /tmp/omega-studio-hud-macos`, verify with `OMEGA_HUD_CHECK=1 /tmp/omega-studio-hud-macos`.
- **WASM `v128`:** `om/bin/omega-irwasm-v128` emits valid `0xfd` SIMD128 `.wasm` (`--corrupt` emits invalid negative control verified via `WebAssembly.validate === false` in `node`).
- **Spark Grace NEON + GB10 SM121:** Run GPU benchmarks inside an exclusive `spark-window` with `EXIT` trap + `BOARD.md` claim/release, then lint receipts with `omega-receipt-lint check docs/evidence/GB10-RECEIPT.txt docs/evidence/M1-MACOS-SPARK-RECEIPT.txt docs/evidence/NG-SIMD-RECEIPT.txt docs/evidence/VERIFIER-AUDIT.md README.md --json`.
