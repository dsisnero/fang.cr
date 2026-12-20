# Fang

<p>
    <img width="485" alt="Charm Fang" src="https://github.com/user-attachments/assets/3f34ea01-3750-4760-beb2-a1b700e110f5">
</p>
<p>
    <a href="https://github.com/dsisnero/fang.cr/releases"><img src="https://img.shields.io/github/release/dsisnero/fang.cr.svg" alt="Latest Release"></a>
    <a href="https://github.com/dsisnero/fang.cr"><img src="https://img.shields.io/badge/crystal-shard-6b50ff" alt="Crystal Shard"></a>
</p>

The CLI starter kit. A small, experimental library for batteries-included
[Cling][cling] applications. This is the Crystal port of
[charmbracelet/fang][fang] v2.1.0 — Cling replaces Cobra as the command
framework.

<p>
    <img width="859" alt="The Charm Fang mascot and title treatment" src="https://github.com/user-attachments/assets/5c35e1fa-9577-4f81-a879-3ddb4d4a43f0" />
</p>

## Features

- **Fancy output**: fully styled help and usage pages
- **Fancy errors**: fully styled errors
- **Automatic `--version`**: defaults to `Fang::VERSION`, which is read from
  `shard.yml` at compile time, or set it to a version of your choice with
  `with_version`
- **Manpages**: Adds a hidden `man` command to generate _manpages_ using a port
  of [mango][mango] and roff[^1]
- **Completions**: Adds a `completion` command to generate shell completions
  for `bash`, `zsh`, `fish`, `powershell` and `nushell`
- **Themeable**: use the built-in theme, or make your own (including adaptive
  light/dark color schemes)
- **UX**: Silent `usage` output (help is not shown after a user error)

[fang]: https://github.com/charmbracelet/fang
[cling]: https://github.com/devnote-dev/cling
[mango]: https://github.com/muesli/mango

[^1]:
    Default Cobra man pages generate one man page for each command. This is
    generally fine for programs with a lot of subcommands, like git, but it is
    overkill for smaller programs. Mango also uses _roff_ directly instead of
    converting from markdown, so it should render better looking man pages.
    The Crystal port keeps that roff pipeline in `src/fang/manpage.cr`.

> [!TIP]
>
> Upgrading from Fang v1? Check out the
> [upgrade guide](docs/upgrade_guide_v2.md).

## Why Fang?

**Fang is not a CLI parser.** Cling (the Crystal replacement for Cobra) already
does command routing, argument/option parsing and lifecycle hooks. Fang is the
opinionated **presentation and command-lifecycle layer** on top of it. You keep
your Cling commands; Fang turns their default library output into a complete,
styled CLI experience without writing a help renderer, error printer, manpage
generator or completion wiring yourself.

The easiest way to see the distinction is to look at what each layer owns:

| Concern | Cling alone | Cobra (Go) | Fang on Cling (this port) |
| --- | --- | --- | --- |
| Command tree, aliases, parsing, hooks | Yes | Yes | Uses Cling |
| Help flag / `help [command]` | Base `Command` is unopinionated; you wire them (or extend `MainCommand`) | Yes, plain templates | Added automatically with styled help |
| Styled help, usage, examples, flags | No | No (plain templates) | Yes, with adaptive themes and width handling |
| Styled errors and usage hint | No | Basic `Error:` | Yes: `ERROR` badge, wrapped message, `Try --help for usage.` |
| Command groups, help topics, examples metadata | Not built in | Yes, via Cobra fields/templates | Layered onto Cling commands and rendered by Fang's help |
| Persistent flags | `inherit_options` copies options at `add_command` time | Yes | `fang_persistent_flag` with ancestor lookup |
| Automatic `--version` | Optional `MainCommand` printing a fixed string | Yes when `Version` is set | Yes, with commit abbreviation, fallback and opt-out |
| Hidden `man` command | No | Not a built-in command | Yes, generates roff manpages |
| Completion command | No | Default command (bash/zsh/fish/powershell) | Yes, plus nushell and `--no-descriptions` handling |
| Custom help sections / theme API | No | No | `HelpSection`, `ColorScheme`, `ColorSchemeFunc`, `ErrorHandler` |
| Terminal color downsampling / profile detection | No | No | Yes, via Lipgloss + Colorprofile |
| Test-width/golden-friendly output | Basic formatter | Templates | Yes, columns/wrapping/truncation with `__FANG_TEST_WIDTH` |

### What Cling gives you

Cling is deliberately modular: you define commands by subclassing
`Cling::Command`, declare arguments and options in `setup`, and implement
`run`/`pre_run`/`post_run`. It parses input, resolves subcommands and gives you
a `Formatter` for a basic plain-text help template. It does not install help or
version commands automatically, does not style anything, and has no concept of
command groups, examples, manpages, shell completion or styled error panels.

