# SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
# The build combines the existing lifecycle commands with a read-only migration path.
SHELL := /bin/bash
.SHELLFLAGS := -eu -o pipefail -c
.DELETE_ON_ERROR:
.NOTPARALLEL:
ROOT := $(abspath ../../..)
OUT ?= $(ROOT)/build/huskd-migration
D := $(abspath $(OUT))
OMC ?= $(HOME)/omega-mv/seed/out/omc
MACOMC ?= $(HOME)/.local/bin/omc
SCAN ?= $(HOME)/.local/bin/omega-inspector
EV ?= $(ROOT)/../omega-evidentia
KERNEL ?= $(HOME)/.local/bin/evidentia_kernel_v2
STORE ?= $(HOME)/.local/bin/evidentia_store
ZINGA ?= $(HOME)/workspace/bazinga/bin/zinga
LEAN ?= $(HOME)/.elan/toolchains/leanprover--lean4---v4.36.0/bin/lean
ROOT_PIN := 3dc6b792457086becf0523a458207afbcfbe0891e02c9d0bdc6c96285fc32147
KERNEL_PIN ?= a660e71cdff2f96a90afdcac826ab643e9eb45d270e970b9facb5808020f60dc
B := $(D)/om-huskd
M := $(CURDIR)
F := $(M)/fixtures
T := timeout -k 5 60
SRC := io.om table.om capture.om references.om plan.om stage.om qualify.om audit.om cycle.om copy.om rehearse.om reason.om protocol.om explain.om maintain.om names.om dispatcher.om
LEGACY := $(addprefix ../src/,$(shell cat ../src/huskd.units))
NAMES_ROOT := 85ec8ab99879efa98f9d8762d4d5b5f0b53df7c3ac09fb24b1f9647c1234bc1d
.PHONY: all build pin inspect proof names-proof names-test sandbox test verify macos paired

all: build
$(D):
	mkdir -p -m 700 "$@"

pin:
	test "$$(sha256sum "$(OMC)" | cut -d' ' -f1)" = "$$(sed -n 's/^omc-sha256 //p' "$(ROOT)/PIN")"

$(D)/migration.om: $(SRC) Makefile | $(D)
	{ cat io.om table.om; sed 's/^fn main to int$$/fn migrate_capture to int/' capture.om; \
	  sed 's/^fn main to int$$/fn migrate_index to int/' references.om; \
	  cat plan.om stage.om qualify.om audit.om cycle.om copy.om rehearse.om reason.om protocol.om explain.om maintain.om names.om dispatcher.om; } > "$@"

$(D)/full.om: $(D)/migration.om ../src/huskd.units $(LEGACY)
	{ printf 'om2\n'; (cd ../src && xargs cat < huskd.units) | sed 's/^fn main to int$$/fn lifecycle_main to int/'; \
	  cat "$<"; } > "$(D)/assembly"
	{ printf 'om2\n'; grep -E '^(global|const|text) ' "$(D)/assembly"; \
	  grep -vE '^(om2$$|(global|const|text) )' "$(D)/assembly"; } > "$@"

$(D)/protocol.om: io.om capture.om protocol.om protocol_cli.om | $(D)
	{ printf 'om2\n'; grep '^global scanbytes ' capture.om; \
	  grep -hE '^(global|const|text) ' io.om protocol.om protocol_cli.om; \
	  grep -hvE '^(global|const|text) ' io.om protocol.om protocol_cli.om; } > "$@"

$(D)/load.om: io.om names_load.om | $(D)
	{ printf 'om2\n'; grep -hE '^(global|const|text) ' $^; grep -hvE '^(global|const|text) ' $^; } > "$@"
$(D)/names.om: io.om names.om names_cli.om | $(D)
	{ printf 'om2\n'; grep -hE '^(global|const|text) ' $^; grep -hvE '^(global|const|text) ' $^; } > "$@"

$(D)/index.om: io.om references.om | $(D)
	{ printf 'om2\n'; grep -hE '^(global|const|text) ' $^; grep -hvE '^(global|const|text) ' $^; } > "$@"
$(D)/plan.om: io.om table.om plan.om plan_cli.om | $(D)
	{ printf 'om2\n'; grep -hE '^(global|const|text) ' $^; grep -hvE '^(global|const|text) ' $^; } > "$@"

build: pin $(D)/full.om
	$(T) "$(OMC)" < "$(D)/full.om" > "$(B).new"
	{ printf 'target x86linux\n'; cat "$(D)/full.om"; } | $(T) "$(OMC)" > "$(B).x86.new"
	chmod 755 "$(B).new" "$(B).x86.new"
	mv "$(B).new" "$(B)"
	mv "$(B).x86.new" "$(B).x86"
	sha256sum "$(D)/full.om" "$(B)" "$(B).x86"

inspect: $(D)/protocol.om $(D)/reason.om $(D)/copy.om $(D)/full.om $(D)/plan.om $(D)/index.om $(D)/names.om $(D)/load.om
	{ printf 'om2\n'; grep -hE '^(global|const|text) ' ../src/crypto/sha256.om "$(D)/migration.om"; \
	  grep -hvE '^(global|const|text) ' ../src/crypto/sha256.om "$(D)/migration.om"; } > "$(D)/slice.om"
	for f in $(LEGACY) $(SRC) protocol_cli.om reason_cli.om copy_cli.om plan_cli.om names_cli.om names_load.om fixtures/worker.om fixtures/refuse.om fixtures/names.{src,short} "$(D)"/{full,slice,index,plan,names,load,copy,reason,protocol}.om; do \
	  $(T) "$(SCAN)" scan --strict --json "$$f" > "$(D)/inspection"; grep -q '"verdict":"CLEAN"' "$(D)/inspection"; \
	  printf '%s ' "$$f"; cat "$(D)/inspection"; done

macos: $(D)/protocol.om $(D)/reason.om $(D)/copy.om $(D)/plan.om $(D)/index.om $(D)/names.om $(D)/load.om
	for f in "$(D)/protocol" "$(D)/reason" "$(D)/copy" "$(D)/plan" "$(D)/index" "$(D)/names" "$(D)/load"; do \
	  { printf 'target a64macos\n'; cat "$$f.om"; } | "$(MACOMC)" > "$$f.mac"; \
	  chmod 755 "$$f.mac"; codesign -s - -f "$$f.mac"; shasum -a 256 "$$f.mac"; done

