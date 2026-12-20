CRYSTAL_CACHE_DIR ?= $(PWD)/temp/crystal-cache
PORTING_BIN ?= ../porting/bin/porting
PORTING_GRAMMARS ?= ../porting/grammars
PORTING_GRAMMAR_DIR ?= $(PORTING_GRAMMARS)

.PHONY: install update format lint test inventory porting-init porting-baseline porting-audit porting-reconcile scrub-sidecars

install:
	shards install

update:
	shards update

format:
	crystal tool format --check src spec

lint:
	ameba src spec

test:
	CRYSTAL_CACHE_DIR=$(CRYSTAL_CACHE_DIR) crystal spec

inventory: porting-audit

porting-init:
	$(PORTING_BIN) initialize --config porting.json --request plans/porting_init.json

porting-baseline:
	PORTING_GRAMMAR_DIR=$(PORTING_GRAMMAR_DIR) $(PORTING_BIN) baseline \
	  --config porting.json --language go \
	  --exclude '**/*_test.go' --exclude 'example/**' \
	  --out plans/inventory/go_baseline.json

porting-audit:
	PORTING_GRAMMAR_DIR=$(PORTING_GRAMMAR_DIR) $(PORTING_BIN) audit \
	  --config porting.json --language go

porting-reconcile:
	PORTING_GRAMMAR_DIR=$(PORTING_GRAMMAR_DIR) $(PORTING_BIN) reconcile --typed \
	  --config porting.json --source-language go --target-include src \
	  --out plans/generated/parity/go/reconciliation.json

scrub-sidecars:
	@find src spec docs plans -name '._*' -type f -delete 2>/dev/null || true
	@find . -maxdepth 1 -name '._*' -type f -delete 2>/dev/null || true
