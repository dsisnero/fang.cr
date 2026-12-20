# Why Fang? (Cling / Cobra comparison)

Fang is a **CLI UX layer**, not a command-line parser. This document explains
the boundary between Cling, Cobra and Fang so you can decide exactly what you
get by adding Fang and what remains yours to own.

## Mental model

```text
your application logic
        │
        ▼
your commands (Cling::Command or Fang::Command)
        │  command tree, arguments, options, hooks, behavior
        ▼
Fang (this shard)
        │  styled help/usage/errors, themes, version, manpages,
        │  completion commands, help sections, Cobra-style metadata
        ▼
Cling (Cobra replacement)
        │  parsing, subcommand resolution, option/argument values,
        │  lifecycle hooks, I/O and stream properties
        ▼
Crystal runtime / terminal
```

Fang never parses flags or decides which subcommand runs. Cling does that. Fang
answers the questions that come after parsing:

- What does `--help` look like?
- What does an invalid flag or missing argument look like?
- Does `--version` exist, and what does it print?
- How are examples, command groups, help topics and multiline flags rendered?
- Are there `man` and shell-completion commands?
- Do colors adapt to the terminal background and downsample for limited color
  profiles?
- How can a library user customize any of the above?

## Side-by-side responsibilities

### Cling alone

Cling gives you:

- `Cling::Command` subclasses with `setup`, `run`, `pre_run`, `post_run`,
  `on_error`, `stdin`/`stdout`/`stderr`.
- Arguments and options with `add_argument` / `add_option`.
- Subcommand routing, aliases, parsing and default validation hooks.
- A plain `Cling::Formatter` you can call manually from `help_template`.

Cling deliberately does **not** give you a default help flag/command, styled
output, error panels, command groups, examples rendering, persistent flags
across arbitrary ancestors, manpages, completions, terminal width handling,
adaptive themes or color-profile downsampling. In Cling, those are application
concerns.

### Cobra alone (Go upstream)

Cobra gives you:

- The command tree, pflag flags, positional argument validators, persistent
  flags, aliases, hidden commands, command groups and help topics.
- Default plain help/usage templates and a default `completion` command.
- `Version` support when set.
- Hooks (`PersistentPreRun`, `PreRun`, `Run`, `PostRun`, etc.).

Cobra's out-of-the-box experience is still plain template output. Upstream Fang
exists to replace that presentation and add UX: styled help and errors, manpage
generation, nushell completion, adaptive themes, color downsampling, examples
rendering, sections and richer error hints.

### This Crystal port: Fang on Cling

In this repository Cling is the host instead of Cobra. Fang supplies the
Cobra-compatible metadata and presentation layer on top of Cling:

- `Fang::Command` and `Cling::Command` extensions for `use`, `example`,
  `group_id`, persistent flags, aliases, hidden flags/commands and argument
  validators.
- Automatic built-in flags/commands: `-h/--help`, `help [command]`,
  `-v/--version` (with commit abbreviation and fallback), hidden `man`, and
  `completion` (`bash`, `zsh`, `fish`, `powershell`, `nushell`).
- Styled help: title, usage block, examples block, command groups, help topics,
  flags with defaults and multiline descriptions, custom help sections,
  terminal-width wrapping/truncation and aligned columns.
- Styled errors: `ERROR` badge, wrapped/title-cased error text and
  `Try --help for usage.` for usage errors; pluggable `ErrorHandler`.
- Theme system: `DefaultColorScheme`, `AnsiColorScheme`, `DefaultTheme`,
  `ColorSchemeFunc`, `Styles`, `with_theme` / `with_color_scheme_func`.
- Color handling through Lipgloss + Colorprofile: truecolor, ANSI256, ANSI,
  ASCII and no-TTY profiles, with raw-mode terminal background detection.
- Manpage and completion command wiring, plus options to disable or configure
  built-ins.

## What you still write

Fang is not a framework for your business logic. You still define:

- Your command classes or `Fang::Command` trees.
- Arguments and options, their types/defaults/descriptions.
- What `run` does, including calling `stdout.puts`, raising errors, or using
  `Cling::ExitProgram`.
- Any validators beyond the helpers Fang provides (`no_args`,
  `arbitrary_args`, `minimum_n_args`, etc.).
- Application-specific help content (long descriptions, examples, custom
  sections).

If you already subclass `Cling::Command`, the integration is one line:

```crystal
if error = Fang.execute(root)
  exit 1
end
```

## Concrete before/after

A Cling command with only Cling wired manually has no styled help, no automatic
`--version`, no `man`, no completion commands and a plain `Formatter` output.
The same command wrapped with `Fang.execute(root)` gains:

```console
$ ./greet Ada --caps --suffix=!!
HELLO, ADA!!

$ ./greet --help        # styled help + built-in flags/commands
$ ./greet --version     # "greet version <Fang::VERSION from shard.yml>"
$ ./greet --nope        # styled error + Try --help for usage.
$ ./greet man | head    # roff manpage
$ ./greet completion nushell | head
```

You can opt out of any built-in with `without_manpage`,
`without_completions`, `without_version`, or customize output with
`with_color_scheme_func`, `with_help_sections`, `with_error_handler` and
`with_version`/`with_commit`.

## When to use Fang

- You have a Cling CLI and want a polished, consistent terminal UX without
  hand-writing a formatter and error renderer.
- You want Charm/lipgloss styling, adaptive light/dark colors and automatic
  color-profile downsampling.
- You want built-in help/version/man/completion commands and Cobra-style
  metadata on Cling commands.
- You need golden-testable help output (including width control via
  `__FANG_TEST_WIDTH`).
- You are porting a Go Fang/Cobra CLI and want familiar behavior.

## When not to use Fang

- You only need Cling's parser for tests or a tiny internal tool, and plain
  `Cling::Formatter` output is sufficient.
- You want to implement all presentation and lifecycle behavior yourself.
- You need Go `context.Context` cancellation semantics in the framework itself;
  see [intentional divergences](divergences.md) for the documented signal/context
  difference.