# The reference transcript is checked byte for byte below.
# lean_version: 4.36.0
# sorry_count: 0
# native_decide_count: 0
# axioms: [propext, Classical.choice, Quot.sound]
# broken_model_controls: 1/1 refuted (REFUTED_AS_EXPECTED)
proof: | $(D)
	if grep -wE 'sorry|native_decide|admit' proofs/Migration.lean; then exit 1; fi
	d=$$(mktemp -d "$(D)/proof.XXXXXX"); \
	  $(T) "$(STORE)" author "$(EV)/specs/native/induction.evp" "$$d/types"; \
	  $(T) "$(STORE)" author "$(EV)/specs/native/arithmetic.evp" "$$d/base" "$$d/types"; \
	  $(T) "$(STORE)" author proofs/Migration.evp "$$d/proof" "$$d/base"; \
	  cmp "$$d/proof" proofs/Migration.omev2; \
	  $(T) "$(KERNEL)" --verify-v2 "$$d/proof" --no-axioms --require-root $(ROOT_PIN); \
	  $(T) "$(ZINGA)" verify-proofs "$(KERNEL)" "$$d/proof" $(ROOT_PIN); \
	  sed 's/Migration.Pass 0 74 74/Migration.Pass 0 74 0/' proofs/Migration.evp > "$$d/bad.evp"; \
	  $(T) "$(STORE)" author "$$d/bad.evp" "$$d/bad" "$$d/base"; \
	  rc=0; $(T) "$(KERNEL)" --verify-v2 "$$d/bad" --no-axioms || rc=$$?; test $$rc = 76; \
	  $(T) "$(LEAN)" -DwarningAsError=true proofs/Migration.lean > "$$d/axioms"; \
	  test "$$(grep -c axioms "$$d/axioms")" = 13; cmp proofs/axioms.txt "$$d/axioms"; \
	  sed 's/¬ replay 0 74 0/¬ replay 0 74 74/' proofs/Migration.lean > "$$d/Bad.lean"; \
	  rc=0; $(T) "$(LEAN)" "$$d/Bad.lean" > "$$d/refuted" 2>&1 || rc=$$?; test $$rc = 1; \
	  grep -q 'error:' "$$d/refuted"; cat "$$d/axioms"; echo MIGRATION_PROOF_PASS

# The tests create two throwaway Git object stores. They never push or sign.
sandbox: build
	d=$$(mktemp -d "$(D)/sandbox.XXXXXX"); echo "$$d" > "$(D)/last"; \
	  cd "$$d"; git init -q -b main; git init -q -b main seed; cp "$(F)/worker.om" "$(M)/proofs/Migration.omev2" seed/; \
	  git -C seed add worker.om Migration.omev2; \
	  git -C seed -c user.name=Fixture -c user.email=fixture@example.invalid -c commit.gpgSign=false commit -qm base; \
	  git clone -q --bare seed alpha.git; git clone -q --bare seed beta.git; \
	  printf 'alpha\tmain\nprivate-no-repo\tmain\nbeta\tmain\n' > public.tsv; \
	  $(T) "$(B)" capture < public.tsv > snapshot; $(T) "$(B)" index < snapshot > refs; \
	  $(T) qemu-x86_64 "$(B).x86" index < snapshot | cmp - refs; \
	  $(T) "$(B)" plan "$(F)/old.tsv" "$(F)/new.tsv" "$(F)/spec.md" "$(F)/spec.md" < refs > plan; \
	  $(T) qemu-x86_64 "$(B).x86" plan "$(F)/old.tsv" "$(F)/new.tsv" "$(F)/spec.md" "$(F)/spec.md" < refs | cmp - plan; \
	  test "$$(grep -c STAGE plan)" = 4; test "$$(grep -c QUARANTINE plan)" = 2; \
	  $(T) "$(B)" stage "$(F)/old.tsv" "$(F)/new.tsv" "$(F)/spec.md" "$(F)/spec.md" public.tsv < refs > candidate.patch; \
	  for r in alpha beta; do mkdir "$$r"; git --git-dir="$$r.git" archive main | tar xf - -C "$$r"; done; \
	  git apply --check candidate.patch; git apply candidate.patch; cmp alpha/worker.om beta/worker.om; \
	  grep -q '"OMAA01-EXAMPLE"' alpha/worker.om; $(T) "$(OMC)" <alpha/worker.om >changed; chmod +x changed; \
	  test "$$(./changed)" = OMAA02OMAA0220AAMO; rc=0; ./changed bad || rc=$$?; test $$rc = 64; \
	  cp alpha/worker.om changed.om; git apply -R --check candidate.patch; git apply -R candidate.patch; \
	  cmp alpha/worker.om seed/worker.om; cmp beta/worker.om seed/worker.om; \
	  $(T) "$(OMC)" <alpha/worker.om >original; chmod +x original; test "$$(./original)" = OMAA01OMAA0110AAMO; \
	  $(T) "$(B)" audit "$(F)/old.tsv" "$(F)/new.tsv" "$(F)/spec.md" "$(F)/spec.md" public.tsv "$(KERNEL)" $(KERNEL_PIN) <refs >audit; \
	  test "$$(grep -c REPLAYED audit)" = 2; echo MIGRATION_ROUND_TRIP_PASS

test: sandbox
	cd "$$(cat "$(D)/last")"; \
	  rc=0; "$(B)" bad-command 2>/dev/null || rc=$$?; test $$rc = 60; \
	  head -c -3 snapshot >short; rc=0; "$(B)" index <short >junk || rc=$$?; test $$rc = 65; \
	  sed '$$d' refs >partial; rc=0; "$(B)" plan "$(F)/old.tsv" "$(F)/new.tsv" "$(F)/spec.md" "$(F)/spec.md" <partial >junk || rc=$$?; test $$rc = 65; \
	  { cat refs; tail -1 refs; } >extra; rc=0; "$(B)" plan "$(F)/old.tsv" "$(F)/new.tsv" "$(F)/spec.md" "$(F)/spec.md" <extra >junk || rc=$$?; test $$rc = 65; \
	  { cat "$(F)/old.tsv"; tail -1 "$(F)/old.tsv"; } >duplicate; rc=0; "$(B)" plan duplicate "$(F)/new.tsv" "$(F)/spec.md" "$(F)/spec.md" <refs >junk || rc=$$?; test $$rc = 65; \
	  { cat "$(F)/spec.md"; echo Changed; } >spec; "$(B)" plan "$(F)/old.tsv" "$(F)/old.tsv" "$(F)/spec.md" spec <refs >proofplan; \
	  test "$$(grep -c QUARANTINE proofplan)" = 2; \
	  sed 's/96/97/' "$(F)/new.tsv" >width; sed 's/OMAA02/OM11MO/' "$(F)/new.tsv" >reverse; \
	  sed 's/FRAME-DOMAIN/OTHER-DOMAIN/' "$(F)/new.tsv" >owner; \
	  for reg in width reverse owner "$(F)/old.tsv"; do \
	    "$(B)" stage "$(F)/old.tsv" "$$reg" "$(F)/spec.md" "$(F)/spec.md" public.tsv <refs >none; test ! -s none; \
	  done; \
	  z=$$(printf '%040d' 0); h=$$(git -C seed rev-parse HEAD); sed "s/$$h/$$z/g" refs >stale; \
	  rc=0; "$(B)" stage "$(F)/old.tsv" "$(F)/new.tsv" "$(F)/spec.md" "$(F)/spec.md" public.tsv <stale >junk || rc=$$?; test $$rc = 76; \
	  sed 's@worker.om@../worker.om@g' refs >badpath; rc=0; "$(B)" stage "$(F)/old.tsv" "$(F)/new.tsv" "$(F)/spec.md" "$(F)/spec.md" public.tsv <badpath >junk || rc=$$?; test $$rc = 65; \
	  sed 's/worker.om/absent.om/g' refs >missing; rc=0; "$(B)" stage "$(F)/old.tsv" "$(F)/new.tsv" "$(F)/spec.md" "$(F)/spec.md" public.tsv <missing >junk 2>&1 || rc=$$?; test $$rc = 69; \
	  rc=0; "$(B)" audit "$(F)/old.tsv" "$(F)/new.tsv" "$(F)/spec.md" "$(F)/spec.md" public.tsv "$(KERNEL)" "$$(printf '%064d' 0)" <refs >junk || rc=$$?; test $$rc = 76; \
	  echo MIGRATION_CONTROLS_PASS

