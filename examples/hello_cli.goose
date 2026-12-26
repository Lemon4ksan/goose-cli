// SPDX-License-Identifier: Apache-2.0
// Copyright (c) 2026 Lemon4ksan

import std;
import cli from "..";

fn main() {
    let argv:  const u8[:][6] = ["demo", "-v", "--port=8080", "--mode", "compact", "index.html"];
    let modes: const u8[:][3] = ["classic", "compact", "vertical"];

    var verbose = false;
    var port:       i64 = 0;
    var mode_idx:   i64 = 0;
    var target_idx: i64 = -1;

    var sc = cli::new_scanner(1);
    loop {
        let tok = cli::next(sc, argv[..]);
        if tok.kind == cli::TokenKind.End { break; }
        assert(tok.kind != cli::TokenKind.Error);
        if cli::match_flag(tok, "verbose", 'v') {
            assert(cli::expect_no_value(tok) == cli::Error.Ok);
            verbose = true;
        } else if cli::match_flag(tok, "port", 'p') {
            let p, err = cli::take_u64_range(sc, argv[..], 1, 65535);
            assert(err == cli::Error.Ok);
            port = p as! i64;
        } else if cli::match_flag(tok, "mode", 'm') {
            let m, err = cli::take_enum(sc, argv[..], modes[..]);
            assert(err == cli::Error.Ok);
            mode_idx = m;
        } else if tok.kind == cli::TokenKind.Positional {
            target_idx = tok.arg_index;
        }
    }

    assert(cli::is_valid_flag_name("port"));
    assert(verbose && port == 8080 && mode_idx == 1 && target_idx == 5 && argv[target_idx] == "index.html");

    let opts: cli::OptionSpec[2] = [
        cli::OptionSpec { short: 'p', long: "port", value_name: "PORT", summary: "Listen port" },
        cli::OptionSpec { long: "verbose", summary: "Enable verbose logs", .. },
    ];
    let empty_cmds: cli::CommandSpec[0] = [];
    var help: u8[..512] = [];
    assert(
        cli::format_usage("demo", "[OPTIONS] <FILE>", "Sample CLI.", empty_cmds[..], opts[..], help)
            == cli::Error.Ok,
    );
    print(help[..]);
}
