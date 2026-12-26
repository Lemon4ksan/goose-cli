// SPDX-License-Identifier: Apache-2.0
// Copyright (c) 2026 Lemon4ksan

// Microbenchmark suite for goose-cli (compiled at -O2).
import std;
import os;
import cli from "..";

fn sort_i64(xs: i64[:]) {
    let n = xs.len;
    var i: i64 = 1;
    while i < n {
        let key = xs[i];
        var j = i - 1;
        while j >= 0 && j + 1 < n && xs[j] > key {
            xs[j + 1] = xs[j];
            j -= 1;
        }
        let dst = j + 1;
        if dst >= 0 && dst < n {
            xs[dst] = key;
        }
        i += 1;
    }
}

fn median_ns(samples: i64[:]) -> i64 {
    guard samples.len > 0 else { return 0; }
    sort_i64(samples);
    return samples[samples.len / 2];
}

fn emit_bench(name: const u8[:], ops: i64, total_bytes: i64, med_ns: i64, chk: i64) {
    let ns_x100 = (med_ns * 100) / ops;
    let whole = ns_x100 / 100;
    let frac = ns_x100 % 100;
    let pad0: const u8[:] = if frac < 10 { "0" } else { "" };
    let safe_ns = if med_ns > 0 { med_ns } else { 1 };
    let mb_s = (total_bytes * 1000) / safe_ns;
    let ops_k = (ops * 1000000) / safe_ns;
    print(
        "BENCH|goose-cli|", name, "|ops=", ops, "|avg_B=", total_bytes / ops,
        "|med_ns=", med_ns, "|ns_op=", whole, ".", pad0, frac,
        "|MB_s=", mb_s, "|Kops_s=", ops_k, "|chk=", chk, "\n",
    );
}

