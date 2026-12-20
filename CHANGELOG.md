# Changelog

All notable changes to this project are documented in this file. The Crystal
port tracks upstream [charmbracelet/fang](https://github.com/charmbracelet/fang)
releases; released versions use the same release tags as upstream.

## v2.1.0 (2026-12-20)

Initial Crystal port of `charmbracelet/fang` v2.1.0
(`f7b70efb6ad49e553a6a293da747238de470d79d`), using `devnote-dev/cling` v3.1.0
in place of Cobra.

### Added

- `Fang.execute` / `Fang.execute!` command execution with Cling command trees,
  arguments, flags, help topics, persistent flags, groups and lifecycle hooks.
- Styled help, usage, examples, flag descriptions, help sections and styled
  error handling with usage hints.
- Default and ANSI color schemes, adaptive light/dark selection and Crystal
  snake_case equivalents of all upstream option constructors.
- Automatic `--version` handling and abbreviated commit SHA formatting.
  `Fang::VERSION` is read from `shard.yml` at compile time and is the default
  version when `with_version` is not supplied; overriding is available with
  `with_version`.
- Hidden `man` command with a Crystal port of mango/roff man page generation.
- Default `completion` command with `bash`, `zsh`, `fish`, `powershell` and
  `nushell` subcommands; nushell output is byte-compatible with upstream.
- Ported upstream golden fixtures, upstream tests and additional
  characterization specs.
- Porting ledger (`plans/inventory/go_baseline.json`, SQLite store workflow),
  parity plan, entrypoint docs and documented intentional divergences.
- Crystal ports of the upstream example in `examples/fang_example.cr`
  (`Fang::Command` syntax) and `examples/cling_example.cr`
  (`Cling::Command` syntax), with an incremental `make build-examples` target.
  The example `--format` flag now documents Crystal stdlib ECR templates and
  renders `--format=ecr` through `examples/message.ecr` (plus `--format=json`)
  instead of referencing Go templates. Accepted values are `table`, `json` and
  `ecr`; unknown values (including a mistakenly passed `--json`) produce a
  usage error.
- README section and `docs/why-fang.md` explaining Fang's value beyond Cling
  and Cobra, what it owns vs what Cling owns, and when to use it.

### Changed

- Cobra command definitions are replaced by Cling commands with fang metadata
  layered onto `Cling::Command`.
- `title_first_word` uses Crystal's `String#capitalize` through a word-boundary
  compatibility layer rather than reimplementing Unicode casing.

### Fixed

- Put the terminal input in raw mode while querying the background color for
  adaptive themes, then restore it, preventing OSC 11/DA1 terminal replies from
  being echoed as stray escape sequences at the start/end of `--help` output.
