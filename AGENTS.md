# fang (Crystal)

> **How to resume:** read [plans/parity.md](plans/parity.md) first, then run
> `make format`, `make lint`, `make test` and `make inventory` to confirm a
> clean baseline. Keep `CRYSTAL_CACHE_DIR` off the repo volume when it is on an
> external drive (`make test` defaults to `temp/crystal-cache`).

Crystal port of [charmbracelet/fang](https://github.com/charmbracelet/fang)
v2.1.0 (commit `f7b70efb6ad49e553a6a293da747238de470d79d`) using
[`devnote-dev/cling`](https://github.com/devnote-dev/cling) v3.1.0 as the
Cobra replacement.

## Commands

```bash
make install       # shards install
make format        # crystal tool format --check src spec
make lint          # ameba src spec
make test          # crystal spec
make build-examples # build examples/*.cr incrementally into bin/examples/
make inventory     # porting audit of the Go ledger against vendor/fang
make porting-init  # create plans/project/ from the committed seed
make porting-baseline
make porting-audit
```

Porting CLI defaults to the sibling `../porting/bin/porting` checkout; override
`PORTING_BIN` / `PORTING_GRAMMAR_DIR` as needed.

## Source of truth

- Upstream: `https://github.com/charmbracelet/fang.git`, vendored at
  `vendor/fang` (tag `v2.1.0`, commit
  `f7b70efb6ad49e553a6a293da747238de470d79d`).
- Version: `shard.yml`'s `version:` is the single source of truth;
  `Fang::VERSION` is generated from it at compile time and used as the default
  `--version` value.
- Upstream tests and golden files live in `vendor/fang/testdata` and are
  copied byte-for-byte to `spec/testdata`.
- Fang's Cobra dependency is replaced by Cling. Fang-specific metadata
  (`use`, `example`, `group_id`, persistent flags, argument validators and the
  built-in help/version/completion/man command wiring) is layered onto
  `Cling::Command` in `src/fang/command.cr`; no Cobra port is introduced.
- The live per-symbol ledger is the SQLite store at `plans/project/` (ignored
  in Git). The reviewable seed/export is `plans/inventory/go_baseline.json`.
- Intentional divergences are recorded in [docs/divergences.md](docs/divergences.md)
  and summarized in [plans/parity.md](plans/parity.md).

## Principles

1. Upstream Fang behavior, tests and golden files are the source of truth.
2. Preserve Fang rendering byte-for-byte for the non-TTY/ASCII goldens, and
   preserve the Go API names in Crystal snake_case with the documented
   compatibility layer.
3. Use Cling's `Command`, `Option`, `Argument`, `Value` and hooks rather than
   implementing a separate CLI framework; extend Cling only where Fang needs
   Cobra semantics that Cling does not expose.
4. Every behavior change gets a spec; golden fixtures are never edited to fit
   the implementation.
5. Keep `plans/parity.md` under 200 lines / 16 KB, and update the ledger via
   the porting CLI (`update`, then `export`) when row status or references
   change.

## Definition of done

1. API surface implemented and covered by specs/characterization tests.
2. `make format`, `make lint`, `make test` and `make inventory` pass.
3. Ledger rows updated and exported to `plans/inventory/go_baseline.json`.
4. `plans/parity.md` and docs updated; intentional divergences documented.
5. Commit with a `port:` prefix and the upstream revision in the message.