# Validate the token model independently of the original migration proof.
# lean_version: 4.36.0
# sorry_count: 0
# native_decide_count: 0
# axioms: [propext, Classical.choice, Quot.sound]
# broken_model_controls: 2/2 refuted (REFUTED_AS_EXPECTED)
names-proof: | $(D)
	if grep -wE 'sorry|native_decide|admit' proofs/Names.lean; then exit 1; fi
	d=$$(mktemp -d "$(D)/names-proof.XXXXXX"); \
	  $(T) "$(STORE)" author "$(EV)/specs/native/induction.evp" "$$d/types"; \
	  $(T) "$(STORE)" author "$(EV)/specs/native/arithmetic.evp" "$$d/base" "$$d/types"; \
	  $(T) "$(STORE)" author proofs/Names.evp "$$d/slab" "$$d/base"; \
	  cmp "$$d/slab" proofs/Names.omev2; \
	  $(T) "$(KERNEL)" --verify-v2 "$$d/slab" --no-axioms --require-root $(NAMES_ROOT); \
	  $(T) "$(ZINGA)" verify-proofs "$(KERNEL)" "$$d/slab" $(NAMES_ROOT); \
	  sed 's/(Count.plus 2 6) 8/(Count.plus 2 6) 7/' proofs/Names.evp > "$$d/bad.evp"; \
	  $(T) "$(STORE)" author "$$d/bad.evp" "$$d/bad" "$$d/base"; \
	  rc=0; $(T) "$(KERNEL)" --verify-v2 "$$d/bad" --no-axioms || rc=$$?; test $$rc = 76; \
	  $(T) "$(LEAN)" -DwarningAsError=true proofs/Names.lean > "$$d/axioms"; \
	  test "$$(grep -c axioms "$$d/axioms")" = 12; cmp proofs/names.txt "$$d/axioms"; \
	  sed -e 's/a < b :=/b < a :=/' -e 's/restore o e (e ++ \[b\]) = none/restore o e (e ++ [b]) = some o/' \
	    proofs/Names.lean > "$$d/Bad.lean"; \
	  rc=0; $(T) "$(LEAN)" "$$d/Bad.lean" > "$$d/refuted" 2>&1 || rc=$$?; test $$rc = 1; \
	  test "$$(grep -c 'error:' "$$d/refuted")" = 2; cat "$$d/axioms"; echo NAMES_MODEL_PASS

# The short-name output is an untrusted candidate until the compiler checks agree.
names-test: build $(D)/load.om $(D)/names.om
	$(T) "$(OMC)" < "$(D)/load.om" > "$(D)/load"
	$(T) "$(OMC)" < "$(D)/names.om" > "$(D)/names"
	chmod 755 "$(D)/load" "$(D)/names"
	d=$$(mktemp -d "$(D)/names.XXXXXX"); cd "$$d"; \
	  cp "$(F)/names.src" original; \
	  $(T) "$(B)" names8 < original | cmp - "$(F)/names.map"; \
	  $(T) "$(B)" names8-undo < original | cmp - "$(F)/names.undo"; \
	  $(T) "$(B)" names8-apply < original > short; cmp short "$(F)/names.short"; \
	  $(T) "$(D)/names" names8-apply < original | cmp - short; \
	  $(T) qemu-x86_64 "$(B).x86" names8-apply < original | cmp - short; \
	  $(T) qemu-x86_64 "$(B).x86" names8-restore < original 3< short | cmp - original; \
	  $(T) "$(B)" names8-restore < original 3< short | cmp - original; \
	  $(T) "$(B)" names8 < short > empty; test ! -s empty; \
	  $(T) "$(B)" names8-apply < short | cmp - short; \
	  for f in original short; do \
	    $(T) "$(OMC)" < "$$f" > "$$f.bin"; chmod +x "$$f.bin"; \
	    test "$$($(T) "./$$f.bin")" = 'keep inputIndex hn000001 outputLabel'; \
	    rc=0; $(T) "./$$f.bin" extra || rc=$$?; test $$rc = 64; \
	  done; cmp original.bin short.bin; \
	  head -c -1 short > truncated; { cat short; printf '!'; } > extra; \
	  sed 's/hn000002/hn000003/g' short > collision; sed 's/keep/lose/' short > text; \
	  sed 's/readable/modified/' short > prose; sed 's/37/38/' original > stale; \
	  for f in original truncated extra collision text prose; do \
	    rc=0; $(T) "$(B)" names8-restore < original 3< "$$f" > refused || rc=$$?; \
	    test $$rc = 76; test ! -s refused; \
	  done; \
	  rc=0; $(T) "$(B)" names8-restore < stale 3< short > refused || rc=$$?; test $$rc = 76; test ! -s refused; \
	  rc=0; $(T) "$(B)" names8 extra <original || rc=$$?; test $$rc = 64; \
	  printf 'om2\nnote \0\n' > nul; printf 'om2\r\n' > cr; printf 'target a64macos\nom2\n' > target; \
	  printf 'om2\nx%063d = ulong 0\n' 0 > long; printf 'om2\nbad-name-9 = ulong 0\n' > invalid; \
	  $(T) "$(D)/load" full > full; $(T) "$(B)" names8 < full > map; test "$$(wc -l < map)" = 4096; \
	  tail -1 map | grep -Fx 'long_value_004095 hn004095'; $(T) "$(B)" names8-apply < full > compact; \
	  $(T) "$(B)" names8-restore < full 3< compact | cmp - full; \
	  $(T) "$(D)/load" reserved > reserved; $(T) "$(D)/load" one-more > one-more; \
	  rc=0; $(T) "$(D)/load" other || rc=$$?; test $$rc = 64; \
	  for f in empty nul cr target long invalid reserved one-more; do \
	    rc=0; $(T) "$(B)" names8-apply < "$$f" > refused || rc=$$?; test $$rc = 65; test ! -s refused; \
	  done; echo NAMES_ROUND_TRIP_PASS

# Optional offline regression with the independent whole-word rewriter and
# the historical Linux compiler. Neither replaces the compiler in PIN.
.PHONY: names-legacy
names-legacy: names-test
	test "$$(sha256sum "$(RENAME_SRC)" | cut -d' ' -f1)" = b5b8c1afdee5ea90e8b3d812ce0045958ac70f2f098e40def2813b575311bf36
	test "$$(sha256sum "$(LEGACY_OMC)" | cut -d' ' -f1)" = 3ad9f10f64309e7acf8a725082b28e23a2a4aeb07e98322fb4dc0fcd8fc93194
	d=$$(mktemp -d "$(D)/legacy.XXXXXX"); \
	  $(T) "$(OMC)" < "$(RENAME_SRC)" > "$$d/oracle"; chmod +x "$$d/oracle"; \
	  $(T) "$$d/oracle" "$(F)/names.map" < "$(F)/names.src" | cmp - "$(F)/names.short"; \
	  rc=0; $(T) "$(LEGACY_OMC)" < "$(F)/names.src" > "$$d/raw" || rc=$$?; test $$rc = 13; \
	  $(T) "$(LEGACY_OMC)" < "$(F)/names.short" > "$$d/short"; chmod +x "$$d/short"; \
	  test "$$($(T) "$$d/short")" = 'keep inputIndex hn000001 outputLabel'; \
	  rc=0; $(T) "$$d/short" extra || rc=$$?; test $$rc = 64; echo NAMES_LEGACY_PASS

