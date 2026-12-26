# Agent notes for goose-cli

Standalone zero-allocation pure-Goose Sans-IO CLI argument scanner, typed value
parsers, and aligned help formatter (`namespace cli;`).

## Layout and build config

- `cli.goose` (`namespace cli;`): re-exports `core/types.goose`,
  `core/scanner.goose`, `core/parse.goose`, `core/help.goose`.
- `cli.build`: `exclude = ["scratch", "vendor", "tools", "bench"];`.
- `.litconfig`: `exclude = vendor/, tools/, examples/, .gemini/`,
  `ceiling = 25.0`, `bce = true`.
- `tools/licensing.py`, `tools/logbook.py`.

## Package invariants

- Keep `cli.goose` and `core/*.goose` strictly `std`-only with zero heap
  allocations (`[>..]`), zero C shims, zero `os` imports, and zero mutable
  globals.
- Keep `goose check --bce-lines` at 0 kept BCE across package modules, examples,
  and tests.
- Keep `Scanner` generic over `argv: const S[:]` so `os::args()`,
  fixed byte-buffer arrays (`u8[..N][M]`), and static test slices (`const u8[:][N]`)
  work without copying.
- Avoid global UFCS extensions (such as `try_push`) to prevent collisions with
  downstream packages.

## Verification commands

- `just fmt` / `just fmt-check` (`goose format --check .`)
- `just license-check` (`python tools/licensing.py --check`)
- `just logbook` / `just logbook-check` (`python tools/logbook.py --check`)
- `just lint` (`logbook-check`, `fmt-check`, `license-check`, and `ruff` when available)
- `just check` (`goose check --stacks --stats --bce-lines`, `goose-lit check .`)
- `just test` (`goose-lit tests`, `goose-lit gate . 25`, `goose-lit crap . --threshold 25.0`)

## Logbook contract

- Tags in `.goose` files outside excluded directories follow:
  - `// Defense(<class>): <reason >= 15 chars> Cost: <impact >= 15 chars>`
  - `// Invariant(<ref>): <reason >= 15 chars> Cost: <impact >= 15 chars>`
  - `// Quirk(<peer/OS>): <reason >= 15 chars> Cost: <impact >= 15 chars>`
- Run `python tools/logbook.py` to regenerate LF-only `docs/internals.md`.
