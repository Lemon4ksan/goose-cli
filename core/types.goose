// SPDX-License-Identifier: Apache-2.0
// Copyright (c) 2026 Lemon4ksan

// Core error codes, token types, scanner cursor state, and bounded buffer helpers for goose-cli.
namespace cli;

import std;

// Error codes returned by CLI argument scanning, typed parsing, and help formatting.
enum Error {
    Ok,
    InvalidArg,
    MissingValue,
    UnexpectedValue,
    InvalidInt,
    OutOfRange,
    InvalidBool,
    InvalidEnum,
    BufferTooSmall,
}

// Returns the stable ASCII name for an `Error` variant.
checkfree fn error_name(err: Error) -> const u8[:] {
    match err {
        Ok => { return "Ok"; },
        InvalidArg => { return "InvalidArg"; },
        MissingValue => { return "MissingValue"; },
        UnexpectedValue => { return "UnexpectedValue"; },
        InvalidInt => { return "InvalidInt"; },
        OutOfRange => { return "OutOfRange"; },
        InvalidBool => { return "InvalidBool"; },
        InvalidEnum => { return "InvalidEnum"; },
        BufferTooSmall => { return "BufferTooSmall"; },
    }
}

// Classification of each token emitted by `next`.
enum TokenKind {
    End,
    LongFlag,
    ShortFlag,
    Positional,
    Error,
}

// Zero-copy token referencing slices directly inside the caller's `argv`.
struct Token {
    kind:           TokenKind   = TokenKind.End,
    raw:            const u8[:] = "",
    name:           const u8[:] = "",
    inline_val:     const u8[:] = "",
    has_inline_val: bool        = false,
    short:          u8          = 0,
    arg_index:      i64         = -1,
    err:            Error       = Error.Ok,
}

// Zero-allocation cursor scanning `argv: const S[:]` across long flags, short clusters, and `--`.
struct Scanner {
    idx:               i64  = 1,
    cur_idx:           i64  = -1,
    short_pos:         i64  = 0,
    in_short:          bool = false,
    after_double_dash: bool = false,
    pending_inline:    bool = false,
    inline_start:      i64  = 0,
}

checkfree inline fn gc_ascii_lower(c: u8) -> u8 {
    if c >= 'A' && c <= 'Z' { return c + 32; }
    return c;
}

// ASCII case-insensitive byte slice equality check.
checkfree fn gc_ascii_eq_fold(a: const u8[:], b: const u8[:]) -> bool {
    guard a.len == b.len else { return false; }
    for i in a.len {
        if gc_ascii_lower(a[i]) != gc_ascii_lower(b[i]) { return false; }
    }
    return true;
}

checkfree inline fn gc_buf_push_u8<B>(out: B&, b: u8) -> bool {
    guard out.len >= 0 && out.len < out.cap else { return false; }
    out.push(b);
    return true;
}

checkfree inline fn gc_buf_push_u8(out: u8[>..]&, b: u8) -> bool {
    out.push(b);
    return true;
}

checkfree inline fn gc_buf_push<B>(out: B&, b: u8) -> bool {
    return gc_buf_push_u8(out, b);
}

// Defense(bounds-overflow): Compares s.len against out.cap - out.len before appending into fixed buffers.
// Cost: signed i64 overflow or fixed-buffer push abort when formatting help text into small buffers.
checkfree inline fn gc_buf_append_slice<B>(out: B&, s: const u8[:]) -> bool {
    guard out.len >= 0 && out.len <= out.cap && s.len >= 0 && s.len <= out.cap - out.len else {
        return false;
    }
    out.append(s);
    return true;
}

checkfree inline fn gc_buf_append_slice(out: u8[>..]&, s: const u8[:]) -> bool {
    out.append(s);
    return true;
}

checkfree inline fn gc_buf_append<B>(out: B&, s: const u8[:]) -> bool {
    return gc_buf_append_slice(out, s);
}

checkfree inline fn gc_buf_truncate<B>(out: B&, target_len: i64) {
    while out.len > target_len {
        out.pop();
    }
}