# A separate goal keeps standalone tests independent of the companion checkout.
paired: verify
	test -x "$(GRAPH)" && test -n "$(GRAPH_PIN)"
	cd "$$(cat "$(D)/last")"; \
	  $(T) "$(B)" cycle "$(F)/old.tsv" "$(F)/old.tsv" "$(F)/spec.md" "$(F)/spec.md" public.tsv \
	    "$(KERNEL)" $(KERNEL_PIN) "$(GRAPH)" "$(GRAPH_PIN)" stable; \
	  grep -q 'status=UNCHANGED' stable/DONE; (cd stable && sha256sum -c SHA256SUMS); test ! -s stable/candidate.patch; \
	  rc=0; $(T) "$(B)" cycle "$(F)/old.tsv" "$(F)/new.tsv" "$(F)/spec.md" "$(F)/spec.md" public.tsv \
	    "$(KERNEL)" $(KERNEL_PIN) "$(GRAPH)" "$(GRAPH_PIN)" moved || rc=$$?; test $$rc = 76; \
	  grep -q 'status=QUARANTINE' moved/DONE; (cd moved && sha256sum -c SHA256SUMS); \
	  cmp moved/candidate.patch candidate.patch; cmp moved/proofs.tsv audit; \
	  rc=0; "$(B)" cycle "$(F)/old.tsv" "$(F)/new.tsv" "$(F)/spec.md" "$(F)/spec.md" public.tsv \
	    "$(KERNEL)" $(KERNEL_PIN) "$(GRAPH)" "$(GRAPH_PIN)" stable || rc=$$?; test $$rc = 73; \
	  rc=0; "$(B)" cycle "$(F)/old.tsv" "$(F)/new.tsv" "$(F)/spec.md" "$(F)/spec.md" public.tsv \
	    "$(KERNEL)" $(KERNEL_PIN) "$(GRAPH)" "$$(printf '%064d' 0)" bad-tool || rc=$$?; test $$rc = 76; \
	  test ! -e bad-tool/DONE; echo MIGRATION_INTEGRATION_PASS

verify: inspect proof names-proof names-test test
	@echo MIGRATION_PASS

# A clean project can coexist with vetoed projects in one private rehearsal.
.PHONY: rehearsal rehearsal-proof qualification
HO_ARGS := "$(F)/old.tsv" "$(F)/new.tsv" "$(F)/spec.md"
HO_TOOLS := "$(KERNEL)" $(KERNEL_PIN) "$(GRAPH)" "$(GRAPH_PIN)"
HO_COMMIT := -c user.name=Fixture -c user.email=fixture@example.invalid -c commit.gpgSign=false
$(D)/reason.om: io.om table.om reason.om reason_cli.om | $(D)
	{ printf 'om2\n'; grep -hE '^(global|const|text) ' $^; grep -hvE '^(global|const|text) ' $^; } > "$@"
$(D)/copy.om: ../src/crypto/sha256.om io.om copy.om copy_cli.om | $(D)
	{ printf 'om2\n'; grep -hE '^(global|const|text) ' $^; grep -hvE '^(global|const|text) ' $^; } > "$@"

rehearsal: paired rehearsal-proof $(D)/copy.om
	$(T) "$(OMC)" < "$(D)/copy.om" > "$(D)/copy"; chmod +x "$(D)/copy"
	cd "$$(cat "$(D)/last")"; \
	  git init -q -b main clean; sed '/^text domain /d' seed/worker.om > clean/worker.om; \
	  cp seed/Migration.omev2 clean/; git -C clean add worker.om Migration.omev2; \
	  git -C clean $(HO_COMMIT) commit -qm clean; git clone --bare -q clean gamma.git; \
	  git init -q -b main damaged; cp clean/worker.om damaged/; \
	  { head -c -1 clean/Migration.omev2; printf X; } > damaged/damaged.omev2; \
	  git -C damaged add worker.om damaged.omev2; git -C damaged $(HO_COMMIT) commit -qm damaged; \
	  git clone --bare -q damaged delta.git; \
	  git init -q -b main absent; cp clean/worker.om absent/; git -C absent add worker.om; \
	  git -C absent $(HO_COMMIT) commit -qm missing; git clone --bare -q absent epsilon.git; \
	  printf 'gamma\tmain\n' > good.tsv; \
	  printf 'alpha\tmain\ngamma\tmain\ndelta\tmain\nepsilon\tmain\n' > mix.tsv; \
	  rc=0; $(T) "$(B)" rehearse $(HO_ARGS) "$(F)/spec.md" good.tsv $(HO_TOOLS) clean-only || rc=$$?; \
	  test $$rc = 78; grep -q 'status=TEST_REQUIRED' clean-only/DONE; \
	  cmp clean-only/candidate.patch clean-only/objects/eligible.patch; \
	  rc=0; $(T) "$(B)" rehearse $(HO_ARGS) "$(F)/spec.md" mix.tsv $(HO_TOOLS) mix || rc=$$?; \
	  test $$rc = 76; grep -q 'status=QUARANTINE' mix/DONE; \
	  (cd mix; sha256sum -c SHA256SUMS; cd objects; sha256sum -c SHA256SUMS); \
	  o=mix/objects; cmp "$$o/eligible.patch" clean-only/candidate.patch; \
	  test "$$(grep -c '^VETO' "$$o/catalog.tsv")" = 3; \
	  test "$$(grep -c '^CANDIDATE' "$$o/catalog.tsv")" = 1; \
	  test "$$(grep -c '^QUARANTINE' "$$o/catalog.tsv")" = 1; \
	  test "$$(grep -c MISSING mix/proofs.tsv)" = 1; \
	  test "$$(grep -c REPLAYED mix/proofs.tsv)" = 2; \
	  cmp damaged/damaged.omev2 "$$o/b00000.dat"; cmp clean/worker.om "$$o/b00003.dat"; \
	  mkdir gamma; cp clean/worker.om gamma/; git apply --check "$$o/eligible.patch"; git apply "$$o/eligible.patch"; \
	  cmp gamma/worker.om "$$o/b00004.dat"; $(T) "$(OMC)" < gamma/worker.om > compiled; chmod +x compiled; \
	  test "$$(./compiled)" = OMAA02OMAA0220AAMO; rc=0; ./compiled bad || rc=$$?; test $$rc = 64; \
	  git apply -R "$$o/eligible.patch"; cmp gamma/worker.om clean/worker.om; \
	  h=$$(sha256sum "$$o/b00004.dat" | cut -c1-64); \
	  $(T) "$(B)" copy-checked "$$h" < "$$o/b00004.dat" | cmp - "$$o/b00004.dat"; \
	  $(T) qemu-x86_64 "$(B).x86" copy-checked "$$h" < "$$o/b00004.dat" | cmp - "$$o/b00004.dat"; \
	  $(T) "$(D)/copy" copy-checked "$$h" < "$$o/b00004.dat" | cmp - "$$o/b00004.dat"; \
	  head -c -1 "$$o/b00004.dat" > truncated; { cat "$$o/b00004.dat"; printf X; } > longer; \
	  for p in truncated longer "$$o/b00000.dat" "$$o/b00003.dat"; do \
	    rc=0; $(T) "$(B)" copy-checked "$$h" < "$$p" > refuse || rc=$$?; test $$rc = 76; test ! -s refuse; done; \
	  rc=0; $(T) "$(B)" rehearse $(HO_ARGS) spec good.tsv $(HO_TOOLS) spec-changed || rc=$$?; \
	  test $$rc = 76; grep '^VETO' spec-changed/objects/catalog.tsv; test ! -s spec-changed/objects/eligible.patch; \
	  rc=0; $(T) "$(B)" rehearse $(HO_ARGS) "$(F)/spec.md" mix.tsv $(HO_TOOLS) mix || rc=$$?; \
	  test $$rc = 73; (cd mix/objects; sha256sum -c SHA256SUMS); \
	  $(T) "$(B)" rehearse "$(F)/old.tsv" "$(F)/old.tsv" "$(F)/spec.md" "$(F)/spec.md" good.tsv $(HO_TOOLS) unchanged; \
	  test ! -s unchanged/objects/eligible.patch; test "$$(wc -l < unchanged/objects/catalog.tsv)" = 1; \
	  (cd unchanged; sha256sum -c SHA256SUMS; cd objects; sha256sum -c SHA256SUMS); \
	  echo REHEARSAL_PASS

