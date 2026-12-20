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
- **Automatic `--version`**: set it to a version of your choice (Crystal has no
  Go-style build info; without `with_version` fang reports
  `unknown (built from source)`)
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

For a runnable command, use `Fang::Command.create` and implement the handler.
You can also subclass `Cling::Command` directly; Cling's `setup`, `arguments`,
`options`, `pre_run`, `run`, `post_run` and error hooks keep working:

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
