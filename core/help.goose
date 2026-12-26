// SPDX-License-Identifier: Apache-2.0
// Copyright (c) 2026 Lemon4ksan

// Zero-allocation aligned CLI usage, subcommand, and option table formatting.
namespace cli;

import std;

import .types;

// Descriptor for one CLI option rendered by `format_help` and `format_usage`.
struct OptionSpec {
    short:      u8          = 0,
    long:       const u8[:] = "",
    value_name: const u8[:] = "",
    summary:    const u8[:] = "",
}

// Descriptor for one CLI subcommand rendered by `format_commands` and `format_usage`.
struct CommandSpec {
    name:    const u8[:] = "",
    summary: const u8[:] = "",
}

checkfree fn append_spaces<B>(out: B&, count: i64) -> bool {
    var i: i64 = 0;
    while i < count {
        guard gc_buf_push(out, ' ') else { return false; }
        i = i + 1;
    }
    return true;
}

checkfree fn option_spec_width(f: const OptionSpec&, align_long: bool) -> i64 {
    var w: i64 = 0;
    if f.short != 0 {
        w = w + 2;
        if f.long.len > 0 { w = w + 2; }
    } else if align_long && f.long.len > 0 {
        w = w + 4;
    }
    if f.long.len > 0 {
        w = w + 2 + f.long.len;
    }
    if f.value_name.len > 0 {
        w = w + 1 + f.value_name.len;
    }
    return w;
}

checkfree fn append_option_spec<B>(f: const OptionSpec&, align_long: bool, out: B&) -> bool {
    if f.short != 0 {
        guard gc_buf_push(out, '-') && gc_buf_push(out, f.short) else { return false; }
        if f.long.len > 0 {
            guard gc_buf_append(out, ", ") else { return false; }
        }
    } else if align_long && f.long.len > 0 {
        guard gc_buf_append(out, "    ") else { return false; }
    }
    if f.long.len > 0 {
        guard gc_buf_append(out, "--") && gc_buf_append(out, f.long) else { return false; }
    }
    if f.value_name.len > 0 {
        guard gc_buf_push(out, ' ') && gc_buf_append(out, f.value_name) else { return false; }
    }
    return true;
}

checkfree fn measure_option_table(opts: const OptionSpec[:]) -> bool, i64 {
    var align_long = false;
    for i in opts.len {
        if opts[i].short != 0 {
            align_long = true;
            break;
        }
    }
    var max_w: i64 = 0;
    for i in opts.len {
        let w = option_spec_width(opts[i], align_long);
        if w > max_w { max_w = w; }
    }
    return align_long, max_w;
}

checkfree fn append_option_row<B>(
    f:          const OptionSpec&,
    align_long: bool,
    max_w:      i64,
    indent:     i64,
    gap:        i64,
    out:        B&,
) -> bool {
    let w = option_spec_width(f, align_long);
    guard append_spaces(out, indent) && append_option_spec(f, align_long, out) else {
        return false;
    }
    if f.summary.len > 0 {
        let spacing = (max_w - w) + gap;
        guard append_spaces(out, spacing) && gc_buf_append(out, f.summary) else {
            return false;
        }
    }
    return gc_buf_push(out, '\n');
}

// Formats aligned option help lines into bounded or growable buffer `out`.
// Aligns `--long` flags vertically when any entry has a short flag, and rolls back `out` on overflow.
//
// Example:
//   format_help(opts, 2, 2, out) -> "  -p, --port PORT  Listen port\n      --verbose    Verbose logs\n"
// Invariant(help-transactional-rollback): Saves entry out.len and truncates back via defer if any write overflows a fixed caller buffer.
// Cost: truncated partial help output would remain in caller buffers after BufferTooSmall.
fn format_help<B>(
    opts:   const OptionSpec[:],
    indent: i64,
    gap:    i64,
    out:    B&,
) -> Error {
    let saved_len = out.len;
    var committed = false;
    defer if !committed { gc_buf_truncate(out, saved_len); };

    let align_long, max_w = measure_option_table(opts);
    let safe_indent = if indent < 0 { 0 } else { indent };
    let safe_gap = if gap < 1 { 1 } else { gap };
    for i in opts.len {
        guard append_option_row(opts[i], align_long, max_w, safe_indent, safe_gap, out) else {
            return Error.BufferTooSmall;
        }
    }
    committed = true;
    return Error.Ok;
}

checkfree fn append_cmd_row<B>(
    c:      const CommandSpec&,
    max_w:  i64,
    indent: i64,
    gap:    i64,
    out:    B&,
) -> bool {
    guard append_spaces(out, indent) && gc_buf_append(out, c.name) else {
        return false;
    }
    if c.summary.len > 0 {
        let spacing = (max_w - c.name.len) + gap;
        guard append_spaces(out, spacing) && gc_buf_append(out, c.summary) else {
            return false;
        }
    }
    return gc_buf_push(out, '\n');
}

// Formats aligned subcommand help lines into bounded or growable buffer `out`.
// Rolls back `out` to its entry length on `Error.BufferTooSmall`.
fn format_commands<B>(
    cmds:   const CommandSpec[:],
    indent: i64,
    gap:    i64,
    out:    B&,
) -> Error {
    let saved_len = out.len;
    var committed = false;
    defer if !committed { gc_buf_truncate(out, saved_len); };

    var max_w: i64 = 0;
    for i in cmds.len {
        if cmds[i].name.len > max_w { max_w = cmds[i].name.len; }
    }

    let safe_indent = if indent < 0 { 0 } else { indent };
    let safe_gap = if gap < 1 { 1 } else { gap };
    for i in cmds.len {
        guard append_cmd_row(cmds[i], max_w, safe_indent, safe_gap, out) else {
            return Error.BufferTooSmall;
        }
    }
    committed = true;
    return Error.Ok;
}

checkfree fn append_usage_header<B>(
    prog:    const u8[:],
    usage:   const u8[:],
    summary: const u8[:],
    out:     B&,
) -> bool {
    guard gc_buf_append(out, "Usage: ") && gc_buf_append(out, prog) else { return false; }
    if usage.len > 0 {
        guard gc_buf_push(out, ' ') && gc_buf_append(out, usage) else { return false; }
    }
    guard gc_buf_push(out, '\n') else { return false; }
    if summary.len > 0 {
        guard gc_buf_append(out, summary) && gc_buf_push(out, '\n') else { return false; }
    }
    return true;
}

// Formats a complete aligned CLI usage block (`Usage:`, optional summary, `Commands:`, `Options:`).
// Transactionally rolls back `out` on `Error.BufferTooSmall`.
fn format_usage<B>(
    prog:    const u8[:],
    usage:   const u8[:],
    summary: const u8[:],
    cmds:    const CommandSpec[:],
    opts:    const OptionSpec[:],
    out:     B&,
) -> Error {
    let saved_len = out.len;
    var committed = false;
    defer if !committed { gc_buf_truncate(out, saved_len); };

    guard append_usage_header(prog, usage, summary, out) else {
        return Error.BufferTooSmall;
    }
    if cmds.len > 0 {
        guard gc_buf_append(out, "\nCommands:\n") else { return Error.BufferTooSmall; }
        let cerr = format_commands(cmds, 2, 2, out);
        guard cerr == Error.Ok else { return cerr; }
    }
    if opts.len > 0 {
        guard gc_buf_append(out, "\nOptions:\n") else { return Error.BufferTooSmall; }
        let ferr = format_help(opts, 2, 2, out);
        guard ferr == Error.Ok else { return ferr; }
    }
    committed = true;
    return Error.Ok;
}