# lean_version: 4.36.0
# sorry_count: 0
# native_decide_count: 0
# axioms: [propext, Classical.choice, Quot.sound]
# broken_model_controls: 7/7 refuted (REFUTED_AS_EXPECTED)
HO_ROOT := 4cfb125d92f98073c32b0eb29a5b2f83c838dfaddde29f4d7cb17b47ae8962c7
rehearsal-proof: | $(D)
	if grep -wE 'sorry|native_decide|admit' proofs/Rehearsal.lean; then exit 1; fi
	d=$$(mktemp -d "$(D)/object-proof.XXXXXX"); \
	  $(T) "$(STORE)" author "$(EV)/specs/native/induction.evp" "$$d/types"; \
	  $(T) "$(STORE)" author "$(EV)/specs/native/arithmetic.evp" "$$d/base" "$$d/types"; \
	  $(T) "$(STORE)" author proofs/Rehearsal.evp "$$d/slab" "$$d/base"; \
	  cmp "$$d/slab" proofs/Rehearsal.omev2; \
	  $(T) "$(KERNEL)" --verify-v2 "$$d/slab" --no-axioms --require-root $(HO_ROOT); \
	  $(T) "$(ZINGA)" verify-proofs "$(KERNEL)" "$$d/slab" $(HO_ROOT); \
	  sed 's/Overlay.Ready 0 1 0 1/Overlay.Ready 1 1 0 1/' proofs/Rehearsal.evp > "$$d/hold.evp"; \
	  sed 's/Overlay.Ready 0 1 0 1/Overlay.Ready 0 1 1 1/' proofs/Rehearsal.evp > "$$d/accepted.evp"; \
	  sed 's/Overlay.Scope 1)/Overlay.Scope 2)/' proofs/Rehearsal.evp > "$$d/duplicate.evp"; \
	  sed 's/5))) 22)/5))) 21)/' proofs/Rehearsal.evp > "$$d/lost.evp"; \
	  for case in hold accepted duplicate lost; do \
	    $(T) "$(STORE)" author "$$d/$$case.evp" "$$d/$$case" "$$d/base"; \
	    rc=0; $(T) "$(KERNEL)" --verify-v2 "$$d/$$case" --no-axioms || rc=$$?; test $$rc = 76; done; \
	  $(T) "$(LEAN)" -j1 -DwarningAsError=true proofs/Rehearsal.lean > "$$d/axioms"; \
	  test "$$(grep -c axioms "$$d/axioms")" = 18; cmp proofs/rehearsal.txt "$$d/axioms"; \
	  sed -e 's/:: post) o a r = none/:: post) o a r = some a/' -e 's/≤ 20480 :=/≤ 20479 :=/' -e 's/2\*g + 2 - 2/2*g + 2 - 1/' -e 's/< q + 2\*b :=/> q + 2*b :=/' -e 's/route xs o a (o ++ \[b\]) = none/route xs o a (o ++ [b]) = some a/' -e 's/min (count + 1) 2/min (count + 2) 2/' -e 's/route \[qualified 1\]/route [qualified 2]/' \
	    proofs/Rehearsal.lean > "$$d/Bad.lean"; \
	  rc=0; $(T) "$(LEAN)" -j1 "$$d/Bad.lean" > "$$d/refuted" 2>&1 || rc=$$?; test $$rc = 1; \
	  test "$$(grep -c 'error:' "$$d/refuted")" = 7; \
	  sed -n 's/.*Bad\.lean:\([0-9][0-9]*\):[0-9]*: error:.*/\1/p' "$$d/refuted" > "$$d/lines"; \
	  while read -r line; do head -n "$$line" "$$d/Bad.lean" | grep '^theorem ' | tail -1 | cut -d' ' -f2; \
	    done < "$$d/lines" > "$$d/names"; \
	  printf '%s\n' isolated trailing copies slot distinct saturated keepsBinding | cmp - "$$d/names"; \
	  cat "$$d/axioms"; echo REHEARSAL_MODEL_PASS

