---
system: locale-protocol
test-system: locale-protocol/tests
brief: docs/BRIEF.md
---

Implement `locale-protocol` 0.1.0 in `src/` (egao1980/cl-stack#1083), exactly as `docs/BRIEF.md` locks it. The package and its exports already exist in `src/package.lisp`; export nothing more.

- Locale objects: the immutable `locale` class, `parse-locale` (RFC 5646 well-formedness, canonical form = Java's with the three listed differences, grandfathered and legacy mappings, extension and `-u-` sorting), `make-locale` (per-part checks), `locale` designators, `root-locale`, `locale=`, all readers, printing, `make-load-form`.
- Parent chain by truncation; `negotiate-locale` (RFC 4647 Lookup, then basic filtering; lenient on the header).
- `*locale*`, `current-locale`, `with-locale`: dynamic binding only, no setter.
- `os-locale` (`LC_ALL` > `LC_<CATEGORY>` > `LANG`, empty = unset, then `platform-locale-name`, then the root; restarts `use-value` and `continue`), `parse-posix-locale`, the `platform-locale-name` generic with its NIL default method. No macOS or Windows methods in this slice.
- Parameters: `define-locale-parameter`, `locale-default`, `locale-parameter` (resolution order as in the brief, second value the source), `locale-with-parameters`, `with-locale-parameters`.
- Conditions with `:report`, readers and the `use-value` / `continue` restarts the brief names.
- Dependencies: `uiop` only. Pure Lisp, portable (SBCL, CCL, ABCL); no `sb-*`.

Done when `tests/` passes. Do not edit `tests/` (fixtures and generator included), this file or `docs/BRIEF.md`.
