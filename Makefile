CRYSTAL_CACHE_DIR ?= $(PWD)/temp/crystal-cache
PORTING_BIN ?= ../porting/bin/porting
PORTING_GRAMMARS ?= ../porting/grammars
PORTING_GRAMMAR_DIR ?= $(PORTING_GRAMMARS)
SRC_FILES := $(shell find src -name '*.cr')
EXAMPLE_SRC_FILES := $(wildcard examples/*.cr)
EXAMPLE_BINARIES := $(patsubst examples/%.cr,bin/examples/%,$(EXAMPLE_SRC_FILES))
EXAMPLE_TEMPLATE_FILES := $(wildcard examples/*.ecr)

.PHONY: install update format lint test inventory build-examples porting-init porting-baseline porting-audit porting-reconcile scrub-sidecars

install:
	shards install

update:
	shards update

format:
	crystal tool format --check src spec examples

lint:
	ameba src spec examples

test:
	CRYSTAL_CACHE_DIR=$(CRYSTAL_CACHE_DIR) crystal spec

build-examples: $(EXAMPLE_BINARIES)

bin/examples/%: examples/%.cr $(SRC_FILES) $(EXAMPLE_TEMPLATE_FILES)
	@mkdir -p $(dir $@)
	CRYSTAL_CACHE_DIR=$(CRYSTAL_CACHE_DIR) crystal build $< -o $@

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
	@find src spec examples docs plans -name '._*' -type f -delete 2>/dev/null || true
	@find . -maxdepth 1 -name '._*' -type f -delete 2>/dev/null || true