# Missing, repeated and comment-only domain tags must all lead to a hold.
qualification: rehearsal
	cd "$$(cat "$(D)/last")"; \
	  for repo in zeta eta theta iota; do git init -q -b main "$$repo"; done; \
	  sed '/^text tag /d' clean/worker.om > zeta/worker.om; \
	  sed '/^text tag /p' clean/worker.om | sed '0,/^text tag /s//text duplicate /' > eta/worker.om; \
	  sed 's/^text tag /note text tag /' clean/worker.om > theta/worker.om; \
	  printf 'om2\nfn main to int\nret 0\nend\n' > iota/worker.om; \
	  for repo in zeta eta theta iota; do \
	    if test "$$repo" != iota; then cp clean/Migration.omev2 "$$repo/"; fi; \
	    git -C "$$repo" add .; git -C "$$repo" $(HO_COMMIT) commit -qm "$$repo"; \
	    git clone --bare -q "$$repo" "$$repo.git"; done; \
	  printf 'zeta\tmain\neta\tmain\ntheta\tmain\niota\tmain\ngamma\tmain\n' > variants.tsv; \
	  rc=0; $(T) "$(B)" rehearse $(HO_ARGS) "$(F)/spec.md" variants.tsv $(HO_TOOLS) tags || rc=$$?; \
	  test $$rc = 76; grep -q 'status=QUARANTINE' tags/DONE; \
	  (cd tags; sha256sum -c SHA256SUMS; cd objects; sha256sum -c SHA256SUMS); \
	  test "$$(grep -c 'OMAA01.*source' tags/qualified.tsv)" = 6; \
	  test "$$(grep -c 'OMAA01.*literal' tags/qualified.tsv)" = 2; \
	  for r in zeta eta theta; do grep -q "^$$r.*OMAA01.*QUARANTINE" tags/queue.tsv; done; \
	  cmp tags/objects/eligible.patch clean-only/candidate.patch; cmp tags/candidate.patch clean-only/candidate.patch; \
	  rc=0; $(T) "$(B)" stage $(HO_ARGS) "$(F)/spec.md" variants.tsv < tags/references.tsv > refuse || rc=$$?; \
	  test $$rc = 76; test ! -s refuse; \
	  sed "s/$$(git -C iota rev-parse HEAD)/$$(printf '%040d' 0)/" tags/qualified.tsv > stale-head; \
	  rc=0; $(T) "$(B)" rehearsal-audit $(HO_ARGS) "$(F)/spec.md" variants.tsv "$(KERNEL)" $(KERNEL_PIN) \
	    stale-objects < stale-head > stale-audit || rc=$$?; \
	  test $$rc = 76; test -e stale-objects/.closing; test ! -e stale-objects/SHA256SUMS; \
	  for collision in OMAA01 10AAMO OMAA02 20AAMO; do \
	    sed "s/FRAME-DOMAIN/$$collision/" "$(F)/old.tsv" > before.tsv; \
	    sed "s/FRAME-DOMAIN/$$collision/" "$(F)/new.tsv" > after.tsv; \
	    $(T) "$(B)" plan before.tsv after.tsv "$(F)/spec.md" "$(F)/spec.md" < clean-only/references.tsv > held.tsv; \
	    test "$$(grep -c 'OMAA01.*QUARANTINE' held.tsv)" = 2; done; \
	  h=$$(sha256sum /dev/null | cut -c1-64); \
	  $(T) "$(B)" copy-checked "$$h" </dev/null > nil; test ! -s nil; \
	  rc=0; $(T) "$(B)" copy-checked short </dev/null > refuse || rc=$$?; test $$rc = 64; test ! -s refuse; \
	  head -c 16777216 /dev/zero > bound; \
	  rc=0; $(T) "$(B)" copy-checked "$$h" < bound > refuse || rc=$$?; test $$rc = 75; test ! -s refuse; \
	  head -c -1 bound > limit; h=$$(sha256sum limit | cut -c1-64); \
	  $(T) "$(B)" copy-checked "$$h" < limit | cmp - limit; \
	  test "$$(stat -c %a tags/objects)" = 700; \
	  for file in tags/objects/*; do test "$$(stat -c %a "$$file")" = 600; done; \
	  echo QUALIFICATION_PASS

# lean_version: 4.36.0
# sorry_count: 0
# native_decide_count: 0
# axioms: [propext, Classical.choice, Quot.sound]
# broken_model_controls: 5/5 refuted (REFUTED_AS_EXPECTED)
HX_ROOT := d3501513aefce657e63dd4aa1cacc7c23a45af54f2711d4f802c5942edcd0b65
diagnostic-proof: | $(D)
	if grep -wE 'sorry|native_decide|admit' proofs/Hold.lean; then exit 1; fi
	d=$$(mktemp -d "$(D)/hold-proof.XXXXXX"); \
	  $(T) "$(STORE)" author "$(EV)/specs/native/induction.evp" "$$d/types"; \
	  $(T) "$(STORE)" author "$(EV)/specs/native/arithmetic.evp" "$$d/base" "$$d/types"; \
	  $(T) "$(STORE)" author proofs/Hold.evp "$$d/slab" "$$d/base"; \
	  cmp "$$d/slab" proofs/Hold.omev2; \
	  $(T) "$(KERNEL)" --verify-v2 "$$d/slab" --no-axioms --require-root $(HX_ROOT); \
	  $(T) "$(ZINGA)" verify-proofs "$(KERNEL)" "$$d/slab" $(HX_ROOT); \
	  sed 's/Report.Separate 73 0 74 74/Report.Separate 0 0 74 74/' proofs/Hold.evp > "$$d/admit.evp"; \
	  sed 's/Report.Separate 73 0 74 74/Report.Separate 73 0 0 74/' proofs/Hold.evp > "$$d/changed.evp"; \
	  sed 's/Report.Separate 73 0 74 74/Report.Separate 73 0 74 0/' proofs/Hold.evp > "$$d/wrong.evp"; \
	  sed 's/8 2)) 12)/8 2)) 11)/' proofs/Hold.evp > "$$d/count.evp"; \
	  for case in admit changed wrong count; do \
	    $(T) "$(STORE)" author "$$d/$$case.evp" "$$d/$$case" "$$d/base"; \
	    rc=0; $(T) "$(KERNEL)" --verify-v2 "$$d/$$case" --no-axioms || rc=$$?; test $$rc = 76; done; \
	  $(T) "$(LEAN)" -j1 -DwarningAsError=true proofs/Hold.lean > "$$d/axioms"; \
	  test "$$(grep -c axioms "$$d/axioms")" = 15; cmp proofs/hold.txt "$$d/axioms"; \
	  sed -e 's/v.strict ≠ v.declared/v.strict = v.declared/' -e 's/6 \* i + j < 24576/6 * i + j < 24575/' -e 's/6 \* a + s < 6 \* b + t/6 * a + s > 6 * b + t/' -e 's/status 0 0 p = 78/status 0 0 p = 0/' -e 's/⟨0,73,4,0,74,74⟩/⟨0,73,8,0,74,74⟩/' \
	    proofs/Hold.lean > "$$d/Bad.lean"; \
	  rc=0; $(T) "$(LEAN)" -j1 "$$d/Bad.lean" > "$$d/refuted" 2>&1 || rc=$$?; test $$rc = 1; \
	  test "$$(grep -c 'error:' "$$d/refuted")" = 5; \
	  sed -n 's/.*Bad\.lean:\([0-9][0-9]*\):[0-9]*: error:.*/\1/p' "$$d/refuted" > "$$d/lines"; \
	  while read -r line; do head -n "$$line" "$$d/Bad.lean" | grep '^theorem ' | tail -1 | cut -d' ' -f2; \
	    done < "$$d/lines" > "$$d/names"; \
	  printf '%s\n' narrower slots noOverlap needTest sample | cmp - "$$d/names"; \
	  cat "$$d/axioms"; echo HOLD_MODEL_PASS

