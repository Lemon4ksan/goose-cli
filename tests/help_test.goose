// SPDX-License-Identifier: Apache-2.0
// Copyright (c) 2026 Lemon4ksan

// RUN: goose build -o %t.exe %s
// RUN: %t.exe | %FileCheck %s

import std;
import cli from "..";

fn main() {
    let cmds: cli::CommandSpec[2] = [
        cli::CommandSpec { name: "gui", summary: "Launch desktop browser" },
        cli::CommandSpec { name: "extract", summary: "Extract structured content" },
    ];
    let opts: cli::OptionSpec[3] = [
        cli::OptionSpec { short: 'p', long: "port", value_name: "PORT", summary: "Listen port" },
        cli::OptionSpec { long: "no-color", summary: "Disable ANSI colors", .. },
        cli::OptionSpec { short: 'h', long: "help", summary: "Show help", .. },
    ];

    // 1. Full usage into bounded fixed buffer u8[..512]
    var fixed: u8[..512] = [];
    let err1 = cli::format_usage(
        "wing",
        "[OPTIONS] <URL>",
        "HTTP client and server.",
        cmds[..],
        opts[..],
        fixed,
    );
    assert(err1 == cli::Error.Ok);
    let expected: const u8[:] =
        "Usage: wing [OPTIONS] <URL>\nHTTP client and server.\n\nCommands:\n  gui      Launch desktop browser\n  extract  Extract structured content\n\nOptions:\n  -p, --port PORT  Listen port\n      --no-color   Disable ANSI colors\n  -h, --help       Show help\n";
    assert(fixed[..] == expected);

    // 2. Long-only options do not add 4-space short-flag gutter
    let long_only: cli::OptionSpec[2] = [
        cli::OptionSpec { long: "max-nodes", value_name: "N", summary: "Node limit", .. },
        cli::OptionSpec { long: "dark", summary: "Dark color scheme", .. },
    ];
    var dyn_out: u8[>..] = [];
    assert(cli::format_help(long_only[..], 2, 2, dyn_out) == cli::Error.Ok);
    assert(dyn_out[..] == "  --max-nodes N  Node limit\n  --dark         Dark color scheme\n");

    // 3. Transactional rollback on BufferTooSmall preserves existing prefix
    var small: u8[..20] = [];
    small.append("KEEP:");
    let err_small = cli::format_usage("wing", "[OPTS]", "", cmds[..], opts[..], small);
    assert(err_small == cli::Error.BufferTooSmall);
    assert(small[..] == "KEEP:");

    // CHECK: help_ok=true
    print("help_ok=true\n");
}
