# locale-protocol: capability brief

Locale identity for cl-stack (egao1980/cl-stack#1083): BCP 47 tags, the current locale, OS discovery, Accept-Language negotiation, and locale parameters that other protocols resolve from the current locale, text encoding and line end among them (locale-protocol#2). Like Java `java.util.Locale` and Babel `Locale`, without any per-locale data.

## Home (decided)

Own repo `egao1980/locale-protocol`, system `locale-protocol`. i18n (messages), l10n (formatting) and datetime (calendars) all need the same locale identity; none depends on another for it.

- **Pure Lisp, no backend generic.** BCP 47 parsing, canonical form, parent chain and negotiation are syntax over the tag: no CLDR data, so no ICU. The one extension point that reaches outside Lisp is `platform-locale-name` (OS user settings).
- **Dependencies:** `uiop` only (ships with ASDF: `uiop:getenv`, `uiop:operating-system`). No third-party systems, no other stack protocol.
- **Moves here from i18n-protocol:** the `locale` class, `*locale*`, `with-locale`, `make-locale`, `parse-locale`, `accept-language` (now `negotiate-locale`). `available-locales` does not move: it is backend data (ICU), so it stays with the i18n / l10n backends.

## API (locked)

Package `locale-protocol`, nickname `stack-locale`. Everything below is exported; nothing else is public.

### Locale objects

| Symbol | Meaning |
| --- | --- |
| `locale`, `localep` | The class (immutable, no writers) and its predicate. |
| `(parse-locale string)` | Parse a BCP 47 tag (RFC 5646). Returns a locale in canonical form. Not a string: `type-error`. |
| `(make-locale &key language script region variants extensions private-use)` | Strings (any case), `variants` a list, `extensions` an alist like `locale-extensions`. Each part is checked against its own RFC 5646 production (language 2–8 letters, script 4 letters, region 2 letters or 3 digits, …); a bad part signals `malformed-locale-tag` (string: the parts joined with `-`, position NIL). The result is the locale `parse-locale` returns for the joined tag. No arguments: the root locale. |
| `(locale designator)` | Coerce a designator: a locale is returned as is (`eq`); a string goes through `parse-locale`. Anything else, NIL included: `type-error` (expected type `(or locale string)`). |
| `(root-locale)` | The root locale, tag `"und"`. The same object on every call. |
| `(locale-root-p designator)` | True when the tag is `"und"` (parameter overrides do not matter). |
| `(locale= a b)` | Designators. True when the canonical tags are `string=` and the parameter overrides hold the same keys with `equal` values. |

Readers. Each takes a locale designator.

| Reader | Value |
| --- | --- |
| `locale-tag` | The canonical tag, a string. Hash locales by this in an `equal` table (locales with parameter overrides compare by more than the tag: see `locale=`). |
| `locale-language` | Lowercase string, NIL for the root / `und`. |
| `locale-script` | Titlecase 4-letter string or NIL. |
| `locale-region` | Uppercase 2-letter or 3-digit string, or NIL. |
| `locale-variants` | List of lowercase strings, in tag order. |
| `locale-extensions` | Alist `(singleton-char . "subtags")` for every extension but `x`, sorted by singleton, values canonical (`#\u . "ca-gregory-co-phonebk"`). |
| `(locale-extension locale char)` | The subtags string for singleton CHAR (case-insensitive), or NIL. `#\x` answers the private use, as Java `getExtension`. |
| `locale-private-use` | The `x-` part without the `x-` (`"twain"`), or NIL. |
| `locale-unicode-keywords` | Alist `("key" . "type")` of the `-u-` keywords, sorted by key. A key with no type has type `""`. |
| `(locale-unicode-keyword locale key)` | The type string for KEY (case-insensitive), or NIL. |
| `locale-unicode-attributes` | Sorted list of `-u-` attributes. |
| `locale-parameters` | Plist of parameter overrides (see Parameters), NIL for none. |

### Canonical form (locked)

The reference is `java.util.Locale`: `new Locale.Builder().setLanguageTag(tag).build().toLanguageTag()` on JDK 27, with these differences (all from RFC 5646):

1. Variant subtags are lowercase (Java keeps their case; ICU and RFC 5646 §2.1.1 lowercase them).
2. A repeated variant (§2.2.5) or a repeated singleton (§2.2.9), case-insensitive, is malformed; the position is that of the repeat (`de-DE-1996-1996` → 11, `en-a-bbb-a-ccc` → 9). Java keeps the variant and drops the singleton.
3. The empty string is malformed at position 0. Java reads it as the root.

Input case never matters (Java's `UND` vs `und` quirk is not kept: the generator feeds Java the lowercased tag). What that means in practice: case conventions (`en-US`, `zh-Hant-TW`), extlang replaces the language (`zh-yue-HK` → `yue-HK`), the 26 grandfathered tags map as Java maps them (`i-klingon` → `tlh`, `en-GB-oed` → `en-GB-x-oed`, `i-default` → `en-x-i-default`), legacy codes `iw` / `in` / `ji` → `he` / `id` / `yi`, extensions sorted by singleton, `-u-` attributes and keywords sorted, a repeated `-u-` key keeps the first (UTS #35). No CLDR alias data (`sh` stays `sh`), no likely-subtags.

### Parent chain (locked)

`(locale-parent designator)` → the next locale up, NIL for the root. `(locale-parents designator)` → the chain from the locale itself down to the root, inclusive. Truncation, no CLDR `parentLocales`:

1. drop all extensions and private use (in one step), then
2. drop variants one at a time from the last, then
3. the region, then the script, then the language (→ root).

`zh-Hant-TW` → `zh-Hant` → `zh` → `und`. `de-DE-u-co-phonebk` → `de-DE` → `de` → `und`. Parents carry no parameter overrides.

### Printing

- `princ` (`*print-escape*` NIL): the tag, `de-AT`.
- `prin1`: `#<LOCALE de-AT>`, then ` key value` for each parameter override, printed with `~S`: `#<LOCALE de :TOY-WEEK-START :SUN>`. Literally `LOCALE`, whatever the current package.
- `*print-readably*` true: `print-not-readable`, as `print-unreadable-object` does.
- `make-load-form` is defined and returns one creation form (no init form): a locale literal in compiled code loads as a `locale=` locale, overrides included.

### Current locale (locked)

| Symbol | Meaning |
| --- | --- |
| `*locale*` | A locale or NIL. Global value NIL: "the OS locale". Bind it with `with-locale`. |
| `(current-locale)` | `*locale*` when it is a locale, else `(os-locale)` with malformed OS values and unknown codesets skipped (the `continue` restarts below). Never cached: each call reads the environment again. |
| `(with-locale designator &body body)` | Bind `*locale*` to `(locale designator)` (evaluated once) around BODY. |

- **Dynamic binding only.** No `(setf current-locale)`, no process-wide setter. A new thread sees the global value (NIL → OS locale) unless its creator binds `*locale*` in it.

### OS discovery (locked)

`(os-locale &key (category :messages) environment os)` → a locale.

- CATEGORY: `:messages`, `:ctype`, `:collate`, `:monetary`, `:numeric` or `:time`; anything else is a `type-error`.
- Sources in order (POSIX): `LC_ALL`, then `LC_<CATEGORY>` (`LC_MESSAGES` …), then `LANG`. An empty value counts as unset. The first set one decides the tag; its value is read with the `parse-posix-locale` grammar, its codeset ignored for the tag (the tag never fails for its codeset).
- The result also carries the OS parameters `:encoding` and `:line-end` as overrides (see Text encoding and line end).
- None set: `(platform-locale-name os category)`; NIL from it → `(root-locale)`.
- ENVIRONMENT: when supplied, an alist `(("LANG" . "de_DE.UTF-8") …)` that stands in for the process environment (the test seam). When not supplied, `uiop:getenv`.
- OS: default `(uiop:operating-system)`.
- A malformed value signals `malformed-locale-tag` with two restarts: `use-value` (a designator to use instead) and `continue` (ignore that variable and go on to the next source).

`(parse-posix-locale string)` → a locale. Grammar `language[_territory][.codeset][@modifier]`, case-insensitive:

- `language` 2–3 letters, `territory` 2 letters or 3 digits. Codeset and modifier, when their `.` / `@` is there, are non-empty. The codeset becomes the `:encoding` override through `codeset-encoding` (`ja_JP.eucJP` → `#<LOCALE ja-JP :ENCODING :EUC-JP>`); no codeset, no override.
- `C` and `POSIX`, with or without a codeset (`C.UTF-8`): the root (with `:encoding` from the codeset when there is one).
- A name that fails the grammar but is a known codeset by itself (`UTF-8`, `utf8`: macOS sets `LC_CTYPE=UTF-8`) is the root with that encoding. The grammar is tried first: `gbk` is the language `gbk`. By itself a codeset is ASCII letters, digits, `-` and `_`, with a letter or digit at both ends: `.UTF-8`, `UTF-8.`, `8859.1` and `" utf8 "` are malformed (#8). `codeset-encoding` keeps glibc's normalisation.
- Modifiers: `euro` → `-u-cu-eur` (as ICU), `latin` → script `Latn`, `cyrillic` → script `Cyrl`, `valencia` → variant `valencia`; any other modifier is ignored. No modifier sets the encoding (`de_DE@euro` has none; glibc's charmap would say ISO-8859-15, but that is locale data).
- The result is canonical as above (`iw_IL` → `he-IL`).
- Anything else (`en-US`, `de_DE_X`, `""`, `ARMSCII-8`) is malformed: `malformed-locale-tag` with `use-value`. Malformed is checked before the codeset.
- A well-formed name with an unknown codeset (`hy_AM.ARMSCII-8`): `unknown-codeset` with `use-value` (an encoding keyword, becomes the override) and `continue` (the locale without `:encoding`).

`(platform-locale-name os category)` — generic function. Methods specialise OS with `eql` on the keyword `uiop:operating-system` returns and answer a locale or NIL. The default method answers NIL. This slice ships no other method.

- **Deferred (follow-up issue):** macOS (`CFLocaleCopyCurrent` / `CFLocaleGetIdentifier`, plus `AppleLanguages`) and Windows (`GetUserDefaultLocaleName`, `GetUserPreferredUILanguages`) through CFFI, as methods on `platform-locale-name` in a separate system, so the protocol stays dependency-free. Until then a macOS GUI process with no `LANG` gets the root locale.
- Not read: `LANGUAGE` (GNU priority list for messages). Message catalogs can read it themselves for now.

### Negotiation (locked)

`(negotiate-locale preferences available &key default)` → the matching element of AVAILABLE as `(locale element)` (so the same object when it is a locale), else `(locale default)` when DEFAULT is non-NIL, else NIL.

- PREFERENCES: an `Accept-Language` header string (RFC 9110 §12.5.4: ranges with optional `;q=` weights), or a list of designators (all weight 1, in order).
- AVAILABLE: a list of designators. A malformed one signals `malformed-locale-tag`.
- Algorithm: RFC 4647 §3.4 Lookup over the ranges by descending weight (ties keep header order), `*` skipped, weight 0 excluded. No hit: RFC 4647 §3.3.1 basic filtering with the same ranges (`*` matches everything), first hit in range order then AVAILABLE order. The reference is Java `Locale.lookupTag`, then the first of `Locale.filterTags`.
- Subtags compare case-insensitively; AVAILABLE entries compare by their canonical tag.
- Lenient on the header: an ill-formed range or weight drops that entry, never an error (browsers send junk).

### Parameters (locked)

The mechanism by which the locale supplies parameters to explicit l10n methods (user, 2026-12-24). l10n methods stay explicit: every setting is an ordinary parameter. When the caller leaves one out, the method asks the locale for it. This protocol owns the mechanism and knows no parameter names; l10n-protocol (and datetime-protocol …) define the names and the data (egao1980/l10n-protocol#8).

| Symbol | Meaning |
| --- | --- |
| `(define-locale-parameter name &key unicode-key parse default documentation)` | Macro, works at top level and inside a function (no compile-time effect needed). Register parameter NAME (a symbol, usually a keyword). UNICODE-KEY: a 2-character `-u-` key (`"ca"`) whose type in a tag supplies the value; PARSE: function from that type string to the value (default `identity`); DEFAULT: the value when nothing else answers (absent: no default). Arguments are evaluated. Redefinition replaces. Returns NAME. |
| `(locale-default key locale)` | Generic function for the data. Methods specialise KEY with `eql` and answer `(values value t)`, or `(values nil nil)` for "this locale has none". The default method answers `(values nil nil)`. LOCALE is always a locale object. |
| `(locale-parameter key &optional (locale (current-locale)))` | Resolve KEY for the designator LOCALE. Returns `(values value source)`. |
| `(locale-with-parameters designator &rest plist)` | A new locale: same tag, these overrides on top of the designator's own (a later value for a key replaces an earlier one). |
| `(with-locale-parameters (&rest plist) &body body)` | `(with-locale (locale-with-parameters (current-locale) ,@plist) ,@body)`. Overrides a single default in a dynamic scope without building a new tag. |

Resolution order in `locale-parameter`, first answer wins:

1. KEY not registered: `unknown-locale-parameter`.
2. An override in `(locale-parameters locale)` → source `:override`.
3. The locale's `-u-` keyword for the parameter's UNICODE-KEY, through PARSE → source `:extension`.
4. `locale-default` on each locale of `(locale-parents locale)`, the locale itself first, the root last → source: the locale that answered.
5. The registered DEFAULT → source `:default`.
6. Otherwise `missing-locale-parameter`.

Both conditions offer `use-value`: its value is returned as the first value.

The consumer pattern (not part of this protocol):

```lisp
(defun format-date (date &key (locale (current-locale)) (calendar nil calendar-p))
  (let ((calendar (if calendar-p calendar (locale-parameter :calendar locale))))
    ...))
```

### Text encoding and line end (locked, locale-protocol#2)

User decision (cl-stack#1083, answer 1): text encoding and line end are part of the locale. They are two standard parameters that locale-protocol registers itself, through its own mechanism. Consumers (encoding-protocol `make-text-stream` and string codecs, pathlib and process text I/O) read them with `locale-parameter` when the caller leaves `:encoding` / `:line-end` out.

| Parameter | Values | Registered default | `-u-` key |
| --- | --- | --- | --- |
| `:encoding` | An encoding keyword: the IANA / Java charset name, lowercased, as a keyword (`:utf-8`, `:euc-jp`, `:iso-8859-15`, `:shift_jis`, `:windows-1251`). encoding-protocol's `find-encoding` / `normalize-encoding` resolve every one. | `:utf-8` (source `:default`) | none |
| `:line-end` | `:lf` or `:crlf`, as encoding-protocol's `make-text-stream :line-end`. | none; locale-protocol's `locale-default` method answers on the root locale with `(platform-line-end (uiop:operating-system))`, read at call time (source: the root locale). | none |

- Names match the consumer's keyword arguments: `(make-text-stream s :encoding (locale-parameter :encoding) :line-end (locale-parameter :line-end))`.
- **No dependency on encoding-protocol.** locale-protocol owns the POSIX codeset table below (as Python's `locale.locale_encoding_alias` does) and answers keywords; it never checks a value against encoding-protocol. `locale-with-parameters` takes any value; a bad one is the consumer's error.
- **No tag form.** BCP 47, CLDR and Java have no encoding key; a `-x-` private-use form would be another application's private use, and parents, negotiation and i18n catalogs drop or misread it. Explicit values are parameters only: `locale-with-parameters` / `with-locale-parameters`. `de-DE-x-iso8859-1` has no encoding.
- Printing and `locale=` are the existing parameter rules: `#<LOCALE de-DE :ENCODING :UTF-8 :LINE-END :LF>`; an OS locale is not `locale=` to its bare tag.

`(codeset-encoding string)` → the encoding keyword for a POSIX codeset (the part after `.`).

- Matching: glibc's codeset normalisation (`_nl_normalize_codeset`): keep ASCII letters and digits, lowercase them; all digits → prefix `iso`. `ISO8859-15`, `ISO-8859-15`, `iso885915`, `8859_15` are one key.
- Not a string: `type-error`. Not in the table (`""` included): `unknown-codeset` (reader `unknown-codeset-name`, the string as given) with `use-value` (returned) and `continue` (returns NIL).
- The table: Java's supported charsets that encoding-protocol also resolves. The keyword is `Charset.forName(codeset).name()` lowercased (JDK 27 fixture).

| Normalised keys | Keyword |
| --- | --- |
| `utf8` | `:utf-8` |
| `usascii`, `ascii`, `ansix341968` | `:us-ascii` |
| `iso88591` … `iso88599`, `iso885913`, `iso885915` | `:iso-8859-1` … `:iso-8859-9`, `:iso-8859-13`, `:iso-8859-15` |
| `eucjp` | `:euc-jp` |
| `sjis`, `shiftjis` | `:shift_jis` |
| `gb18030` | `:gb18030` |
| `gb2312`, `euccn` | `:gb2312` |
| `gbk` | `:gbk` |
| `big5` | `:big5` |
| `euckr` | `:euc-kr` |
| `koi8r` / `koi8u` | `:koi8-r` / `:koi8-u` |
| `cp1250` … `cp1258`, `windows1250` … `windows1258` | `:windows-1250` … `:windows-1258` |
| `cp866`, `ibm866` / `cp437`, `ibm437` | `:ibm866` / `:ibm437` |
| `tis620` | `:tis-620` |

Unknown on purpose: what Java rejects (`ISO8859-10`, `-11`, `-14`, `-16`, `ARMSCII-8`, `GEORGIAN-PS`, `PT154`, `VISCII`, glibc's `ujis`) and what encoding-protocol has no charset for (`eucTW`, `BIG5-HKSCS`, `CP949`).

`(platform-line-end os)` — generic function, OS as `platform-locale-name` (`eql` on the `uiop:operating-system` keyword). Default method `:lf`; a method on `:win` answers `:crlf`. Pure Lisp: both ship here.

**From the OS** (`os-locale`):

- `:encoding` follows `LC_CTYPE`, whatever CATEGORY, as `nl_langinfo(CODESET)` does: the first set (non-empty) of `LC_ALL`, `LC_CTYPE`, `LANG`. Its codeset → `:encoding` override; a bare known codeset (`LC_CTYPE=UTF-8`) too. No codeset, `C`, `POSIX`, nothing set, or only a platform answer: no override, so the default `:utf-8`.
- In these encoding sources a malformed value adds nothing, signals nothing and the next source is read (the tag sources signal as before). An unknown codeset signals `unknown-codeset` once, from the encoding sources (`use-value`: that encoding; `continue`: no override). `current-locale` continues both.
- `:line-end` is `(platform-line-end os)` on every result, the root included.
- Override order on the result: `:encoding` (when present), then `:line-end`, then the overrides the locale already had (from `use-value` or `platform-locale-name`), which win.

**C / POSIX and no codeset: UTF-8.** What the references do (macOS, JDK 27.0.1, CPython 3.15.2; commands in locale-protocol#2):

| Environment | Java `native.encoding` | Java `file.encoding` / `Charset.defaultCharset()` / `sun.jnu.encoding` | Python `locale.getencoding()` | Python `getpreferredencoding(False)` (UTF-8 mode on by default, PEP 686) | Here |
| --- | --- | --- | --- | --- | --- |
| `LANG=C` | `US-ASCII` | `UTF-8` | `UTF-8` (C coerced to `C.UTF-8`, PEP 538) | `utf-8` | `:utf-8` default |
| `LC_ALL=C LANG=ja_JP.eucJP` | `US-ASCII` | `UTF-8` | `US-ASCII` | `utf-8` | `:utf-8` default |
| `LANG=de_DE` | `ISO8859-1` (charmap) | `UTF-8` | `utf-8` | `utf-8` | `:utf-8` default |
| `LANG=ja_JP.eucJP` | `eucJP` | `UTF-8` | `eucJP` | `utf-8` | `:euc-jp` |
| `LANG=de_DE.UTF-8 LC_CTYPE=ja_JP.eucJP` | `eucJP` | `UTF-8` | `eucJP` | `utf-8` | `:euc-jp` |
| `LANG=de_DE.UTF-8 LC_TIME=ru_RU.KOI8-R` | `UTF-8` | `UTF-8` | `UTF-8` | `utf-8` | `:utf-8` |
| `LC_CTYPE=UTF-8` | `UTF-8` | `UTF-8` | `UTF-8` | `utf-8` | `:utf-8` |
| nothing set | `UTF-8` | `UTF-8` | `UTF-8` | `utf-8` | `:utf-8` default |

The locale's codeset is what Java calls `native.encoding` and Python `getencoding()`: it is kept when the name says it. Where the name does not say it, both runtimes' text default is UTF-8 (JEP 400, PEP 686), and the charmap answer (ASCII for C, ISO-8859-1 for `de_DE`) needs locale data this protocol does not hold. So: UTF-8.

**Line end.** `System.lineSeparator()` and `os.linesep`: `\r\n` on Windows, `\n` elsewhere (`\n` on macOS, checked). Not from the tag: no locale names a line end.

## Conditions (locked)

| Condition | Parent | Readers |
| --- | --- | --- |
| `locale-error` | `error` | — |
| `malformed-locale-tag` | `locale-error` | `malformed-locale-tag-string` (the input), `malformed-locale-tag-position` (0-based index of the first bad subtag, or NIL) |
| `locale-parameter-error` | `locale-error` | `locale-parameter-error-key`, `locale-parameter-error-locale` (the locale asked) |
| `unknown-locale-parameter` | `locale-parameter-error` | — |
| `missing-locale-parameter` | `locale-parameter-error` | — |
| `unknown-codeset` | `locale-error` | `unknown-codeset-name` (the codeset string as given) |

- Every condition has a `:report`.
- `parse-locale`, `parse-posix-locale` and `locale` (on a string) establish `use-value` around the signal: the value, a designator, is coerced with `locale` and returned.
- `os-locale` adds `continue` (skip the variable).
- `unknown-codeset`: `use-value` (an encoding) and `continue` (no encoding) from `codeset-encoding`, `parse-posix-locale` and `os-locale`.
- Wrong argument types: `type-error`.

## Out of scope

- Per-locale data: default calendar, first day of week, currency, measurement system, number / date / currency patterns → l10n-protocol (#8) with the ICU backends, through `locale-default` methods.
- CLDR data in the identity: likely subtags (`maximize` / `minimize`), `parentLocales`, alias canonicalisation (`sh` → `sr-Latn`), validity against the IANA registry, display names.
- `available-locales`: backend data.
- RFC 4647 extended filtering (`de-*-DE`), Accept-Language with CLDR distance matching (ICU `LocaleMatcher`).

## For the user to confirm

Answered 2026-12-24 (cl-stack#1083): 1 changed (encoding and line end are part of the locale: section above), 2–6 confirmed. Kept for the record; the new points from locale-protocol#2 are 7–12.

1. ~~Encoding and line ending are not part of the locale.~~ Changed: they are (Text encoding and line end).
2. **Reading of the parameters remark.** Overrides live on the locale object (`locale-with-parameters`), so `with-locale "ja"` inside `with-locale-parameters` drops them, and `locale=` sees them. The alternative was a separate special variable that applies to every locale.
3. **Global value NIL = OS locale, read on every call** (Java-like default, no caching, no setter). The alternative: root unless the application binds one.
4. **Negotiation = Lookup, then basic filtering**, so `Accept-Language: en` picks `en-US` when only regional English exists. The old i18n backends used an ad-hoc score.
5. **Parent chain = truncation**, no CLDR `parentLocales` (`en-AU` → `en`, not `en-001`). CLDR parents could come later as l10n data.
6. **Canonical form = Java's**, with the three RFC 5646 differences above (lowercase variants, repeated variants / singletons malformed, empty string malformed).
7. **No codeset, `C`, `POSIX` → UTF-8**, not the charmap Java's `native.encoding` reports (US-ASCII for C, ISO-8859-1 for `de_DE`, ISO-8859-15 for glibc's `@euro` names).
8. **Codeset table = Java ∩ encoding-protocol.** ISO-8859-10/11/14/16, PT154, `ujis` (Java rejects; Python and encoding-protocol know some) and eucTW, Big5-HKSCS, CP949 (encoding-protocol lacks) are unknown. Adding the first group needs another reference (Python's codec names).
9. **Keywords are IANA / Java names** (`:shift_jis`, `:windows-1251`, `:us-ascii`), not encoding-protocol's canonical keywords (`:shift-jis`, `:cp1251`, `:ascii`), so locale-protocol needs nothing from encoding-protocol.
10. **No tag form** for either parameter (no `-x-` private use).
11. **Every `os-locale` result carries `:line-end`**, so it is never `locale=` to its bare tag; explicit locales get the platform's line end from the root, at call time.
12. **Windows:** no LANG → no encoding override → UTF-8, not the ANSI code page (Java `native.encoding` = `Cp1252` there). The deferred Windows `platform-locale-name` method could add the console / ANSI code page later.

## Tests (acceptance)

- `tests/fixtures/java-locale.sexp`: generated by `tests/fixtures/GenerateLocaleFixtures.java` (JDK 27 `java.util.Locale`; run it with `java tests/fixtures/GenerateLocaleFixtures.java > tests/fixtures/java-locale.sexp`). Canonical forms, readers, parent chains, malformed tags with error positions, negotiation results, POSIX names (the mapping above, canonicalised by Java). Never edited by hand.
- `tests/tag-test.lisp`: every fixture record, plus the three differences from Java.
- `tests/api-test.lisp`: designators, equality, printing, `make-locale`, conditions and restarts.
- `tests/current-test.lisp`: `with-locale` nesting, non-local exit, threads, `os-locale` precedence through the ENVIRONMENT seam.
- `tests/parameter-test.lisp`: the parameter mechanism with a toy consumer defined in the test file.
- `tests/encoding-test.lisp` (locale-protocol#2): `codeset-encoding` against the fixture's `:codeset` records (`java.nio.charset.Charset.forName(codeset).name()`, lowercased; NIL = Java rejects it), glibc spellings against those records, the unknown-codeset restarts, POSIX names with codesets, `os-locale` encoding precedence through ENVIRONMENT (each case agrees with the table above), `platform-line-end` and the OS seam, explicit overrides, printing and `locale=`.
