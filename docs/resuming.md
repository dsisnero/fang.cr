# Resuming work

1. Read [plans/parity.md](../plans/parity.md) and
   [AGENTS.md](../AGENTS.md) (or `CLAUDE.md`).
2. Confirm the working tree and gates:

   ```bash
   git status --short
   make format
   make lint
   make test
   make inventory
   ```

   On an external/network volume keep `CRYSTAL_CACHE_DIR` off the repo volume;
   the Makefile defaults it to `temp/crystal-cache`.

3. If the store is missing (`plans/project/`), initialize it from the committed
   seed with `make porting-init`.
4. For an upstream comparison, the pinned checkout is `vendor/fang` at
   `v2.1.0` / `f7b70efb6ad49e553a6a293da747238de470d79d`. Upstream tests and
   goldens live in `vendor/fang/testdata`; the Crystal copies are in
   `spec/testdata`.
5. Follow the porting loop in `AGENTS.md`: port behavior/tests first, update
   the ledger with `porting update`, export the seed, refresh the plan and
   commit atomically.
6. Releases track upstream tags (currently `v2.1.0`); bump `version:` in
   `shard.yml` only (`Fang::VERSION` is read from it at compile time), then
   update `CHANGELOG.md`, docs and the release tag.
