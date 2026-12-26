// SPDX-License-Identifier: Apache-2.0
// Copyright (c) 2026 Lemon4ksan

// RUN: goose build -o %t.exe %s
// RUN: %t.exe | %FileCheck %s

import std;
import cli from "..";

fn main() {
    // 1. Long flags (--flag=val, --flag val, --key= empty), short clusters (-sS), attached values (-p8080), bare '-', and '--'
    let argv: const u8[:][12] = [
        "prog",
        "-sS",
        "-p8080",
        "--host=127.0.0.1",
        "--empty=",
        "--ipc-in",
        "-1",
        "--http1.1",
        "-",
        "--",
        "--not-a-flag",
        "-v",
    ];
    var sc = cli::new_scanner(1);
    assert(cli::remaining(sc, argv[..]) == 11);

    let t1 = cli::next(sc, argv[..]);
    assert(t1.kind == cli::TokenKind.ShortFlag && t1.short == 's' && cli::match_flag(t1, "silent", 's'));

    let t2 = cli::next(sc, argv[..]);
    assert(t2.kind == cli::TokenKind.ShortFlag && t2.short == 'S' && cli::match_flag(t2, "show-error", 'S'));

    let t3 = cli::next(sc, argv[..]);
    assert(t3.kind == cli::TokenKind.ShortFlag && t3.short == 'p');
    let p_val, p_err = cli::take_value(sc, argv[..]);
    assert(p_err == cli::Error.Ok && p_val == "8080");

    let t4 = cli::next(sc, argv[..]);
    assert(t4.kind == cli::TokenKind.LongFlag && t4.name == "host" && t4.has_inline_val && t4.inline_val == "127.0.0.1");
    assert(cli::expect_no_value(t4) == cli::Error.UnexpectedValue);
    let h_val, h_err = cli::take_value(sc, argv[..]);
    assert(h_err == cli::Error.Ok && h_val == "127.0.0.1");

    let t5 = cli::next(sc, argv[..]);
    assert(t5.kind == cli::TokenKind.LongFlag && t5.name == "empty" && t5.has_inline_val);
    let e_val, e_err = cli::take_value(sc, argv[..]);
    assert(e_err == cli::Error.Ok && e_val.len == 0);

    let t6 = cli::next(sc, argv[..]);
    assert(cli::match_flag(t6, "ipc-in", 0));
    let fd_val, fd_err = cli::take_value(sc, argv[..]);
    assert(fd_err == cli::Error.Ok && fd_val == "-1");

    let t7 = cli::next(sc, argv[..]);
    assert(cli::match_flag(t7, "http1.1", 0) && cli::expect_no_value(t7) == cli::Error.Ok);

    let t8 = cli::next(sc, argv[..]);
    assert(t8.kind == cli::TokenKind.Positional && t8.name == "-" && cli::token_arg(argv[..], t8) == "-");

    let t9 = cli::next(sc, argv[..]);
    assert(t9.kind == cli::TokenKind.Positional && t9.name == "--not-a-flag");

    let t10 = cli::next(sc, argv[..]);
    assert(t10.kind == cli::TokenKind.Positional && t10.name == "-v");

    let tend = cli::next(sc, argv[..]);
    assert(tend.kind == cli::TokenKind.End);
    assert(cli::remaining(sc, argv[..]) == 0);

    // 2. Fixed-buffer u8[..32][4] argv compatibility (proves generic const S[:] slicing)
    var buf_argv: u8[..32][4] = ["app", "--TYPE=renderer", "-o", "out.bin"];

    var dsc = cli::new_scanner(1);
    let dt1 = cli::next(dsc, buf_argv[..]);
    assert(cli::match_flag_fold(dt1, "type", 0));
    let dv1, de1 = cli::take_value(dsc, buf_argv[..]);
    assert(de1 == cli::Error.Ok && dv1 == "renderer");

    let dt2 = cli::next(dsc, buf_argv[..]);
    assert(cli::match_flag(dt2, "output", 'o'));
    let dv2, de2 = cli::take_value(dsc, buf_argv[..]);
    assert(de2 == cli::Error.Ok && dv2 == "out.bin");

    // 3. Error cases: missing value, invalid long flags, embedded NUL (short & SWAR >= 8 bytes), bad short char
    let bad_argv: const u8[:][6] = [
        "--=val",
        "---triple",
        "--bad!key=1",
        "--ok=a\x00b",
        "--longflagname=abcdefgh\x00ijkl",
        "--dangling",
    ];
    var bsc = cli::new_scanner(0);
    let bt1 = cli::next(bsc, bad_argv[..]);
    assert(bt1.kind == cli::TokenKind.Error && bt1.err == cli::Error.InvalidArg);
    let bt2 = cli::next(bsc, bad_argv[..]);
    assert(bt2.kind == cli::TokenKind.Error && bt2.err == cli::Error.InvalidArg);
    let bt3 = cli::next(bsc, bad_argv[..]);
    assert(bt3.kind == cli::TokenKind.Error && bt3.err == cli::Error.InvalidArg);
    let bt4 = cli::next(bsc, bad_argv[..]);
    assert(bt4.kind == cli::TokenKind.Error && bt4.err == cli::Error.InvalidArg);
    let bt4b = cli::next(bsc, bad_argv[..]);
    assert(bt4b.kind == cli::TokenKind.Error && bt4b.err == cli::Error.InvalidArg);
    let bt5 = cli::next(bsc, bad_argv[..]);
    assert(bt5.kind == cli::TokenKind.LongFlag && bt5.name == "dangling");
    let _, missing_err = cli::take_value(bsc, bad_argv[..]);
    assert(missing_err == cli::Error.MissingValue);

    // 4. Long case-folded flag name (>= 16 bytes, SWAR 8-byte eq_fold path)
    let long_argv: const u8[:][2] = ["app", "--DEVICE-SCALE-FACTOR=2"];
    var lsc = cli::new_scanner(1);
    let lt = cli::next(lsc, long_argv[..]);
    assert(cli::match_flag_fold(lt, "device-scale-factor", 0));
    assert(!cli::match_flag_fold(lt, "device-scale-factoX", 0));
    let lv, le = cli::take_value(lsc, long_argv[..]);
    assert(le == cli::Error.Ok && lv == "2");

    assert(cli::error_name(cli::Error.Ok) == "Ok");
    assert(cli::error_name(cli::Error.MissingValue) == "MissingValue");

    // CHECK: scanner_ok=true
    print("scanner_ok=true\n");
}
