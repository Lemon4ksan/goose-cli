# goose-cli

<p>
  <a href="https://github.com/Lemon4ksan/goose-cli/actions/workflows/ci.yml"><img src="https://img.shields.io/github/actions/workflow/status/Lemon4ksan/goose-cli/ci.yml?branch=main&style=flat-square" alt="CI"></a>
  <a href="https://github.com/Lemon4ksan/goose-cli/releases"><img src="https://img.shields.io/github/v/release/Lemon4ksan/goose-cli?style=flat-square" alt="Release"></a>
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-Apache%202.0-lightgrey.svg?style=flat-square" alt="License"></a>
  <a href="https://github.com/aardappel/goose"><img src="https://img.shields.io/badge/goose-v2026.5+-1f2328.svg?style=flat-square" alt="Goose"></a>
</p>

Zero-allocation CLI argument scanner, strict typed value parsers, and aligned help formatter (`namespace cli;`, `std`-only, `wasm32`-clean) for [Goose](https://github.com/aardappel/goose).

## Quick start

```goose
import std;
import cli from "github.com/Lemon4ksan/goose-cli@v0.1.0";

fn main() {
    let argv: const u8[:][5] = ["app", "-v", "--port=8080", "--mode", "compact"];
    let modes: const u8[:][3] = ["classic", "compact", "vertical"];

    var sc = cli::new_scanner(1);
    loop {
        let tok = cli::next(sc, argv[..]);
        if tok.kind == cli::TokenKind.End { break; }
        if cli::match_flag(tok, "verbose", 'v') {
            assert(cli::expect_no_value(tok) == cli::Error.Ok);
        } else if cli::match_flag(tok, "port", 'p') {
            let port, err = cli::take_u64_range(sc, argv[..], 1, 65535);
            assert(err == cli::Error.Ok && port == 8080);
        } else if cli::match_flag(tok, "mode", 'm') {
            let idx, err = cli::take_enum(sc, argv[..], modes[..]);
            assert(err == cli::Error.Ok && idx == 1);
        }
    }
}
```

## Features and layout

- Zero-allocation argument scanner (`core/scanner.goose`): `Scanner` and `next` scan generic `argv: const S[:]` (works identically with `os::args()`, fixed byte-buffer arrays, and `const u8[:][N]`), supporting `--flag=val`, `--flag val`, `-f`, combined short clusters (`-sS`), attached short values (`-p8080`), bare `-` as positional stdin, `--` end-of-options sentinel, NUL rejection, `remaining`, `token_arg`, `take_value`, and exact or case-folded flag matching (`match_flag`, `match_flag_fold`).
- Strict typed value parsers (`core/parse.goose`): `parse_u64`, `parse_u64_range`, `parse_u32`, `parse_u32_range`, `parse_i64` (handles `i64` min `-9223372036854775808` without signed overflow), `parse_i64_range`, `parse_bool`, `parse_enum`, plus paired `take_*` and `take_opt_bool` scanner helpers.
- Aligned help formatting (`core/help.goose`): `OptionSpec`, `CommandSpec`, `format_help`, `format_commands`, and `format_usage` write aligned columns into fixed (`u8[..N]`) or growable (`u8[>..]`) caller buffers with transactional rollback on `Error.BufferTooSmall`.
- Core types (`core/types.goose`): `Error`, `error_name`, `TokenKind`, `Token`, and `Scanner`.

## Verification

```sh
just check
just test
```

## License

Apache License 2.0. See [LICENSE](LICENSE).

Copyright (c) 2026 Lemon4ksan (Komolov Arsenii).
