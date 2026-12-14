# Digest handling in the Principia publisher

I tested a claim containing a 64-digit hexadecimal digest followed by a space and another field. The earlier importer stopped with exit 104 before it wrote a result. Reading the delimiter required a 65th iteration. The same word at the end of the input needed only 64 iterations.

The loader copies up to 8,100 bytes into an 8,192-byte buffer. The four scans in [fulfill_core.om](../../../om/discovery/fulfill_core.om) now use the buffer size as their iteration limit. Each continuing iteration advances the current position. The dry-run flag reads its value only when its length is one byte. Recognized keys and the quoting rules stay the same. Explicit claims and titles keep their 4,000-byte and 500-byte storage limits. The article still uses up to 600 and 200 bytes respectively for these fields.

## Reproduce the checks

On Linux AArch64, set `OMC` to the executable identified by [PIN](../../../PIN). Use the directories of the Evidentia executables on PATH. I used the OMEV01 frontend and kernel from omega-evidentia revision `7a69d1e8a1a80deb6d86009e2df32048809ce78e` on Linux.

```sh
set -eu
d=docs/evidence/discovery-intake-2026-12-14
out=$(mktemp -d)
OMC="$OMC" sh om/build.sh discovery
om/bin/discovery-safety-test
lean -j 1 -DwarningAsError=true "$d/IntakeBoundary.lean"
evidentia_frontend emit "$d/IntakeBounds.espec" "$out/intake.omev" "$out/intake.lean"
cmp "$d/IntakeBounds.omev" "$out/intake.omev"
evidentia_kernel --verify "$out/intake.omev"
```

The matching Omega MCP compiler and the direct build returned identical executable hashes. The [safety suite](../../../om/tests/discovery_safety_test.om) passed 14 in-process checks and eight child-process checks. It covers quoted and unquoted digests, a token spanning the entire input, long runs of spaces and words, and boundaries with actual keys. It mutates a copy of the emitted article, calls Gate 7, then requires the layout refusal before the PDF command is built.

| Linux AArch64 artifact | SHA-256 |
| --- | --- |
| Assembled publisher | `2b83c29743944fe0f46fa32bc8ac6aa1c03fcff52c88743d0b0bde41a540cd33` |
| Publisher executable | `b57d79b477739878b088e68ebde1f677ed51a9aaf6de371da143906e4fabd57a` |
| Assembled safety suite | `c1a1455e0a31295582aeef79dc8b22ebfc154e63602df30fe0fcc8d18af0d181` |
| Safety executable | `34d4b42e9d58b9b99864e68e92a28363142d2db2c22f6cf54226f303302e47a2` |
| Combined safety output including the expected Gate 7 refusal | `d24efa83ecd075716bc438c39692338df7ebddce7cb064fa6035ab0b937641a8` |

I rebuilt the suite with eight individual defects. Restoring any of the old limits (64, 1,024, 64 and 256) caused exit 104. Skipping Gate 7's layout check, ignoring the dry-run field, omitting the discretionary breaks or adding them to PDF metadata each caused exit 1.

## Printed text and release data

After the intake fix alone, the sample digest overflowed a column by 44.90321 points. Gate 7 stopped the job. The [text generator](../../../om/discovery/fulfill_defs.om) now allows a break after every 16 consecutive hexadecimal digits when another hexadecimal digit follows. Only printed text receives these hints. I tested a held synthetic claim and a second held fixture with a mixed-case digest in the title as well. Each passed all nine gates, wrote `doi=none` and respected its publication hold.

For the first fixture, removing `\allowbreak{}` restored the original TeX byte for byte. I compared the capsule, Zenodo JSON and citation file directly. All three were unchanged.

| First held fixture | SHA-256 |
| --- | --- |
| Capsule | `464bf60f4fa2a0787a500682a729072aa3138eb2bc7681e0087f270248ab1693` |
| TeX | `9e262af26d0c56f2a5456c10976b638afe35a6e9623cc169431aea8ef8aaa255` |
| Zenodo JSON | `a36f552a1e0873f242dc738b9660362bc597110ff740d41368e460f44ff492de` |

## Independent checks and limits

[The Lean model](IntakeBoundary.lean) compares one bounded key lookahead with a recursive reference for any key table and every suffix that fits the loader. Lean 4.36.0 and the Lean 4.34.1 MCP checked eight theorems, sorry_count=0 native_decide_count=0 axioms=[propext]. Only `sufficient` and `loader` use that axiom. The other six have no axioms. The negative control claiming success with 64 steps before the delimiter was rejected.

[The Evidentia certificate](IntakeBounds.omev) checks the five [integer bounds](IntakeBounds.espec) with zero axioms. Changing the delimiter conclusion to `used + 1 <= 64` was rejected with exit 76 on Linux and macOS. The macOS kernel from revision `61ed15d6327b2b7d549f6ea6c8b55175175ea467` reports a zero self-hash. I measured its executable separately as `b2776d0878337e5bf1ad1dfc9e34bb5ddb9afb0047b5fa1859cf31abde994ec6`. These proofs cover the stated scan and bounds. Field copying, rendered text and publication decisions are exercised by executable tests.

Omega Inspector reported CLEAN for all four edited modules in OM-2 mode on both hosts. On the complete concatenations it returned 5 before and after the change. The declaration-after-function counts rose from 442 to 443 for the publisher and from 632 to 650 for the test suite. Eager bounds findings fell from 11 to 10 and from 10 to 9 respectively. Each concatenation retained one register spill finding and one XOR guard finding.

The full macOS assembly still stops at the existing `libcall` in `os_macos.om` with compiler error 3. I ran the extracted scanner and text functions as ad-hoc signed a64macos programs. The earlier scanner exited 104 and the revised scanner passed. All 25 lines from five text inputs matched Linux byte for byte (SHA-256 `9dce887d61b82f29dac7b26d7e4c6f2adcf265ad1ac072a0d0f4dc6327552410`). The empty-input control returned 71. This establishes portable behavior for those functions only.
