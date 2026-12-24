# locale-protocol

Locale identity for cl-stack: BCP 47 tags in canonical form, the current locale (dynamic binding only), OS discovery (`LC_ALL` / `LC_*` / `LANG`), Accept-Language negotiation, and locale parameters that l10n and other protocols resolve from the current locale. Pure Lisp, no locale data. Like Java `Locale` and Babel `Locale`.

**Status:** 0.1.0, alpha. Pure Lisp, `uiop` only. API: [docs/BRIEF.md](docs/BRIEF.md) (egao1980/cl-stack#1083). Canonical form checked against JDK 27 `java.util.Locale` (fixture and generator in `tests/fixtures/`).

```lisp
(stack-locale:locale-tag "zh-hant-tw")                 ; => "zh-Hant-TW"
(stack-locale:locale-parents "de-AT")                  ; => (#<LOCALE de-AT> #<LOCALE de> #<LOCALE und>)
(stack-locale:with-locale "de-AT" (stack-locale:current-locale)) ; => #<LOCALE de-AT>
(stack-locale:negotiate-locale "de-AT,de;q=0.9,en;q=0.8" '("en" "de")) ; => #<LOCALE de>
(stack-locale:parse-posix-locale "de_DE.UTF-8@euro")   ; => #<LOCALE de-DE-u-cu-eur>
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

## Changelog

- 0.1.0 (2026-12-24): first release. Locale class, BCP 47 canonical form, parent chain, `*locale*` / `with-locale`, OS discovery (`LC_ALL` / `LC_*` / `LANG`), Accept-Language negotiation (RFC 4647), locale parameters.

Part of [cl-stack](https://github.com/egao1980/cl-stack).

## License

MIT — see [LICENSE](LICENSE).
