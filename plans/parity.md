# fang Parity Plan

> **Where we are:** fang v2.1.0 is ported to Crystal on Cling; upstream golden
> tests, `titleFirstWord` and `isUsageError` tests pass, plus characterization
> specs for execution, flags, completions, man pages and color schemes.
>
> **Next up:** maintenance / upstream re-pin; no open feature rows in the
> current scope. Signals context cancellation is documented as a divergence.

## Pin

- Upstream: `charmbracelet/fang` `v2.1.0`,
  commit `f7b70efb6ad49e553a6a293da747238de470d79d` (`vendor/fang`).
- Cobra replacement: `devnote-dev/cling` `v3.1.0`.
- Golden fixtures: `spec/testdata` copied byte-for-byte from
  `vendor/fang/testdata`.

## Gates

```bash
make format
make lint
make test
make inventory
```

The porting ledger lives in the SQLite store under `plans/project/` (ignored in
Git); `plans/inventory/go_baseline.json` is the seed/export.

```bash
make porting-init        # once, from the seed
make porting-baseline    # re-discover vendor/fang
make porting-audit       # make inventory
make porting-reconcile   # optional typed report in plans/generated/parity/go
```

## Scope

The ledger tracks the 55 Go declarations in `vendor/fang` (`fang.go`,
`help.go`, `theme.go`, `fang_other.go`, `fang_windows.go`); upstream tests and
the example program are outside the ledger scope, as are Cobra's external
completion generators. Upstream tests are ported as first-class specs in
`spec/fang_spec.cr`, with extra behavior specs in `spec/fang_extra_spec.cr`.

## Mapping notes

| Upstream | Crystal |
| --- | --- |
| `Execute`, `With*`, `Without*` option constructors | `Fang.execute`, `Fang.with_*`, `Fang.without_*` in `src/fang/runner.cr` and `src/fang/options.cr` |
| `settings` | `Fang::Settings` |
| `ErrorHandler`, `HelpSectionsFunc`, `ColorSchemeFunc`, `Option` | aliases/classes in `src/fang/options.cr` |
| `HelpSection`, `HelpItem` | `Fang::HelpSection`, `Fang::HelpItem` |
| `ColorScheme`, `DefaultTheme`, `DefaultColorScheme`, `AnsiColorScheme` | `src/fang/theme.cr` |
| `Styles`, `Codeblock`, `Program`, `makeStyles`, `titleFirstWord` | `src/fang/theme.cr` |
| `helpFn`, `style*`, `eval*`, `renderGroup`, `calculateSpace`, `usageWords`, `isBracketed`, `isRedirect`, `isSubCommand`, `writeLongShort` | `src/fang/help.cr` |
| `DefaultErrorHandler`, `isUsageError` | `src/fang/error.cr` (`is_usage_error` keeps the upstream behavior) |
| `nushellCompletion`, `addNushellCompletion`, default completion command | `src/fang/completion.cr` |
| `buildVersion` | `Fang.build_version` in `src/fang/runner.cr` |
| `shaLen`, `minSpace`, `shortPad`, `longPad` | constants in `src/fang/help.cr` / literal 7 in `build_version` |
| `enableVirtualTerminalProcessing` | no-op `Fang.enable_virtual_terminal_processing` equivalent (documented divergence) |
| `getKey` | omitted: Crystal has no `debug.BuildInfo` |

## Intentional divergences

Recorded in detail in [docs/divergences.md](../docs/divergences.md): Cling host
API/context/signal differences, interoperable shell completion scripts for
shells other than nushell, and Crystal's lack of `debug.BuildInfo`.

## History

- 2026-12-20 — initial port of fang v2.1.0 onto Cling v3.1.0; all upstream
  golden fixtures green (43 spec examples), plus 16 characterization examples.
- 2026-12-20 — docs and README ported from upstream, CHANGELOG added, release
  tagged `v2.1.0` matching upstream fang.
- 2026-12-20 — README Cling guide and both upstream-example ports
  (`examples/fang_example.cr`, `examples/cling_example.cr`) added with the
  incremental `make build-examples` target.
- 2026-12-20 — Added README "Why Fang?" section and `docs/why-fang.md`
  explaining Fang's role above Cling/Cobra and its concrete usage benefits.
- 2026-12-20 — `Fang::VERSION` now derives from `shard.yml` at compile time
  and is used as the default `--version`; updating `shard.yml` updates both
  metadata and CLI version.
- 2026-12-20 — Example `--format` now uses Crystal stdlib ECR
  (`examples/message.ecr`, `--format=ecr`, `--format=json`) instead of Go
  template wording; `make build-examples` tracks `.ecr` template changes.
