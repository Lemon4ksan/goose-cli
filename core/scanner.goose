// SPDX-License-Identifier: Apache-2.0
// Copyright (c) 2026 Lemon4ksan

// Zero-allocation argv scanner supporting `--flag=val`, `--flag val`, `-f`, `-sS`, `-p8080`, `-`, and `--`.
namespace cli;

import std;

import .types;

// Constructs a scanner starting at `start_idx` (defaults to `1` to skip `argv[0]`).
checkfree fn new_scanner(start_idx: i64 = 1) -> Scanner {
    let idx = if start_idx < 0 { 0 } else { start_idx };
    return Scanner { idx: idx, .. };
}

// Returns true when `s` contains an embedded NUL byte (`0x00`).
checkfree fn has_nul_byte(s: const u8[:]) -> bool {
    for c in s {
        if c == 0 { return true; }
    }
    return false;
}

// Validates a long flag name (`[a-zA-Z0-9]` followed by `[a-zA-Z0-9._-]*`).
// Rejects empty names (`--=val`), leading hyphens (`---foo`), and control or punctuation bytes.
// Defense(flag-syntax): Rejects empty names, leading hyphens, and non-identifier bytes in long flag keys.
// Cost: malformed tokens like "--=val" or "---flag" could collide with positional parsing or inject switch keys.
checkfree fn is_valid_flag_name(name: const u8[:]) -> bool {
    guard name.len > 0 else { return false; }
    let first = name[0];
    let first_ok = (first >= 'a' && first <= 'z')
        || (first >= 'A' && first <= 'Z')
        || (first >= '0' && first <= '9');
    guard first_ok else { return false; }
    for c in name {
        let alnum = (c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') || (c >= '0' && c <= '9');
        guard alnum || c == '-' || c == '_' || c == '.' else { return false; }
    }
    return true;
}

checkfree fn find_eq_from(s: const u8[:], start: i64) -> i64 {
    guard start >= 0 && start <= s.len else { return -1; }
    var i = start;
    while i < s.len {
        if s[i] == '=' { return i; }
        i = i + 1;
    }
    return -1;
}

// Returns the number of unconsumed whole `argv` elements remaining after the current cursor.
checkfree fn remaining<S>(sc: const Scanner&, argv: const S[:]) -> i64 {
    if sc.idx < 0 || sc.idx >= argv.len { return 0; }
    return argv.len - sc.idx;
}

// Matches `tok` against exact `long_name` (when non-empty) or single-byte `short_ch` (when non-zero).
//
// Example:
//   match_flag(tok, "port", 'p') -> true for `--port`, `--port=80`, `-p`
checkfree fn match_flag(tok: const Token&, long_name: const u8[:], short_ch: u8 = 0) -> bool {
    if tok.kind == TokenKind.LongFlag {
        return long_name.len > 0 && tok.name == long_name;
    }
    if tok.kind == TokenKind.ShortFlag {
        return short_ch != 0 && tok.short == short_ch;
    }
    return false;
}

// Matches `tok` against ASCII case-insensitive `long_name` or exact `short_ch`.
checkfree fn match_flag_fold(tok: const Token&, long_name: const u8[:], short_ch: u8 = 0) -> bool {
    if tok.kind == TokenKind.LongFlag {
        return long_name.len > 0 && gc_ascii_eq_fold(tok.name, long_name);
    }
    if tok.kind == TokenKind.ShortFlag {
        return short_ch != 0 && tok.short == short_ch;
    }
    return false;
}

// Returns `Error.UnexpectedValue` if a boolean flag was given an inline `=val`.
checkfree fn expect_no_value(tok: const Token&) -> Error {
    if tok.has_inline_val { return Error.UnexpectedValue; }
    return Error.Ok;
}

checkfree fn scan_long_flag(sc: Scanner&, arg: const u8[:], arg_idx: i64) -> Token {
    let eq = find_eq_from(arg, 2);
    if eq >= 2 && eq < arg.len {
        let name = arg[2..eq];
        guard is_valid_flag_name(name) else {
            return Token {
                kind:       TokenKind.Error,
                raw:        arg,
                name:       arg[0..0],
                inline_val: arg[0..0],
                arg_index:  arg_idx,
                err:        Error.InvalidArg,
                ..
            };
        }
        let val_start = eq + 1;
        guard val_start >= 0 && val_start <= arg.len else {
            return Token {
                kind:       TokenKind.Error,
                raw:        arg,
                name:       arg[0..0],
                inline_val: arg[0..0],
                arg_index:  arg_idx,
                err:        Error.InvalidArg,
                ..
            };
        }
        sc.pending_inline = true;
        sc.inline_start = val_start;
        return Token {
            kind:           TokenKind.LongFlag,
            raw:            arg,
            name:           name,
            inline_val:     arg[val_start..],
            has_inline_val: true,
            arg_index:      arg_idx,
            err:            Error.Ok,
            ..
        };
    }
    guard arg.len >= 2 else {
        return Token {
            kind:       TokenKind.Error,
            raw:        arg,
            name:       arg[0..0],
            inline_val: arg[0..0],
            arg_index:  arg_idx,
            err:        Error.InvalidArg,
            ..
        };
    }
    let name = arg[2..];
    guard is_valid_flag_name(name) else {
        return Token {
            kind:       TokenKind.Error,
            raw:        arg,
            name:       arg[0..0],
            inline_val: arg[0..0],
            arg_index:  arg_idx,
            err:        Error.InvalidArg,
            ..
        };
    }
    return Token {
        kind:           TokenKind.LongFlag,
        raw:            arg,
        name:           name,
        inline_val:     arg[0..0],
        has_inline_val: false,
        arg_index:      arg_idx,
        err:            Error.Ok,
        ..
    };
}

checkfree fn scan_short_step(sc: Scanner&, arg: const u8[:], arg_idx: i64, pos: i64) -> Token {
    guard pos >= 1 && pos < arg.len else {
        sc.in_short = false;
        return Token {
            kind:       TokenKind.Error,
            raw:        arg,
            name:       arg[0..0],
            inline_val: arg[0..0],
            arg_index:  arg_idx,
            err:        Error.InvalidArg,
            ..
        };
    }
    let ch = arg[pos];
    guard ch > 0x20 && ch != 0x7F && ch != '=' else {
        sc.in_short = false;
        return Token {
            kind:       TokenKind.Error,
            raw:        arg,
            name:       arg[0..0],
            inline_val: arg[0..0],
            arg_index:  arg_idx,
            err:        Error.InvalidArg,
            ..
        };
    }
    let next_pos = pos + 1;
    sc.short_pos = next_pos;
    sc.in_short = next_pos < arg.len;
    return Token {
        kind:           TokenKind.ShortFlag,
        raw:            arg,
        name:           arg[pos..next_pos],
        inline_val:     arg[0..0],
        has_inline_val: false,
        short:          ch,
        arg_index:      arg_idx,
        err:            Error.Ok,
        ..
    };
}

checkfree fn scan_arg_token(sc: Scanner&, arg: const u8[:], i: i64) -> Token {
    if has_nul_byte(arg) {
        return Token {
            kind:       TokenKind.Error,
            raw:        arg,
            name:       arg[0..0],
            inline_val: arg[0..0],
            arg_index:  i,
            err:        Error.InvalidArg,
            ..
        };
    }
    if sc.after_double_dash {
        return Token {
            kind:       TokenKind.Positional,
            raw:        arg,
            name:       arg,
            inline_val: arg[0..0],
            arg_index:  i,
            err:        Error.Ok,
            ..
        };
    }
    if arg.len >= 2 && arg[0] == '-' && arg[1] == '-' {
        return scan_long_flag(sc, arg, i);
    }
    if arg.len >= 2 && arg[0] == '-' {
        return scan_short_step(sc, arg, i, 1);
    }
    return Token {
        kind:       TokenKind.Positional,
        raw:        arg,
        name:       arg,
        inline_val: arg[0..0],
        arg_index:  i,
        err:        Error.Ok,
        ..
    };
}

// Advances the scanner and returns the next `Token` (zero copies, slices borrow from `argv`).
// Bare `"-"` yields `TokenKind.Positional`; `"--"` switches all following tokens to `TokenKind.Positional`.
//
// Example:
//   argv = ["app", "-sS", "--port=8080", "--", "-literal"]
//   yields: ShortFlag('s'), ShortFlag('S'), LongFlag("port", inline="8080"), Positional("-literal"), End
// Invariant(double-dash-terminator): Sets after_double_dash once on "--" and emits every subsequent token verbatim as Positional without re-interpreting flags.
// Cost: filenames starting with '-' cannot be passed safely after '--' or could trigger option injection.
checkfree fn next<S>(sc: Scanner&, argv: const S[:]) -> Token {
    sc.pending_inline = false;
    let cur_i = sc.cur_idx;
    if sc.in_short && cur_i >= 0 && cur_i < argv.len {
        let cur_arg: const u8[:] = argv[cur_i];
        let sp = sc.short_pos;
        if sp >= 1 && sp < cur_arg.len {
            return scan_short_step(sc, cur_arg, cur_i, sp);
        }
        sc.in_short = false;
    } else {
        sc.in_short = false;
    }

    while sc.idx >= 0 && sc.idx < argv.len {
        let i = sc.idx;
        guard i >= 0 && i < argv.len else { break; }
        let arg: const u8[:] = argv[i];
        sc.idx = i + 1;
        sc.cur_idx = i;
        if !sc.after_double_dash && arg.len == 2 && arg[0] == '-' && arg[1] == '-' {
            sc.after_double_dash = true;
            continue;
        }
        return scan_arg_token(sc, arg, i);
    }

    return Token { kind: TokenKind.End, .. };
}

// Returns the full argv element referenced by `tok` (rooted directly in `argv` for outer-scope storage).
checkfree fn token_arg<S>(argv: const S[:], tok: const Token&) -> const u8[:] {
    let idx = tok.arg_index;
    guard idx >= 0 && idx < argv.len else { return ""; }
    return argv[idx];
}

// Consumes the value for the most recently scanned flag.
// Supports `--flag=val`, `--flag val`, `-p8080` (attached short value), and `-p 8080` (next element).
// Next-element values may start with `-` (for example `--ipc-in -1` or `-C -`).
checkfree fn take_value<S>(sc: Scanner&, argv: const S[:]) -> const u8[:], Error {
    if sc.pending_inline {
        sc.pending_inline = false;
        let ci = sc.cur_idx;
        guard ci >= 0 && ci < argv.len else { return "", Error.MissingValue; }
        let arg: const u8[:] = argv[ci];
        let off = sc.inline_start;
        guard off >= 0 && off <= arg.len else { return "", Error.MissingValue; }
        return arg[off..], Error.Ok;
    }
    if sc.in_short {
        sc.in_short = false;
        let ci = sc.cur_idx;
        guard ci >= 0 && ci < argv.len else { return "", Error.MissingValue; }
        let arg: const u8[:] = argv[ci];
        let sp = sc.short_pos;
        guard sp >= 0 && sp <= arg.len else { return "", Error.MissingValue; }
        return arg[sp..], Error.Ok;
    }
    let next_i = sc.idx;
    guard next_i >= 0 && next_i < argv.len else {
        return "", Error.MissingValue;
    }
    let val: const u8[:] = argv[next_i];
    guard !has_nul_byte(val) else {
        return "", Error.InvalidArg;
    }
    sc.cur_idx = next_i;
    sc.idx = next_i + 1;
    return val, Error.Ok;
}
