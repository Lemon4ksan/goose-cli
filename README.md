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

## Performance

Measured on AMD Ryzen 5 5500U with Radeon Graphics (Windows 10, `goose v2026.6-56-g5050acc1` + `clutch 0.1.0` at `-O2`, pure Goose, 0 C shims; median of 11 rounds via `just bench`):

| Workload | Avg input | Median latency | Throughput | Rate |
|---|---:|---:|---:|---:|
| `scan_full_argv` (14 args) | 177 B | 295.77 ns/op | 598 MB/s | 3.38 Mops/s |
| `scan_match_flag_fold` (8 args) | 139 B | 220.01 ns/op | 631 MB/s | 4.55 Mops/s |
| `parse_u64` | 6 B | 5.39 ns/op | 1,204 MB/s | 185.25 Mops/s |
| `parse_i64` | 7 B | 7.48 ns/op | 1,002 MB/s | 133.62 Mops/s |
| `parse_bool` | 3 B | 3.92 ns/op | 827 MB/s | 254.60 Mops/s |

Compiler invariants (`just check`): `0 kept BCE` (685/685 checks elided across `cli.goose`, `examples/hello_cli.goose`, `bench/bench_cli.goose`, and all 3 test suites via `goose check --bce-lines`), and `0 data stacks + 0 global stacks = 0 regions` on `cli.goose` (`goose check --stacks`).

Reproduce locally:

```sh
just bench
```

## Verification

```sh
just check
just test
just bench
```

## License

Apache License 2.0. See [LICENSE](LICENSE).

Copyright (c) 2026 Lemon4ksan (Komolov Arsenii).
