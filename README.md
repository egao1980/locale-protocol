# locale-protocol

Locale identity for cl-stack: BCP 47 tags in canonical form, the current locale (dynamic binding only), OS discovery (`LC_ALL` / `LC_*` / `LANG`), Accept-Language negotiation, and locale parameters that l10n and other protocols resolve from the current locale. Pure Lisp, no locale data. Like Java `Locale` and Babel `Locale`.

**Status:** 0.2.0, alpha. Pure Lisp, `uiop` only. API: [docs/BRIEF.md](docs/BRIEF.md) (egao1980/cl-stack#1083). Canonical form checked against JDK 27 `java.util.Locale` (fixture and generator in `tests/fixtures/`).

```lisp
(stack-locale:locale-tag "zh-hant-tw")                 ; => "zh-Hant-TW"
(stack-locale:locale-parents "de-AT")                  ; => (#<LOCALE de-AT> #<LOCALE de> #<LOCALE und>)
(stack-locale:with-locale "de-AT" (stack-locale:current-locale)) ; => #<LOCALE de-AT>
(stack-locale:negotiate-locale "de-AT,de;q=0.9,en;q=0.8" '("en" "de")) ; => #<LOCALE de>
(stack-locale:parse-posix-locale "de_DE.UTF-8@euro")   ; => #<LOCALE de-DE-u-cu-eur :ENCODING :UTF-8>
```

Locale parameters: a protocol (l10n, datetime …) names a setting once, the locale supplies it when a caller leaves it out.

```lisp
(stack-locale:define-locale-parameter :calendar :unicode-key "ca"
  :parse (lambda (s) (intern (string-upcase s) :keyword)) :default :gregory)
(stack-locale:locale-parameter :calendar "th-TH-u-ca-buddhist") ; => :BUDDHIST, :EXTENSION
(stack-locale:locale-parameter :calendar "de")                  ; => :GREGORY, :DEFAULT
(stack-locale:with-locale-parameters (:calendar :iso8601)
  (stack-locale:locale-parameter :calendar))                    ; => :ISO8601, :OVERRIDE
```

Resolution: override > `-u-` keyword > `locale-default` methods up the parent chain > registered default > `missing-locale-parameter` (with `use-value`).

## Text encoding and line end

Two standard parameters, registered by locale-protocol itself:

- `:encoding`: an encoding keyword (IANA / Java name, lowercased: `:utf-8`, `:euc-jp`, `:shift_jis`). Default `:utf-8`.
- `:line-end`: `:lf` or `:crlf`. The root locale answers `(platform-line-end (uiop:operating-system))`: `:crlf` on Windows, `:lf` elsewhere.

`os-locale` adds both as overrides: the encoding from the codeset of `LC_ALL` > `LC_CTYPE` > `LANG` (no codeset, `C`, `POSIX`: none, so UTF-8). `codeset-encoding` maps a POSIX codeset with glibc's normalisation; an unknown one signals `unknown-codeset` (`use-value`, `continue`). No tag form: set them explicitly with `locale-with-parameters` / `with-locale-parameters`.

```lisp
(stack-locale:os-locale :environment '(("LANG" . "ja_JP.eucJP")))  ; => #<LOCALE ja-JP :ENCODING :EUC-JP :LINE-END :LF>
(stack-locale:codeset-encoding "ISO8859-15")                     ; => :ISO-8859-15
(stack-locale:with-locale-parameters (:encoding :shift_jis :line-end :crlf)
  (stack-locale:locale-parameter :encoding))                      ; => :SHIFT_JIS, :OVERRIDE
```

## Changelog

- 0.3.0 (2026-12-27): a malformed bare codeset (`.UTF-8`, `UTF-8.`, `8859.1`, `" utf8 "`) signals `malformed-locale-tag`; it was read as the root with that encoding (#8). `current-locale` skips such a variable.
- 0.2.0 (2026-12-24): text encoding and line end as standard locale parameters `:encoding` / `:line-end` (#2). `codeset-encoding`, `platform-line-end`, `unknown-codeset`. `parse-posix-locale` keeps the codeset as `:encoding`; `os-locale` results carry `:encoding` and `:line-end`.
- 0.1.0 (2026-12-24): first release. Locale class, BCP 47 canonical form, parent chain, `*locale*` / `with-locale`, OS discovery (`LC_ALL` / `LC_*` / `LANG`), Accept-Language negotiation (RFC 4647), locale parameters.

Part of [cl-stack](https://github.com/egao1980/cl-stack).

## License

MIT — see [LICENSE](LICENSE).
