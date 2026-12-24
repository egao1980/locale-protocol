---
system: locale-protocol
test-system: locale-protocol/tests
brief: docs/BRIEF.md
---

Implement locale-protocol 0.2.0: text encoding and line end as standard locale parameters (egao1980/locale-protocol#2), exactly as `docs/BRIEF.md` locks it ("Text encoding and line end", the changed OS discovery and `parse-posix-locale` rules, `unknown-codeset`). The new exports already exist in `src/package.lisp`; export nothing more.

- Register `:encoding` (default `:utf-8`) and `:line-end` (no registered default) with `define-locale-parameter`; a `locale-default` method for `:line-end` that answers on the root locale with `(platform-line-end (uiop:operating-system))` at call time.
- `codeset-encoding`: glibc codeset normalisation and the brief's table, nothing more; `unknown-codeset` with `use-value` / `continue`.
- `platform-line-end` generic: default `:lf`, `:win` → `:crlf`.
- `parse-posix-locale`: codeset → `:encoding` override; bare known codeset → root with it; malformed before unknown codeset.
- `os-locale`: encoding from `LC_ALL` > `LC_CTYPE` > `LANG` whatever the category (malformed skipped silently there, unknown codeset signalled once); `:line-end (platform-line-end os)` on every result; override order `:encoding`, `:line-end`, then the locale's own overrides, which win. `current-locale` continues `unknown-codeset` too.
- `unknown-codeset` condition (`locale-error`, reader `unknown-codeset-name`, `:report`).
- Version 0.2.0 in the `.asd`; README section for the two parameters.
- Dependencies: `uiop` only (no encoding-protocol). Pure Lisp, portable (SBCL, CCL, ABCL); no `sb-*`.

Done when `tests/` passes (96 tests: the 66 of 0.1.0 unchanged, 30 new in `tests/encoding-test.lisp`). Do not edit `tests/` (fixtures and generator included), this file or `docs/BRIEF.md`.
