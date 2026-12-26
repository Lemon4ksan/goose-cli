# Security policy

## Supported versions

`goose-cli` is in alpha (`0.x`). Security fixes are applied to the `main` branch
and the latest tagged release in `version.txt`.

## Reporting a vulnerability

Do not open public GitHub issues or pull requests for suspected vulnerabilities.
Report security bugs through [GitHub Private Vulnerability
Reporting](https://github.com/Lemon4ksan/goose-cli/security/advisories/new).

Include the following details in your report:

- Affected source file path (for example, `core/scanner.goose` or
  `core/parse.goose`).
- A reproduction test case written in Goose showing the argument vector and
  unexpected parse result.
- The impact class: option injection past `--`, NUL-byte smuggling, integer
  overflow or wrap-around, or buffer overflow during help formatting.

Reports receive an initial triage response within 7 days. Once a fix is verified
on `main`, an advisory is published upon release.

## Scope

The security boundary covers untrusted command-line argument slices passed to
`cli` scanner, typed value parser, and help formatting functions.

## Out of scope

- Shell quoting or argument splitting performed by the host OS or invoking shell
  prior to process entry.
- Capacity rejection (`Error.BufferTooSmall`) when formatting help text into
  a fixed-size caller buffer.
