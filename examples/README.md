# Examples

Both examples are Crystal ports of upstream
[`vendor/fang/example/main.go`](../vendor/fang/example/main.go) and expose the
same commands, flags, command groups, aliases, examples and errors.

- `fang_example.cr` — written with `Fang::Command` / `Fang::Command.create`.
- `cling_example.cr` — written with `Cling::Command` subclasses (`setup` and
  `run`).

Build both (incrementally, rebuilding only when `src/` or the example changes):

```bash
make build-examples
```

Run one:

```bash
bin/examples/fang_example --help
bin/examples/cling_example --help
bin/examples/fang_example --format=ecr
bin/examples/cling_example --format=json
```

The examples use Crystal's stdlib `ECR` templating for the `--format=ecr`
mode; `examples/message.ecr` is compiled into the binaries at build time.

`--format` takes a value (`table`, `json`, or `ecr`). Use either form:

```bash
bin/examples/fang_example --format=json
bin/examples/fang_example --format json
bin/examples/fang_example --format=ecr
bin/examples/fang_example --format=table
```

`--format --json` is not a separate `--json` flag: `--json` is consumed as the
format value and rejected as an unsupported format.
