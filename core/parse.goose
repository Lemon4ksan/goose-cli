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
const DEC_INVALID:   u32 = 0xFFFFFFFF;

const POW10_U64: const u64[8] = [1, 10, 100, 1000, 10000, 100000, 1000000, 10000000];

// Accumulates 1..7 ASCII decimal digits into `u32` (max 9_999_999), returning `DEC_INVALID` on bad bytes.
checkfree inline fn parse_dec_short(s: const u8[:]) -> u32 {
    var acc: u32 = 0;
    for c in s {
        guard c >= '0' && c <= '9' else { return DEC_INVALID; }
        acc = acc * 10 + (c - '0');
    }
    return acc;
}

// Parses exactly 8 ASCII decimal digits at `s[off..off + 8]` using 64-bit SWAR (zero-carry check + 3-mul fold).
// Returns `DEC_INVALID` if any byte is outside `'0'..'9'`.
checkfree inline fn parse_dec8_swar(s: const u8[:], off: i64) -> u32 {
    let w = gc_read_le_u64(s, off);
    let m1 = (w & 0xF0F0F0F0F0F0F0F0) ^ 0x3030303030303030;
    let m2 = ((w + 0x0606060606060606) & 0xF0F0F0F0F0F0F0F0) ^ 0x3030303030303030;
    guard (m1 | m2) == 0 else { return DEC_INVALID; }
    var v = w & 0x0F0F0F0F0F0F0F0F;
    v = ((v * 2561) >> 8) & 0x00FF00FF00FF00FF;
    v = ((v * 6553601) >> 16) & 0x0000FFFF0000FFFF;
    return ((v * 42949672960001) >> 32) as! u32;
}

checkfree fn parse_u64_tail20(s: const u8[:], acc16: u64) -> u64, Error {
    guard s.len == 20 else { return 0, Error.InvalidInt; }
    let d3 = parse_dec_short(s[16..19]);
    guard d3 != DEC_INVALID else { return 0, Error.InvalidInt; }
    let c19 = s[19];
    guard c19 >= '0' && c19 <= '9' else { return 0, Error.InvalidInt; }
    let acc19 = acc16 * 1000 + d3;
    let last = (c19 - '0') as u64;
    guard acc19 < U64_MAX_DIV10 || (acc19 == U64_MAX_DIV10 && last <= 5) else {
        return 0, Error.InvalidInt;
    }
    return acc19 * 10 + last, Error.Ok;
}

checkfree fn parse_u64_long(s: const u8[:]) -> u64, Error {
    let n = s.len;
    guard n >= 8 && n <= 20 else { return 0, Error.InvalidInt; }
    let d0 = parse_dec8_swar(s, 0);
    guard d0 != DEC_INVALID else { return 0, Error.InvalidInt; }
    if n == 8 { return d0, Error.Ok; }
    if n < 16 {
        let rem = n - 8;
        let tail = parse_dec_short(s[8..]);
        guard tail != DEC_INVALID && rem >= 1 && rem < 8 else { return 0, Error.InvalidInt; }
        return d0 * POW10_U64[rem] + tail, Error.Ok;
    }
    let d1 = parse_dec8_swar(s, 8);
    guard d1 != DEC_INVALID else { return 0, Error.InvalidInt; }
    let acc16 = (d0 as u64) * 100000000 + d1;
    if n == 16 { return acc16, Error.Ok; }
    if n < 20 {
        let rem = n - 16;
        let tail = parse_dec_short(s[16..]);
        guard tail != DEC_INVALID && rem >= 1 && rem < 8 else { return 0, Error.InvalidInt; }
        return acc16 * POW10_U64[rem] + tail, Error.Ok;
    }
    return parse_u64_tail20(s, acc16);
}

// Parses an unsigned ASCII decimal 64-bit integer using a fast 1..7-digit `u32` path and 8-digit SWAR.
//
// Example:
//   parse_u64("8080") -> 8080, Error.Ok
//   parse_u64("18446744073709551616") -> 0, Error.InvalidInt
checkfree fn parse_u64(s: const u8[:]) -> u64, Error {
    let n = s.len;
    guard n > 0 && n <= 20 else { return 0, Error.InvalidInt; }
    if n < 8 {
        let v = parse_dec_short(s);
        guard v != DEC_INVALID else { return 0, Error.InvalidInt; }
        return v, Error.Ok;
    }
    return parse_u64_long(s);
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

checkfree fn parse_i64_long(digits: const u8[:], neg: bool) -> i64, Error {
    let mag, err = parse_u64_long(digits);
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
    if digits.len < 8 {
        let v = parse_dec_short(digits);
        guard v != DEC_INVALID else { return 0, Error.InvalidInt; }
        let sv = v as i64;
        return if neg { -sv } else { sv }, Error.Ok;
    }
    return parse_i64_long(digits, neg);
}

// Parses a signed 64-bit integer and verifies `min_v <= value <= max_v`.
checkfree fn parse_i64_range(s: const u8[:], min_v: i64, max_v: i64) -> i64, Error {
    let v, err = parse_i64(s);
    guard err == Error.Ok else { return 0, err; }
    guard v >= min_v && v <= max_v else { return 0, Error.OutOfRange; }
    return v, Error.Ok;
}

// Returns 1 for true, 0 for false, or -1 for invalid boolean strings of length 2 or 3.
checkfree inline fn parse_bool_len2_3(s: const u8[:]) -> i8 {
    if s.len == 2 {
        let w2: u32 = (s[0] | ((s[1] as u32) << 8)) | 0x2020;
        if w2 == 0x6E6F { return 1; }
        if w2 == 0x6F6E { return 0; }
        return -1;
    }
    guard s.len == 3 else { return -1; }
    let w3: u32 = (s[0] | ((s[1] as u32) << 8) | ((s[2] as u32) << 16)) | 0x202020;
    if w3 == 0x736579 { return 1; }
    if w3 == 0x66666F { return 0; }
    return -1;
}

// Returns 1 for true, 0 for false, or -1 for invalid boolean strings of length 4 or 5.
checkfree inline fn parse_bool_len4_5(s: const u8[:]) -> i8 {
    if s.len == 4 {
        let w4: u32 = (s[0]
            | ((s[1] as u32) << 8)
            | ((s[2] as u32) << 16)
            | ((s[3] as u32) << 24)) | 0x20202020;
        return if w4 == 0x65757274 { 1 } else { -1 };
    }
    guard s.len == 5 else { return -1; }
    let w4: u32 = (s[0]
        | ((s[1] as u32) << 8)
        | ((s[2] as u32) << 16)
        | ((s[3] as u32) << 24)) | 0x20202020;
    return if w4 == 0x736C6166 && (s[4] | 0x20) == 'e' { 0 } else { -1 };
}

// Parses a case-insensitive CLI boolean (`true|1|yes|on` / `false|0|no|off`) via length dispatch and packed word compares.
checkfree fn parse_bool(s: const u8[:]) -> bool, Error {
    if s.len == 1 {
        if s[0] == '1' { return true, Error.Ok; }
        if s[0] == '0' { return false, Error.Ok; }
        return false, Error.InvalidBool;
    }
    var r: i8 = -1;
    if s.len == 2 || s.len == 3 {
        r = parse_bool_len2_3(s);
    } else if s.len == 4 || s.len == 5 {
        r = parse_bool_len4_5(s);
    }
    if r == 1 { return true, Error.Ok; }
    if r == 0 { return false, Error.Ok; }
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