# Use the exact tool and fixture versions from the Evidentia checkout.
.PHONY: diagnostic-proof diagnostic
STORE_PIN ?= f82d0e926b79bbbd3637d01c61d7e3464dbdd94f1900b74b78cfc57448889049
HX_ARGS := "$(KERNEL)" $(KERNEL_PIN) "$(STORE)" $(STORE_PIN)
diagnostic: qualification diagnostic-proof $(D)/reason.om
	$(T) "$(OMC)" < "$(D)/reason.om" > "$(D)/reason"; chmod +x "$(D)/reason"
	cd "$$(cat "$(D)/last")"; \
	  while read -r a b c x y z why; do \
	    printf '%s\t%s\t%s\t%s\t%s\t%s\n' "$$a" "$$b" "$$c" "$$x" "$$y" "$$z" | $(T) "$(D)/reason" > label; \
	    printf '%s\tQUARANTINE\n' "$$why" | cmp - label; done < "$(F)/reasons"; \
	  while IFS= read -r input; do \
	    rc=0; printf '%s\n' "$$input" | tr ' ' '\t' | $(T) "$(D)/reason" > refused || rc=$$?; \
	    test "$$rc" = 65; test ! -s refused; done < "$(F)/reasons-bad"; \
	  git init -q -b main samples; cp clean/worker.om samples/; \
	  cp "$(EV)"/data/omev02_fixtures/{id_prop,nat_bigint,poly_const,import_chain}.omev2 samples/; \
	  cp "$(EV)/data/pilots/quot_pilot_v4331.omev2" samples/; \
	  : > samples/blank.omev2; cp damaged/damaged.omev2 samples/; \
	  git -C samples add .; git -C samples $(HO_COMMIT) commit -qm fixtures; git clone --bare -q samples sample.git; \
	  printf 'sample\tmain\ngamma\tmain\n' > examples.tsv; \
	  rc=0; $(T) "$(B)" rehearse $(HO_ARGS) "$(F)/spec.md" examples.tsv $(HO_TOOLS) examples || rc=$$?; \
	  test "$$rc" = 76; grep -q 'status=QUARANTINE' examples/DONE; \
	  test "$$(grep -c REPLAYED examples/proofs.tsv)" = 2; test "$$(grep -c QUARANTINE examples/proofs.tsv)" = 6; \
	  o=examples/objects; hash=$$(sha256sum "$$o/catalog.tsv" | cut -c1-64); \
	  rc=0; $(T) "$(B)" explain "$$o" "$$hash" $(HX_ARGS) < "$$o/catalog.tsv" > finding || rc=$$?; test "$$rc" = 76; \
	  grep -Fx "$$(printf 'END\tobjects=10\theld_proofs=6\tsource_pairs=2\tvetoed_pairs=1')" finding; \
	  test "$$(grep -c 'QUARANTINE$$' finding)" = 6; grep -q 'blank.omev2.*SHORT' finding; \
	  grep -q 'damaged.omev2.*STORAGE' finding; grep -q 'import_chain.omev2.*UNSUPPORTED' finding; \
	  test "$$(grep -c 'TYPE.*QUARANTINE' finding)" = 2; \
	  grep -F "$$(printf '\t0\t73\t4\t0\t74\t74\tDECLARED_ONLY\tQUARANTINE')" finding; \
	  cut -f6-11 finding | sed '1d;$$d' > seen; cut -f12,13 finding | sed '1d;$$d' > expected; \
	  while IFS= read -r input; do printf '%s\n' "$$input" | $(T) "$(D)/reason"; done < seen > diagnosed; \
	  cmp expected diagnosed; \
	  for example in clean-only unchanged mix; do \
	    dir="$$example/objects"; pin=$$(sha256sum "$$dir/catalog.tsv" | cut -c1-64); \
	    rc=0; $(T) "$(B)" explain "$$dir" "$$pin" $(HX_ARGS) < "$$dir/catalog.tsv" > seen || rc=$$?; \
	    grep -q '^END' seen; case "$$example" in clean-only) test "$$rc" = 78 ;; \
	      unchanged) test "$$rc" = 0 ;; mix) test "$$rc" = 76 ;; esac; done; \
	  sed '$$d' "$$o/catalog.tsv" > unpaired; sed 's/b00001.dat/b00000.dat/' "$$o/catalog.tsv" > duplicate; \
	  sed '$$s/gamma/bogus/' "$$o/catalog.tsv" > mismatch; sed 's/QUARANTINE/ORIGINAL/' "$$o/catalog.tsv" > relabel; \
	  for input in unpaired duplicate mismatch relabel; do \
	    pin=$$(sha256sum "$$input" | cut -c1-64); \
	    rc=0; $(T) "$(B)" explain "$$o" "$$pin" $(HX_ARGS) < "$$input" > refused || rc=$$?; \
	    test "$$rc" = 65; test ! -s refused; done; \
	  nil=$$(printf '%064d' 0); \
	  rc=0; $(T) "$(B)" explain "$$o" "$$nil" $(HX_ARGS) < "$$o/catalog.tsv" > refused || rc=$$?; \
	  test "$$rc" = 76; test ! -s refused; \
	  rc=0; $(T) "$(B)" explain "$$o" "$$hash" "$(KERNEL)" $(KERNEL_PIN) "$(STORE)" "$$nil" < "$$o/catalog.tsv" > refused || rc=$$?; \
	  test "$$rc" = 76; test ! -s refused; \
	  rc=0; $(T) "$(B)" explain "$$o" "$$hash" "$(STORE)" $(STORE_PIN) "$(KERNEL)" $(KERNEL_PIN) < "$$o/catalog.tsv" > refused || rc=$$?; \
	  test "$$rc" = 69; test ! -s refused; \
	  rc=0; $(T) "$(B)" explain "$$o" "$$hash" $(HX_ARGS) extra < "$$o/catalog.tsv" > refused || rc=$$?; \
	  test "$$rc" = 64; test ! -s refused; \
	  cp -R "$$o" hx-stale; printf X >> hx-stale/b00009.dat; \
	  rc=0; $(T) "$(B)" explain hx-stale "$$hash" $(HX_ARGS) < "$$o/catalog.tsv" > refused || rc=$$?; \
	  test "$$rc" = 76; test ! -s refused; \
	  cp -R "$$o" hx-broken; sed 's/OMAA02/OMAA09/g' "$$o/b00009.dat" > hx-broken/b00009.dat; \
	  rc=0; $(T) "$(B)" explain hx-broken "$$hash" $(HX_ARGS) < "$$o/catalog.tsv" > refused || rc=$$?; \
	  test "$$rc" = 76; test ! -s refused; \
	  (cd examples; sha256sum -c SHA256SUMS; cd objects; sha256sum -c SHA256SUMS); \
	  echo DIAGNOSTIC_PASS

# lean_version: 4.36.0
# sorry_count: 0
# native_decide_count: 0
# axioms: [propext, Classical.choice, Quot.sound]
# broken_model_controls: 5/5 refuted (REFUTED_AS_EXPECTED)
HM_ROOT := 434cd672a7c1c552b944b144fdcf0f3158ed64baf639d5115a4a510369cbeb99
maintenance-proof: | $(D)
	if grep -wE 'sorry|native_decide|admit' proofs/Maintain.lean; then exit 1; fi
	d=$$(mktemp -d "$(D)/maintain-proof.XXXXXX"); \
	  $(T) "$(STORE)" author "$(EV)/specs/native/induction.evp" "$$d/types"; \
	  $(T) "$(STORE)" author "$(EV)/specs/native/arithmetic.evp" "$$d/base" "$$d/types"; \
	  $(T) "$(STORE)" author proofs/Maintain.evp "$$d/slab" "$$d/base"; \
	  cmp "$$d/slab" proofs/Maintain.omev2; \
	  $(T) "$(KERNEL)" --verify-v2 "$$d/slab" --no-axioms --require-root $(HM_ROOT); \
	  $(T) "$(ZINGA)" verify-proofs "$(KERNEL)" "$$d/slab" $(HM_ROOT); \
	  for case in '1 0 1 1' '0 1 1 1' '0 0 0 1' '0 0 1 0'; do \
	    sed "s/Maintain.Fixed 0 0 1 1/Maintain.Fixed $$case/" proofs/Maintain.evp > "$$d/$$case.evp"; \
	    $(T) "$(STORE)" author "$$d/$$case.evp" "$$d/$$case" "$$d/base"; \
	    rc=0; $(T) "$(KERNEL)" --verify-v2 "$$d/$$case" --no-axioms || rc=$$?; test $$rc = 76; done; \
	  $(T) "$(LEAN)" -j1 -DwarningAsError=true proofs/Maintain.lean > "$$d/axioms"; \
	  test "$$(grep -c axioms "$$d/axioms")" = 12; cmp proofs/maintain.txt "$$d/axioms"; \
	  sed -e 's/a.added = b.skipped/a.added ≠ b.skipped/' -e 's/) : g = 76 :=/) : g = 78 :=/' -e 's/2 \* p ≤ 20480/2 * p ≤ 20479/' -e 's/1 + 2 \* 4 = 9/1 + 2 * 4 = 8/' -e 's/(different : a ≠ b)/(different : a = b)/' \
	    proofs/Maintain.lean > "$$d/Bad.lean"; \
	  rc=0; $(T) "$(LEAN)" -j1 "$$d/Bad.lean" > "$$d/refuted" 2>&1 || rc=$$?; test $$rc = 1; \
	  test "$$(grep -c 'error:' "$$d/refuted")" = 5; \
	  sed -n 's/.*Bad\.lean:\([0-9][0-9]*\):[0-9]*: error:.*/\1/p' "$$d/refuted" > "$$d/lines"; \
	  while read -r line; do head -n "$$line" "$$d/Bad.lean" | grep '^theorem ' | tail -1 | cut -d' ' -f2; \
	    done < "$$d/lines" > "$$d/names"; \
	  printf '%s\n' fixed held limit mixed changed | cmp - "$$d/names"; \
	  cat "$$d/axioms"; echo MAINTAIN_MODEL_PASS