### What Cobra gives you (and why Fang exists upstream)

Cobra is Go's established CLI framework. It provides the command/flags model,
default help/usage templates, groups/help topics, completion generation and
version flags. Its help and error output is still plain text and template
driven. Fang exists because most applications want more than the default
templates: a styled help page, styled and consistent errors, examples and
groups rendered cleanly, manpages generated from the command tree, adaptive
light/dark themes, color profile downsampling, and built-in completion
commands including nushell. Fang's job is to apply that layer around a Cobra
command tree.

### What this Crystal port adds beyond Cling

In this port Cling replaces Cobra as the parser/host, and Fang supplies the
batteries:

- **One-call setup**: `Fang.execute(root)` installs `-h/--help`, `help
  [command]`, `-v/--version`, the hidden `man` command and the `completion`
  command, then executes the command tree.
- **Styled help and UX**: title/usage/examples/commands/flags sections,
  aligned columns, terminal-width wrapping and truncation (capped at 120
  columns), multiline flag descriptions, default values, title-cased first
  words, and command groups/help topics.
- **Styled errors**: a themed `ERROR` panel, wrapped error text, and a
  `Try --help for usage.` hint for recognized usage errors; default usage
  output is suppressed after errors. `with_error_handler` lets you replace it.
- **Themes**: `DefaultColorScheme` (adaptive light/dark), `AnsiColorScheme`,
  `ColorSchemeFunc` and `Styles`; output is automatically downsampled to the
  terminal's color profile through Lipgloss/Colorprofile.
- **Cobra-style metadata on Cling commands**: `use`, `example`, `group_id`,
  persistent flags, argument validators (`Fang.no_args`, `exact_args`, etc.),
  help topics, aliases, hidden flags/commands and Cobra-compatible flag
  parsing/error messages.
- **Manpages and completions**: a hidden `man` command that builds roff
  manpages from the command tree, and a `completion` command with `bash`,
  `zsh`, `fish`, `powershell` and `nushell`.
- **Options that opt out**: `without_completions`, `without_manpage`,
  `without_version`, `with_version`, `with_commit`, `with_theme`,
  `with_help_sections`, `with_error_handler`, `with_notify_signal`.

### In practice

With Cling alone you write the parser **and** wire presentation/lifecycle
boilerplate. With Fang you write the same Cling commands and wrap execution
once:

```crystal
root = GreetCommand.new   # a normal Cling::Command subclass
if error = Fang.execute(root)
  exit 1
end
```

Your Cling arguments, options, subcommands and hooks (`pre_run`, `run`,
`post_run`, `on_error`) remain in charge of behavior. Fang only owns what the
user sees: help, usage, errors, version, manpages, completions and color/theme
handling. Try the ported vendor example to see the difference:

```console
$ make build-examples
$ bin/examples/cling_example --help
$ bin/examples/cling_example --version
$ bin/examples/cling_example --nope
$ bin/examples/cling_example sub --help
$ bin/examples/cling_example completion nushell | head
$ bin/examples/cling_example man | head
```

Use Fang when you are building a real terminal CLI with Cling and want a
consistent, polished UX with minimal code. You do not need Fang for tests that
only exercise Cling's parser or for tiny internal tools that are happy with
plain `Cling::Formatter` output. See
[docs/why-fang.md](docs/why-fang.md) for a longer comparison and a feature
walkthrough.

## Usage

Add the dependency to your `shard.yml`:

```yaml
dependencies:
  fang:
    github: dsisnero/fang.cr
```

Then run `shards install`.

To use it, invoke `Fang.execute` passing your root `Fang::Command` (or any
`Cling::Command`):

```crystal
require "fang"

root = Fang::Command.new(
  "example",
  short: "A simple example program!",
)

if error = Fang.execute(root)
  exit 1
end
```

That's all there is to it!

### Using with Cling

Fang is built on Cling. Define a normal `Cling::Command` subclass with
`setup` and `run`, then pass it to `Fang.execute`. Fang adds styled help,
`--version`, the hidden `man` command and completions, and calls Cling's
`pre_run`, `run`, `post_run` and error hooks as usual:

```crystal
require "fang"

class GreetCommand < Cling::Command
  def setup : Nil
    @name = "greet"
    @summary = "Greets a person"
    @description = "A small example showing Cling arguments and options."

    add_argument "name", description: "the person to greet", required: true
    add_option 'c', "caps", description: "greet with capitals"
    add_option "suffix", description: "punctuation suffix", type: :single, default: "!"
  end

  def run(arguments : Cling::Arguments, options : Cling::Options) : Nil
    suffix = options.get?("suffix").try(&.as_s?) || "!"
    message = "Hello, #{arguments.get("name").as_s}#{suffix}"
    message = message.upcase if options.has?("caps")
    stdout.puts message
  end
end

root = GreetCommand.new
if error = Fang.execute(root)
  exit 1
end
```

