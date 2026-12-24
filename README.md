# locale-protocol

Locale identity for cl-stack: BCP 47 tags in canonical form, the current locale (dynamic binding only), OS discovery (`LC_ALL` / `LC_*` / `LANG`), Accept-Language negotiation, and locale parameters that l10n and other protocols resolve from the current locale. Pure Lisp, no locale data. Like Java `Locale` and Babel `Locale`.

**Status:** contract only. API: [docs/BRIEF.md](docs/BRIEF.md) (egao1980/cl-stack#1083).

```lisp
(stack-locale:locale-tag "zh-hant-tw")                 ; => "zh-Hant-TW"
(stack-locale:locale-parents "de-AT")                  ; => (#<LOCALE de-AT> #<LOCALE de> #<LOCALE und>)
(stack-locale:with-locale "de-AT" (stack-locale:current-locale)) ; => #<LOCALE de-AT>
(stack-locale:negotiate-locale "de-AT,de;q=0.9,en;q=0.8" '("en" "de")) ; => #<LOCALE de>
(stack-locale:parse-posix-locale "de_DE.UTF-8@euro")   ; => #<LOCALE de-DE-u-cu-eur>
```

Part of [cl-stack](https://github.com/egao1980/cl-stack).

## License

MIT — see [LICENSE](LICENSE).
