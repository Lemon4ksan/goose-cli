// SPDX-License-Identifier: Apache-2.0
// Copyright (c) 2026 Lemon4ksan

// Strict typed CLI value parsers (`u64`, `u32`, `i64`, `bool`, `enum`) and scanner take helpers.
namespace cli;

import std;

import .types;
import .scanner;

const U64_MAX_DIV10: u64 = 1844674407370955161;
const I64_MAX_MAG:   u64 = 9223372036854775807;
const I64_MIN_MAG:   u64 = 9223372036854775808;
const U32_MAX_U64:   u64 = 4294967295;

// Parses an unsigned ASCII decimal 64-bit integer with strict digit and overflow checks.
//
// Example:
//   parse_u64("8080") -> 8080, Error.Ok
//   parse_u64("18446744073709551616") -> 0, Error.InvalidInt
checkfree fn parse_u64(s: const u8[:]) -> u64, Error {
    guard s.len > 0 && s.len <= 20 else { return 0, Error.InvalidInt; }
    var acc: u64 = 0;
    for c in s {
        guard c >= '0' && c <= '9' else { return 0, Error.InvalidInt; }
        let d = (c - '0') as u64;
        guard acc < U64_MAX_DIV10 || (acc == U64_MAX_DIV10 && d <= 5) else {
            return 0, Error.InvalidInt;
        }
        acc = acc * 10 + d;
    }
    return acc, Error.Ok;
}

// Parses an unsigned 64-bit integer and verifies `min_v <= value <= max_v`.
checkfree fn parse_u64_range(s: const u8[:], min_v: u64, max_v: u64) -> u64, Error {
    let v, err = parse_u64(s);
    guard err == Error.Ok else { return 0, err; }
    guard v >= min_v && v <= max_v else { return 0, Error.OutOfRange; }
    return v, Error.Ok;
}

// Parses an unsigned ASCII decimal 32-bit integer.
checkfree fn parse_u32(s: const u8[:]) -> u32, Error {
    let v, err = parse_u64(s);
    guard err == Error.Ok else { return 0, err; }
    guard v <= U32_MAX_U64 else { return 0, Error.OutOfRange; }
    return v as! u32, Error.Ok;
}

// Parses an unsigned 32-bit integer and verifies `min_v <= value <= max_v`.
checkfree fn parse_u32_range(s: const u8[:], min_v: u32, max_v: u32) -> u32, Error {
    let v, err = parse_u64(s);
    guard err == Error.Ok else { return 0, err; }
    guard v >= min_v && v <= max_v else { return 0, Error.OutOfRange; }
    return v as! u32, Error.Ok;
}

// Parses a signed ASCII decimal 64-bit integer, handling `i64` minimum without signed overflow.
//
// Example:
//   parse_i64("-9223372036854775808") -> -9223372036854775808, Error.Ok
// Defense(i64-min-overflow): Accumulates signed digits as an unsigned u64 magnitude capped at 2^63 for negatives and 2^63-1 for positives.
// Cost: signed negation overflow or rejecting valid i64 minimum (-9223372036854775808).
checkfree fn parse_i64(s: const u8[:]) -> i64, Error {
    guard s.len > 0 else { return 0, Error.InvalidInt; }
    var neg = false;
    var start: i64 = 0;
    if s[0] == '-' {
        neg = true;
        start = 1;
    } else if s[0] == '+' {
        start = 1;
    }
    guard start >= 0 && start < s.len else { return 0, Error.InvalidInt; }
    let digits = s[start..];
    let mag, err = parse_u64(digits);
    guard err == Error.Ok else { return 0, Error.InvalidInt; }
    if neg {
        guard mag <= I64_MIN_MAG else { return 0, Error.InvalidInt; }
        if mag == I64_MIN_MAG {
            return -9223372036854775807 - 1, Error.Ok;
        }
        return -(mag as! i64), Error.Ok;
    }
    guard mag <= I64_MAX_MAG else { return 0, Error.InvalidInt; }
    return mag as! i64, Error.Ok;
}

// Parses a signed 64-bit integer and verifies `min_v <= value <= max_v`.
checkfree fn parse_i64_range(s: const u8[:], min_v: i64, max_v: i64) -> i64, Error {
    let v, err = parse_i64(s);
    guard err == Error.Ok else { return 0, err; }
    guard v >= min_v && v <= max_v else { return 0, Error.OutOfRange; }
    return v, Error.Ok;
}