With this command:

```console
$ greet Ada --caps --suffix=!!
HELLO, ADA!!

$ greet --help
# styled fang help with arguments, options and fang's built-in flags
```

Cling's own command metadata (`@name`, `@summary`, `@description`,
`add_argument`, `add_option`, `add_aliases`, `add_command`, `pre_run`, `run`,
`post_run`, `on_error`) keeps working. Fang adds the extra fields Cling does not
have as extension methods: `use`, `example`, `group_id`, `fang_persistent_flag`,
`fang_add_group` and `fang_args_validator`.

### Fang::Command convenience syntax

For a runnable command without a class, use `Fang::Command.create`:

```crystal
root = Fang::Command.create(
  "example",
  short: "A simple example program!",
) do |cmd, args, opts|
  cmd.fang_stdout.puts "Hello!"
end

if error = Fang.execute(root)
  exit 1
end
```

`Fang.execute` returns `nil` on success or the error after printing it with the
configured error handler. Use `Fang.execute!` to raise instead.

### Full example

The repository contains two complete ports of upstream
[`vendor/fang/example/main.go`](vendor/fang/example/main.go) with the same
commands, flags, command groups, aliases, examples and errors:

- [`examples/fang_example.cr`](examples/fang_example.cr) — `Fang::Command`
  builder syntax
- [`examples/cling_example.cr`](examples/cling_example.cr) — plain
  `Cling::Command` subclass syntax

Both examples demonstrate Crystal's stdlib **ECR** template system for the
`--format=ecr` mode using [`examples/message.ecr`](examples/message.ecr)
(compiled into the binary at build time), alongside `--format=json` and the
default `table` output. `--format` takes a value with either
`--format=json` or `--format json`; `--json` is not a separate flag.

Build them incrementally with `make build-examples`, which only rebuilds an
example when that example, an ECR template, or a file in `src/` changes:

```console
$ make build-examples
$ bin/examples/fang_example --help
$ bin/examples/cling_example --help
```

### Options

The Go option constructors are available in Crystal snake_case:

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

`Fang::VERSION` is generated at compile time from this shard's `shard.yml`
(`version:`), so that is the single place to bump the library release:
`Fang.execute` uses it automatically for `--version` when no explicit version
is given. Applications using Fang should pass `with_version("my-app-version")`
if they want their own application version instead of the Fang shard version.

Available options:

- `with_version`, `with_commit`, `without_version`
- `without_completions`, `without_manpage`
- `with_color_scheme_func`, `with_theme` (deprecated)
- `with_error_handler`, `with_help_sections`, `with_notify_signal`

### Custom help sections

```crystal
sections = ->(cmd : Cling::Command) do
  [
    Fang::HelpSection.new(
      title: "environment",
      items: [
        Fang::HelpItem.new("APP_DEBUG", "Enable debug mode"),
        Fang::HelpItem.new("APP_LOG_LEVEL", "Set the log level"),
      ],
      text: "Variables override flags."
    ),
  ]
end

Fang.execute(root, Fang.with_help_sections(sections))
```

### Completions and man pages

By default fang adds a hidden `man` command and a `completion` command. The
nushell completion script matches upstream fang; the other shells receive
interoperable completion scripts targeting the same `__complete` protocol.
Use `without_manpage` or `without_completions` to opt out.

## Documentation

- [Why Fang? — Cling/Cobra comparison](docs/why-fang.md)
- [Porting plan and parity status](plans/parity.md)
- [Developer entrypoint](AGENTS.md)
- [Intentional divergences](docs/divergences.md)
- [Upgrading from Fang v1](docs/upgrade_guide_v2.md)
- [Changelog](CHANGELOG.md)

## Development

```bash
make install
make format
make lint
make test
make inventory
make build-examples
```

## Contributing

See [AGENTS.md](AGENTS.md) for the porting workflow and gates. Issues and pull
requests are welcome at
[dsisnero/fang.cr](https://github.com/dsisnero/fang.cr).

## Feedback

This port tracks the upstream [Charm Fang][fang] project. For the Crystal port,
open an issue on [dsisnero/fang.cr](https://github.com/dsisnero/fang.cr). For
upstream Charm:

- [Twitter](https://twitter.com/charmcli)
- [Discord](https://charm.sh/chat)
- [The Fediverse](https://mastodon.social/@charmcli)

## License

[MIT](./LICENSE)

---

Based on [Fang](https://github.com/charmbracelet/fang) by Charm, released under
the MIT license. Part of [Charm](https://charm.sh).

<a href="https://charm.sh/"><img alt="The Charm logo" src="https://stuff.charm.sh/charm-badge.jpg" width="400"></a>

Charm热爱开源 • Charm loves open source