.PHONY: maintenance maintenance-proof
OM4D_PIN ?= fd1d13e4d94d871749bfa10a4323193c4fe185d24bdf061f97f29bf67ce98b98
CHECK_PIN ?= eea0ea6a7255716b89a032ed3bcf8b158718f532be874e5454a46f839c78bd45
HM_ARGS := "$(STORE)" "$(STORE_PIN)" "$(OM4D)" "$(OM4D_PIN)" "$(CHECK)" "$(CHECK_PIN)"
HM_CLEAN := $(HO_ARGS) "$(F)/spec.md" good.tsv $(HO_TOOLS)
maintenance: diagnostic maintenance-proof $(D)/protocol.om
	test -x "$(OM4D)" && test -x "$(CHECK)"
	$(T) "$(OMC)" < "$(D)/protocol.om" > "$(D)/protocol"; chmod +x "$(D)/protocol"
	$(T) "$(OMC)" < fixtures/refuse.om > "$(D)/refusal"; chmod +x "$(D)/refusal"
	cd "$$(cat "$(D)/last")"; \
	  for name in mix unchanged clean-only examples spec-changed tags; do \
	    next="$(F)/new.tsv"; spec="$(F)/spec.md"; catalog=good.tsv; status=76; report=76; \
	    case "$$name" in \
	      mix) catalog=mix.tsv ;; unchanged) next="$(F)/old.tsv"; status=0; report=0 ;; \
	      clean-only) status=78; report=78 ;; examples) catalog=examples.tsv ;; \
	      spec-changed) spec=spec ;; tags) catalog=variants.tsv; report=78 ;; esac; \
	    out="hm-$$name"; rc=0; \
	    $(T) "$(B)" maintain "$(F)/old.tsv" "$$next" "$(F)/spec.md" "$$spec" "$$catalog" \
	      $(HO_TOOLS) "$$out" $(HM_ARGS) > run || rc=$$?; test "$$rc" = "$$status"; \
	    cmp run "$$out/DONE"; cmp run "$$name/DONE"; cmp "$$out/verify.txt" "$$out/reverify.txt"; \
	    cmp "$$out/objects/eligible.patch" "$$name/objects/eligible.patch"; \
	    cmp "$$out/objects/catalog.tsv" "$$name/objects/catalog.tsv"; \
	    cmp "$$out/queue.tsv" "$$name/queue.tsv"; test "$$(wc -l < "$$out/tools.tsv")" = 5; \
	    (cd "$$out"; sha256sum --quiet -c SHA256SUMS; cd objects; sha256sum --quiet -c SHA256SUMS); \
	    grep -q 'added_nodes=0 .*added_edges=0 ' "$$out/reingest.txt"; \
	    rc=0; $(T) "$(D)/protocol" < "$$out/diagnosis.tsv" > receipt || rc=$$?; \
	    test "$$rc" = "$$report"; grep -Fxq REPORT_OK receipt; \
	    $(T) "$(OM4D)" verify "$$out/format.om4d" | cmp - "$$out/verify.txt"; \
	  done; \
	  cmp finding hm-examples/diagnosis.tsv; \
	  grep -Fx 'INGEST OK nodes=6 added_nodes=0 skipped_nodes=6 edges=8 added_edges=0 skipped_edges=8' hm-mix/reingest.txt; \
	  rc=0; $(T) "$(B)" maintain $(HM_CLEAN) hm-mix $(HM_ARGS) || rc=$$?; test $$rc = 73; \
	  (cd hm-mix; sha256sum --quiet -c SHA256SUMS); \
	  rc=0; $(T) "$(B)" maintain $(HM_CLEAN) hm-none || rc=$$?; test $$rc = 64; test ! -e hm-none; \
	  nil=$$(printf '%064d' 0); fake=$$(sha256sum "$(D)/refusal" | cut -c1-64); \
	  silent=$$(sha256sum /usr/bin/true | cut -c1-64); \
	  for mode in wrong-map wrong-check wrong-store silent-map silent-check fail-import; do \
	    store="$(STORE_PIN)"; mem="$(OM4D)"; mp="$(OM4D_PIN)"; ck="$(CHECK)"; cp="$(CHECK_PIN)"; status=76; \
	    case "$$mode" in \
	      wrong-map) mp="$$nil" ;; wrong-check) cp="$$nil" ;; wrong-store) store="$$nil" ;; \
	      silent-map) mem=/usr/bin/true; mp="$$silent"; status=65 ;; \
	      silent-check) ck=/usr/bin/true; cp="$$silent"; status=65 ;; \
	      fail-import) mem="$(D)/refusal"; mp="$$fake"; status=71 ;; esac; \
	    rc=0; $(T) "$(B)" maintain $(HM_CLEAN) "$$mode" "$(STORE)" "$$store" \
	      "$$mem" "$$mp" "$$ck" "$$cp" > run || rc=$$?; test "$$rc" = "$$status"; \
	    test ! -e "$$mode/DONE"; test ! -s run; \
	  done; \
	  grep -Fx 'INIT OK fixture' fail-import/init.txt; test -e fail-import/ingest.txt; test ! -e fail-import/verify.txt; \
	  $(T) "$(B)" check-heads $(HO_ARGS) "$(F)/spec.md" mix.tsv < hm-mix/qualified.tsv; \
	  sed "s/$$(git --git-dir=gamma.git rev-parse main)/$$(printf '%040d' 0)/g" hm-mix/qualified.tsv > old-head; \
	  rc=0; $(T) "$(B)" check-heads $(HO_ARGS) "$(F)/spec.md" mix.tsv < old-head || rc=$$?; test $$rc = 76; \
	  sed '$$d' finding > partial-report; sed '2s/QUARANTINE/CLEAR/' finding > released; \
	  sed 's/objects=10/objects=010/' finding > padded; sed 's/objects=10/objects=11/' finding > excess; \
	  sed 's/vetoed_pairs=1/vetoed_pairs=3/' finding > excess-veto; cat finding finding > repeat; \
	  for file in /dev/null partial-report released padded excess excess-veto repeat; do \
	    rc=0; $(T) "$(D)/protocol" < "$$file" > refused || rc=$$?; test $$rc = 65; test ! -s refused; done; \
	  echo MAINTENANCE_PASS
