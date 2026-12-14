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
SRC := io.om table.om capture.om references.om plan.om stage.om audit.om cycle.om dispatcher.om
LEGACY := $(addprefix ../src/,$(shell cat ../src/huskd.units))
.PHONY: all build pin inspect proof sandbox test verify macos paired

all: build
$(D):
	mkdir -p -m 700 "$@"

pin:
	test "$$(sha256sum "$(OMC)" | cut -d' ' -f1)" = "$$(sed -n 's/^omc-sha256 //p' "$(ROOT)/PIN")"

$(D)/migration.om: $(SRC) Makefile | $(D)
	{ cat io.om table.om; sed 's/^fn main to int$$/fn migrate_capture to int/' capture.om; \
	  sed 's/^fn main to int$$/fn migrate_index to int/' references.om; \
	  cat plan.om stage.om audit.om cycle.om dispatcher.om; } > "$@"

$(D)/full.om: $(D)/migration.om ../src/huskd.units $(LEGACY)
	{ printf 'om2\n'; (cd ../src && xargs cat < huskd.units) | sed 's/^fn main to int$$/fn lifecycle_main to int/'; \
	  cat "$<"; } > "$(D)/assembly"
	{ printf 'om2\n'; grep -E '^(global|const|text) ' "$(D)/assembly"; \
	  grep -vE '^(om2$$|(global|const|text) )' "$(D)/assembly"; } > "$@"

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

inspect: $(D)/full.om $(D)/plan.om $(D)/index.om
	{ printf 'om2\n'; grep -hE '^(global|const|text) ' ../src/crypto/sha256.om "$(D)/migration.om"; \
	  grep -hvE '^(global|const|text) ' ../src/crypto/sha256.om "$(D)/migration.om"; } > "$(D)/slice.om"
	for f in $(LEGACY) $(SRC) plan_cli.om fixtures/worker.om "$(D)"/{full,slice,index,plan}.om; do \
	  $(T) "$(SCAN)" scan --strict --json "$$f" > "$(D)/inspection"; grep -q '"verdict":"CLEAN"' "$(D)/inspection"; \
	  printf '%s ' "$$f"; cat "$(D)/inspection"; done

macos: $(D)/plan.om $(D)/index.om
	for f in "$(D)/plan" "$(D)/index"; do \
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

verify: inspect proof test
	@echo MIGRATION_PASS
