// SPDX-License-Identifier: Apache-2.0
// Copyright (c) 2026 Lemon4ksan

// RUN: goose build -o %t.exe %s
// RUN: %t.exe | %FileCheck %s

import std;
import cli from "..";

fn main() {
    // 1. u64 & u32 parsing + overflow/range checks (including 18/19/20-digit boundaries)
    let u0, eu0 = cli::parse_u64("0");
    assert(eu0 == cli::Error.Ok && u0 == 0);
    let u18, eu18 = cli::parse_u64("999999999999999999");
    assert(eu18 == cli::Error.Ok && u18 == 999999999999999999);
    let u19, eu19 = cli::parse_u64("9999999999999999999");
    assert(eu19 == cli::Error.Ok && u19 == 9999999999999999999);
    let umax, eumax = cli::parse_u64("18446744073709551615");
    assert(eumax == cli::Error.Ok && umax == 18446744073709551615);
    let _, euovf = cli::parse_u64("18446744073709551616");
    assert(euovf == cli::Error.InvalidInt);
    let _, eubad = cli::parse_u64("-1");
    assert(eubad == cli::Error.InvalidInt);

    let p, ep = cli::parse_u64_range("443", 1, 65535);
    assert(ep == cli::Error.Ok && p == 443);
    let _, epr = cli::parse_u64_range("70000", 1, 65535);
    assert(epr == cli::Error.OutOfRange);

    let u32v, eu32 = cli::parse_u32_range("960", 1, 8192);
    assert(eu32 == cli::Error.Ok && u32v == 960);
    let _, eu32_ovf = cli::parse_u32("4294967296");
    assert(eu32_ovf == cli::Error.OutOfRange);

    // 2. i64 parsing including i64 min/max without signed overflow
    let imin, eimin = cli::parse_i64("-9223372036854775808");
    assert(eimin == cli::Error.Ok && imin == (-9223372036854775807 - 1));
    let imax, eimax = cli::parse_i64("+9223372036854775807");
    assert(eimax == cli::Error.Ok && imax == 9223372036854775807);
    let _, ei_ovf1 = cli::parse_i64("9223372036854775808");
    assert(ei_ovf1 == cli::Error.InvalidInt);
    let _, ei_ovf2 = cli::parse_i64("-9223372036854775809");
    assert(ei_ovf2 == cli::Error.InvalidInt);
    let _, ei_sign = cli::parse_i64("-");
    assert(ei_sign == cli::Error.InvalidInt);

    let ir, eir = cli::parse_i64_range("-42", -100, 100);
    assert(eir == cli::Error.Ok && ir == -42);
    let _, eir_oob = cli::parse_i64_range("101", -100, 100);
    assert(eir_oob == cli::Error.OutOfRange);

    // 3. Boolean parsing
    let bt1, ebt1 = cli::parse_bool("TRUE");
    let bt2, ebt2 = cli::parse_bool("1");
    let bt3, ebt3 = cli::parse_bool("yes");
    let bt4, ebt4 = cli::parse_bool("On");
    assert(ebt1 == cli::Error.Ok && bt1);
    assert(ebt2 == cli::Error.Ok && bt2);
    assert(ebt3 == cli::Error.Ok && bt3);
    assert(ebt4 == cli::Error.Ok && bt4);

    let bf1, ebf1 = cli::parse_bool("false");
    let bf2, ebf2 = cli::parse_bool("0");
    let bf3, ebf3 = cli::parse_bool("NO");
    let bf4, ebf4 = cli::parse_bool("off");
    assert(ebf1 == cli::Error.Ok && !bf1);
    assert(ebf2 == cli::Error.Ok && !bf2);
    assert(ebf3 == cli::Error.Ok && !bf3);
    assert(ebf4 == cli::Error.Ok && !bf4);

    let _, ebb = cli::parse_bool("maybe");
    assert(ebb == cli::Error.InvalidBool);

    // 4. Enum parsing (exact and case-folded)
    let modes: const u8[:][4] = ["classic", "compact", "vertical", "frameless"];
    let m1, em1 = cli::parse_enum("vertical", modes[..]);
    assert(em1 == cli::Error.Ok && m1 == 2);
    let _, em_case = cli::parse_enum("COMPACT", modes[..], false);
    assert(em_case == cli::Error.InvalidEnum);
    let m2, em2 = cli::parse_enum("COMPACT", modes[..], true);
    assert(em2 == cli::Error.Ok && m2 == 1);

    // 5. Integrated scanner take_* helpers
    let argv: const u8[:][13] = [
        "--width=1280",
        "--offset",
        "-50",
        "--color=false",
        "--quiet",
        "--mode",
        "frameless",
        "--retries",
        "4",
        "--fd",
        "-9",
        "--strict",
        "yes",
    ];
    var sc = cli::new_scanner(0);

    let t_w = cli::next(sc, argv[..]);
    assert(cli::match_flag(t_w, "width"));
    let w, ew = cli::take_u32_range(sc, argv[..], 1, 8192);
    assert(ew == cli::Error.Ok && w == 1280);

    let t_off = cli::next(sc, argv[..]);
    assert(cli::match_flag(t_off, "offset"));
    let off, eoff = cli::take_i64_range(sc, argv[..], -100, 100);
    assert(eoff == cli::Error.Ok && off == -50);

    let t_col = cli::next(sc, argv[..]);
    assert(cli::match_flag(t_col, "color"));
    let col, ecol = cli::take_opt_bool(sc, t_col);
    assert(ecol == cli::Error.Ok && !col);

    let t_q = cli::next(sc, argv[..]);
    assert(cli::match_flag(t_q, "quiet"));
    let q, eq = cli::take_opt_bool(sc, t_q);
    assert(eq == cli::Error.Ok && q);

    let t_m = cli::next(sc, argv[..]);
    assert(cli::match_flag(t_m, "mode"));
    let midx, em = cli::take_enum(sc, argv[..], modes[..]);
    assert(em == cli::Error.Ok && midx == 3);

    let t_r = cli::next(sc, argv[..]);
    assert(cli::match_flag(t_r, "retries"));
    let retries, er = cli::take_u64(sc, argv[..]);
    assert(er == cli::Error.Ok && retries == 4);

    let t_fd = cli::next(sc, argv[..]);
    assert(cli::match_flag(t_fd, "fd"));
    let fd, efd = cli::take_i64(sc, argv[..]);
    assert(efd == cli::Error.Ok && fd == -9);

    let t_st = cli::next(sc, argv[..]);
    assert(cli::match_flag(t_st, "strict"));
    let st, est = cli::take_bool(sc, argv[..]);
    assert(est == cli::Error.Ok && st);

    // CHECK: parse_ok=true
    print("parse_ok=true\n");
}
