# Intentional divergences

The reference implementation is `vendor/fang` at
`charmbracelet/fang` tag `v2.1.0`
(`f7b70efb6ad49e553a6a293da747238de470d79d`). Each entry records an
observable difference that is forced or improved by replacing Cobra with
Cling (`devnote-dev/cling` v3.1.0) in Crystal.

## CLI host: Cling instead of Cobra

- **Command definition** — fang's public API takes a `Cling::Command` (or
  `Fang::Command`) rather than `*cobra.Command`. `src/fang/command.cr` adds the
  Fang metadata Cling lacks (`use`, `example`, `group_id`, persistent flags,
  argument validators, help/hidden flags and the built-in completion/man/help
  commands). Plain `Cling::Command` subclasses keep working through Cling's
  `setup`/`pre_run`/`run`/`post_run`/error hooks.
- **Context and signals** — Go's `Execute(ctx, ...)` uses a `context.Context`
  and `WithNotifySignal` uses `signal.NotifyContext`. Crystal/Cling has no
  context parameter, so `Fang.execute` does not take a context and stores the
  requested signals without wrapping command execution in an interruptible
  context. Commands can still raise `Cling::ExitProgram` or exceptions as
  usual.
- **Argument validation** — Cobra validates positional arguments through its
  `Args` field. Here `Cling::Command#fang_args_validator` accepts a proc and
  `Fang.no_args`, `arbitrary_args`, `minimum_n_args`, `maximum_n_args`,
  `exact_args` and `range_args` mirror cobra's helpers. A command with Cling
  `add_argument` declarations is treated as accepting positionals even when it
  has subcommands, rather than raising Cobra's legacy `unknown command` error.
- **Flags** — `add_flag`/`fang_persistent_flag` map Cling's `Option` model to
  cobra-style flags. Cobra's `Args`/flag types that Cling does not model (for
  example arbitrary custom `pflag.Value` implementations) are not exposed;
  string, int, float, bool and multiple values follow Cling's `Value` model.
- **Completion scripts** — Cling does not ship Cobra's shell completion
  generators. The `completion` command and its `bash`, `zsh`, `fish`,
  `powershell` and `nushell` subcommands are installed with the same command
  descriptions/options; the nushell script matches fang's golden exactly, and
  the other shells get interoperable scripts that call the same hidden
  `__complete` protocol.
- **Help command unknown-topic output** — Cling has no Cobra usage template;
  `help` with an unknown topic prints a short usage summary instead of Cobra's
  `Usage:` template.

## Rendering details

- **Default build info** — Go reads `runtime/debug.ReadBuildInfo()` for the
  version/commit. Crystal has no equivalent build-info API, so `Fang::VERSION`
  is generated at compile time from `shard.yml` (`version:`) and used as the
  default version when `with_version` is not supplied. Updating `shard.yml`
  therefore updates both the shard metadata and `--version` in one place.
  Applications embedding Fang can pass `with_version("...")` for their own
  application version. The ported upstream golden fixtures retain the upstream
  `unknown (built from source)` text and the spec harness substitutes
  `Fang::VERSION` when comparing default-version output.
- **Windows VT processing** — `enableVirtualTerminalProcessing` is a no-op on
  non-Windows like upstream; no native Windows console binding is linked in
  this Crystal port.
- **Man pages** — The roff/mango generation is ported directly and produces
  the same structure (`.TH`, `NAME`, `SYNOPSIS`, `DESCRIPTION`, `OPTIONS`,
  `COMMANDS`, `EXAMPLES`); the date header uses the local date at execution
  time.
