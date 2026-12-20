# Fang v2 Upgrade Guide

This guide helps port v1 Fang applications to the v2 API. The Crystal port
starts at Fang v2.1.0 semantics; upstream Go migration notes are kept below and
adapted to the Crystal API.

## Quick Start

Add the shard to `shard.yml`:

```yaml
dependencies:
  fang:
    github: dsisnero/fang.cr
```

Then run `shards install` and require it:

```crystal
require "fang"
```

For most applications the v2 API is a drop-in replacement for the v1 rendering
behavior; only the Cobra host is replaced by Cling.

## Breaking Changes

### Cling instead of Cobra

The Crystal port takes a `Cling::Command` (or `Fang::Command`) rather than a
Cobra `*cobra.Command`. Fang metadata is available through extension methods
and `Fang::Command`:

```crystal
# Help topic / grouping command (no run handler)
root = Fang::Command.new("example", short: "A simple example program!")

# Runnable command with arguments, options and help
root = Fang::Command.create(
  "example",
  short: "A simple example program!",
) do |cmd, args, opts|
  cmd.fang_stdout.puts "Hello!"
end
```

Plain `Cling::Command` subclasses continue to work through Cling's `setup`,
`arguments`, `options`, `pre_run`, `run`, `post_run` and error hooks.

### Lip Gloss v2

Fang v2 uses Lip Gloss v2 semantics. The Crystal port depends on
[dsisnero/lipgloss](https://github.com/dsisnero/lipgloss) v2.1.1 and
[dsisnero/colorprofile](https://github.com/dsisnero/colorprofile). If you are
migrating custom Go themes, see the upstream
[Lip Gloss v2 upgrade guide](https://github.com/charmbracelet/lipgloss/blob/v2/UPGRADE_GUIDE_V2.md);
in Crystal the same `Lipgloss::Style` and `Fang::ColorScheme` concepts apply.

## New Features

### Adaptive Themes

Fang v2 introduces `with_color_scheme_func` / `WithColorSchemeFunc`, which lets
you create themes that adapt to the terminal's background color:

```crystal
Fang.execute(
  root,
  Fang.with_color_scheme_func(->(ld : Fang::LightDarkFunc) do
    Fang::ColorScheme.new(
      base: ld.call(Lipgloss::Color.from_hex("#FF6B6B"), Lipgloss::Color.from_hex("#4ECDC4")),
      title: ld.call(Lipgloss::Color.from_hex("#95E1D3"), Lipgloss::Color.from_hex("#F38181")),
      # ...
    )
  end)
)
```

The old `with_theme` / `WithTheme` option still works but is deprecated:

```crystal
# Still works, but deprecated
Fang.execute(root, Fang.with_theme(my_color_scheme))

# Preferred in v2
Fang.execute(root, Fang.with_color_scheme_func(->(_ld : Fang::LightDarkFunc) { my_color_scheme }))
```

### Automatic Color Downsampling

Color downsampling is automatic through `Colorprofile` and `Lipgloss`. Styled
output works on TrueColor, 256-color, 16-color and ASCII/no-TTY targets
without configuration.

### Windows VT Processing

The upstream Windows VT-processing hook is exposed as
`Fang.enable_virtual_terminal_processing`, which is a no-op on non-Windows
platforms. The Crystal port documents the lack of a native Windows console
binding in [divergences](divergences.md).

## Recommended Migration Steps

1. Replace Cobra imports/usage with Cling commands and `Fang::Command` where
   you need fang's Cobra-compatible metadata.
2. Add `fang` to `shard.yml` and run `shards install`.
3. Move custom themes to `with_color_scheme_func` with a light/dark function.
4. Run your CLI on different terminals and color profiles to verify output.
5. Update tests to compare golden output or assertions against the Crystal
   port.

## Need Help?

- Read the [README](../README.md) and [porting plan](../plans/parity.md)
- Check the [divergences](divergences.md) and [resuming guide](resuming.md)
- Open an issue at [dsisnero/fang.cr](https://github.com/dsisnero/fang.cr/issues)

---

Based on [Fang](https://github.com/charmbracelet/fang) by Charm. Part of
[Charm](https://charm.sh).
