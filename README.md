# fang

Crystal port of [charmbracelet/fang](https://github.com/charmbracelet/fang)
v2.1.0 with [`devnote-dev/cling`](https://github.com/devnote-dev/cling) as the
Cobra replacement.

The CLI starter kit for Cling applications:

- Fully styled help and usage pages
- Styled errors with usage hints
- Automatic `--version` (with abbreviated commit SHA)
- Hidden `man` command generating roff man pages
- `completion` command with `bash`, `zsh`, `fish`, `powershell` and `nushell`
- Themeable color schemes (default and ANSI, adaptive light/dark)
- Custom help sections and examples rendering
- Silent usage output on errors (help is not shown after a user error)

## Installation

Add the dependency to your `shard.yml`:

```yaml
dependencies:
  fang:
    github: dsisnero/fang
```

Run `shards install`.

## Usage

```crystal
require "fang"

root = Fang::Command.create(
  "example",
  short: "A simple example program!",
  long: "A longer description shown at the top of help."
) do |cmd, args, opts|
  cmd.fang_stdout.puts "Hello, #{opts.get?("name").try(&.raw) || "world"}!"
end

root.add_flag "name", description: "your name", type: :single, default: "world"

Fang.execute(root)
```

Use `Fang::Command.new` (no run block) for commands that only group
subcommands or act as additional help topics, matching Cobra's non-runnable
commands.

`Fang.execute` returns `nil` on success or an `Exception` after printing the
error with the configured error handler. Use `Fang.execute!` to raise instead.

### Options

The Go `Option` constructors are available in snake_case:

```crystal
Fang.execute(
  root,
  Fang.with_version("v1.0.0"),
  Fang.with_commit("abcdef1234"),
  Fang.without_completions,
  Fang.without_manpage,
  Fang.with_color_scheme_func(->(ld : Fang::LightDarkFunc) { Fang.ansi_color_scheme(ld) })
)
```

Other options: `with_theme` (deprecated), `without_version`,
`with_error_handler`, `with_help_sections` and `with_notify_signal`.

### Cling commands

Fang works with plain `Cling::Command` subclasses as well as `Fang::Command`.
Fang layers the metadata Cling does not provide (`use`, `example`, `group_id`,
persistent flags, argument validators and built-in commands) onto
`Cling::Command`; Cling's `setup`, `arguments`, `options`, `pre_run`, `run`,
`post_run` and error hooks keep working.

## Development

```bash
make format
make lint
make test
make inventory
```

See [AGENTS.md](AGENTS.md), [plans/parity.md](plans/parity.md) and
[docs/divergences.md](docs/divergences.md) for the porting workflow, pinned
upstream revision and documented divergences.

## Contributors

- [Dominic Sisneros](https://github.com/dsisnero) - creator and maintainer