// Parses a case-insensitive CLI boolean (`true|1|yes|on` / `false|0|no|off`).
checkfree fn parse_bool(s: const u8[:]) -> bool, Error {
    if gc_ascii_eq_fold(s, "true") || s == "1"
        || gc_ascii_eq_fold(s, "yes") || gc_ascii_eq_fold(s, "on") {
        return true, Error.Ok;
    }
    if gc_ascii_eq_fold(s, "false") || s == "0"
        || gc_ascii_eq_fold(s, "no") || gc_ascii_eq_fold(s, "off") {
        return false, Error.Ok;
    }
    return false, Error.InvalidBool;
}

// Matches `s` against `variants` and returns the zero-based variant index or `Error.InvalidEnum`.
//
// Example:
//   parse_enum("compact", ["classic", "compact", "vertical"]) -> 1, Error.Ok
checkfree fn parse_enum(
    s:           const u8[:],
    variants:    const (const u8[:])[:],
    ignore_case: bool = false,
) -> i64, Error {
    for i in variants.len {
        let matched = if ignore_case {
            gc_ascii_eq_fold(s, variants[i])
        } else {
            s == variants[i]
        };
        if matched { return i, Error.Ok; }
    }
    return -1, Error.InvalidEnum;
}

// Consumes a flag value from `sc` and parses it as `u64`.
checkfree fn take_u64<S>(sc: Scanner&, argv: const S[:]) -> u64, Error {
    let raw, err = take_value(sc, argv);
    guard err == Error.Ok else { return 0, err; }
    return parse_u64(raw);
}

// Consumes a flag value from `sc` and parses it as `u64` within `[min_v, max_v]`.
checkfree fn take_u64_range<S>(
    sc:    Scanner&,
    argv:  const S[:],
    min_v: u64,
    max_v: u64,
) -> u64, Error {
    let raw, err = take_value(sc, argv);
    guard err == Error.Ok else { return 0, err; }
    return parse_u64_range(raw, min_v, max_v);
}

// Consumes a flag value from `sc` and parses it as `u32` within `[min_v, max_v]`.
checkfree fn take_u32_range<S>(
    sc:    Scanner&,
    argv:  const S[:],
    min_v: u32,
    max_v: u32,
) -> u32, Error {
    let raw, err = take_value(sc, argv);
    guard err == Error.Ok else { return 0, err; }
    return parse_u32_range(raw, min_v, max_v);
}

// Consumes a flag value from `sc` and parses it as `i64`.
checkfree fn take_i64<S>(sc: Scanner&, argv: const S[:]) -> i64, Error {
    let raw, err = take_value(sc, argv);
    guard err == Error.Ok else { return 0, err; }
    return parse_i64(raw);
}

// Consumes a flag value from `sc` and parses it as `i64` within `[min_v, max_v]`.
checkfree fn take_i64_range<S>(
    sc:    Scanner&,
    argv:  const S[:],
    min_v: i64,
    max_v: i64,
) -> i64, Error {
    let raw, err = take_value(sc, argv);
    guard err == Error.Ok else { return 0, err; }
    return parse_i64_range(raw, min_v, max_v);
}

// Consumes a flag value from `sc` and parses it as `bool`.
checkfree fn take_bool<S>(sc: Scanner&, argv: const S[:]) -> bool, Error {
    let raw, err = take_value(sc, argv);
    guard err == Error.Ok else { return false, err; }
    return parse_bool(raw);
}

// Resolves a boolean flag that optionally carries an inline value (`--flag` -> `true`, `--flag=false` -> `false`).
checkfree fn take_opt_bool(sc: Scanner&, tok: const Token&) -> bool, Error {
    if !tok.has_inline_val { return true, Error.Ok; }
    sc.pending_inline = false;
    return parse_bool(tok.inline_val);
}

// Consumes a flag value from `sc` and matches it against `variants`.
checkfree fn take_enum<S>(
    sc:          Scanner&,
    argv:        const S[:],
    variants:    const (const u8[:])[:],
    ignore_case: bool = false,
) -> i64, Error {
    let raw, err = take_value(sc, argv);
    guard err == Error.Ok else { return -1, err; }
    return parse_enum(raw, variants, ignore_case);
}
