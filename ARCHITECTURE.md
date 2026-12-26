# Architecture

`goose-cli` separates token/error types, argv scanning, typed value parsing, and aligned usage formatting behind an acyclic pure-Goose import graph (`namespace cli;`).

## Design principles

1. Zero heap allocation and zero copies: `Scanner` stores only integer offsets and boolean flags. `next` and `take_value` return borrowed `const u8[:]` slices directly into the caller's `argv: const S[:]`.
2. Freestanding pure Goose: modules import only `std` and sibling `cli` modules, with zero `os` calls, zero C shims, and zero mutable globals.
3. Transactional help formatting: `format_help`, `format_commands`, and `format_usage` accept fixed (`u8[..N]`) or growable (`u8[>..]`) buffers and roll back to entry length via `defer if !committed` on `Error.BufferTooSmall`.
4. Zero kept bounds checks: every slice and index operation is `checkfree` and verified with `goose check --bce-lines` (0 kept BCE).

## Import DAG

- `core/types.goose` -> `std`
- `core/scanner.goose` -> `std`, `core.types`
- `core/parse.goose` -> `std`, `core.types`, `core.scanner`
- `core/help.goose` -> `std`, `core.types`
- `cli.goose` -> `std`, `core.types`, `core.scanner`, `core.parse`, `core.help`

See [docs/internals.md](docs/internals.md) for extracted defense and invariant annotations.