fn main() {
    let argv: const u8[:][14] = [
        "anser",
        "gui",
        "-sS",
        "--mode=compact",
        "--port",
        "8080",
        "--profile-dir",
        "/var/lib/anser/default-profile",
        "--allow-loopback",
        "--max-output-bytes=65536",
        "--timeout-ms",
        "10000",
        "--",
        "https://example.com/docs/getting-started",
    ];
    let fold_argv: const u8[:][8] = [
        "app",
        "--TYPE=renderer",
        "--USER-DATA-DIR=/tmp/profile-data-dir",
        "--DEVICE-SCALE-FACTOR=2",
        "--DISABLE-GPU",
        "--ENABLE-OSR",
        "--LOG-LEVEL=verbose",
        "--MAX-MEM-MB=1024",
    ];
    let u64_inputs: const u8[:][8] = [
        "0",
        "80",
        "443",
        "8080",
        "65536",
        "1048576",
        "4294967295",
        "18446744073709551615",
    ];
    let i64_inputs: const u8[:][8] = [
        "-1",
        "0",
        "42",
        "-1024",
        "+8192",
        "-65536",
        "9223372036854775807",
        "-9223372036854775808",
    ];
    let bool_inputs: const u8[:][8] = [
        "true",
        "false",
        "TRUE",
        "FALSE",
        "1",
        "0",
        "yes",
        "off",
    ];

    let rounds: i64 = 11;
    let iters:  i64 = 400000;
    var samples: i64[..16] = [];
    var chk:     i64       = 0;

    var argv_bytes: i64 = 0;
    for &a in argv { argv_bytes += a.len; }
    var fold_bytes: i64 = 0;
    for &a in fold_argv { fold_bytes += a.len; }
    var u64_bytes: i64 = 0;
    for &a in u64_inputs { u64_bytes += a.len; }
    var i64_bytes: i64 = 0;
    for &a in i64_inputs { i64_bytes += a.len; }
    var bool_bytes: i64 = 0;
    for &a in bool_inputs { bool_bytes += a.len; }

    // 1. Full CLI argv scan loop (flags, clusters, --flag=val, --flag val, --)
    samples.clear();
    chk = 0;
    for _ in rounds {
        let t0 = clock_ns();
        var acc: i64 = 0;
        for _ in iters {
            var sc = cli::new_scanner(1);
            loop {
                let tok = cli::next(sc, argv[..]);
                if tok.kind == cli::TokenKind.End { break; }
                if cli::match_flag(tok, "port", 'p') {
                    let v, e = cli::take_u64_range(sc, argv[..], 1, 65535);
                    if e == cli::Error.Ok { acc += v as! i64; }
                } else if cli::match_flag(tok, "mode", 'm') {
                    let v, e = cli::take_value(sc, argv[..]);
                    if e == cli::Error.Ok { acc += v.len; }
                } else if cli::match_flag(tok, "profile-dir", 0) {
                    let v, e = cli::take_value(sc, argv[..]);
                    if e == cli::Error.Ok { acc += v.len; }
                } else if cli::match_flag(tok, "max-output-bytes", 0) {
                    let v, e = cli::take_u64(sc, argv[..]);
                    if e == cli::Error.Ok { acc += v as! i64; }
                } else if cli::match_flag(tok, "timeout-ms", 0) {
                    let v, e = cli::take_u64(sc, argv[..]);
                    if e == cli::Error.Ok { acc += v as! i64; }
                } else {
                    acc += tok.name.len;
                }
            }
        }
        samples.push(clock_ns() - t0);
        chk += acc;
    }
    emit_bench("scan_full_argv", iters, iters * argv_bytes, median_ns(samples[..]), chk);

    // 2. Case-folded long flag scanning (aef switch style)
    samples.clear();
    chk = 0;
    for _ in rounds {
        let t0 = clock_ns();
        var acc: i64 = 0;
        for _ in iters {
            var sc = cli::new_scanner(1);
            loop {
                let tok = cli::next(sc, fold_argv[..]);
                if tok.kind == cli::TokenKind.End { break; }
                if cli::match_flag_fold(tok, "type", 0)
                    || cli::match_flag_fold(tok, "user-data-dir", 0)
                    || cli::match_flag_fold(tok, "device-scale-factor", 0)
                    || cli::match_flag_fold(tok, "disable-gpu", 0)
                    || cli::match_flag_fold(tok, "enable-osr", 0)
                    || cli::match_flag_fold(tok, "log-level", 0)
                    || cli::match_flag_fold(tok, "max-mem-mb", 0) {
                    acc += tok.name.len;
                }
            }
        }
        samples.push(clock_ns() - t0);
        chk += acc;
    }
    emit_bench("scan_match_flag_fold", iters, iters * fold_bytes, median_ns(samples[..]), chk);

    // 3. parse_u64 hot loop
    samples.clear();
    chk = 0;
    for _ in rounds {
        let t0 = clock_ns();
        var acc: i64 = 0;
        for _ in iters {
            for &s in u64_inputs {
                let v, e = cli::parse_u64(s);
                if e == cli::Error.Ok { acc += (v & 0xFFFF) as! i64; }
            }
        }
        samples.push(clock_ns() - t0);
        chk += acc;
    }
    emit_bench("parse_u64", iters * u64_inputs.len, iters * u64_bytes, median_ns(samples[..]), chk);

    // 4. parse_i64 hot loop
    samples.clear();
    chk = 0;
    for _ in rounds {
        let t0 = clock_ns();
        var acc: i64 = 0;
        for _ in iters {
            for &s in i64_inputs {
                let v, e = cli::parse_i64(s);
                if e == cli::Error.Ok { acc += v & 0xFFFF; }
            }
        }
        samples.push(clock_ns() - t0);
        chk += acc;
    }
    emit_bench("parse_i64", iters * i64_inputs.len, iters * i64_bytes, median_ns(samples[..]), chk);

    // 5. parse_bool hot loop
    samples.clear();
    chk = 0;
    for _ in rounds {
        let t0 = clock_ns();
        var acc: i64 = 0;
        for _ in iters {
            for &s in bool_inputs {
                let v, e = cli::parse_bool(s);
                if e == cli::Error.Ok && v { acc += 1; }
            }
        }
        samples.push(clock_ns() - t0);
        chk += acc;
    }
    emit_bench("parse_bool", iters * bool_inputs.len, iters * bool_bytes, median_ns(samples[..]), chk);
}
