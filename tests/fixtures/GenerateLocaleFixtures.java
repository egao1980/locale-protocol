// Fixture generator for locale-protocol tests.
// Reference: java.util.Locale (Builder.setLanguageTag, toLanguageTag, getters,
// LanguageRange, lookupTag, filterTags) and java.nio.charset.Charset (POSIX
// codesets). Run from the repo root:
//   java tests/fixtures/GenerateLocaleFixtures.java > tests/fixtures/java-locale.sexp
// Variants are lowercased in every canonical form (docs/BRIEF.md). Duplicate
// variants and singletons, and the empty string, are malformed in the brief
// but accepted by Java: those cases live in tests/, not here.
// The output is committed; tests never run Java.

import java.util.*;

public class GenerateLocaleFixtures {

    static final String[] WELL_FORMED = {
        "en", "EN", "en-us", "en-US", "de-AT", "de-at", "fr-CA",
        "zh-Hant-TW", "zh-hant-tw", "ZH-HANT-TW", "sr-Latn-RS", "sr-cyrl",
        "es-419", "en-001", "es-005", "und", "UND", "und-Latn", "und-US",
        "qaa", "abcdefgh", "en-Latn",
        "de-DE-1996", "de-CH-1901", "de-1996", "sl-rozaj-biske",
        "sl-ROZAJ-BISKE-1994", "ca-ES-valencia", "ca-ES-VALENCIA", "en-US-POSIX",
        "ja-JP-u-ca-japanese", "ja-jp-u-CA-JAPANESE", "th-TH-u-nu-thai",
        "de-DE-u-co-phonebk-ca-gregory", "de-u-co", "de-u-co-ca-buddhist",
        "en-u-attrb-attra-ca-gregory", "en-a-bbb-u-ca-gregory",
        "en-u-ca-gregory-a-bbb", "en-US-x-twain", "en-x-a-b",
        "en-u-ca-gregory-nu-latn-x-foo", "en-t-it", "fr-CA-t-en-us-h0-hybrid",
        "en-US-u-fw-mon-rg-gbzzzz",
        "zh-yue-HK", "zh-cmn-Hans-CN", "abcd", "x-private",
        "und-x-private", "UND-X-PRIVATE", "und-u-ca-gregory", "x-a-b-c",
        "en-u-ca-gregory-ca-buddhist", "en-u-nu-thai-NU-latn",
        "i-klingon", "i-default", "art-lojban", "zh-min-nan", "en-GB-oed",
        "sgn-BE-FR", "no-bok", "no-nyn", "zh-guoyu", "zh-hakka", "zh-xiang",
        "cel-gaulish", "i-ami", "i-enochian", "i-navajo", "zh-min",
        "he", "iw", "in", "id", "ji", "yi",
    };

    static final String[] ILL_FORMED = {
        "e", "en_US", "en-", "-en", "en--US", "abcdefghi", "en-US-u",
        "en-u-", "en-a", "en-x", "en-a-b", "123", "1234", "en-US-123456789",
        "en-US-x-", "x", "en-US-", "en US", "de-DE-a", "en-ÿ",
        "en-Latn-Latn", "en-US-US",
    };

    // {preferences header, available...}
    static final String[][] NEGOTIATE_HEADER = {
        {"de-AT,de;q=0.9,en;q=0.8", "en", "de"},
        {"fr-CH, fr;q=0.9, en;q=0.8, de;q=0.7, *;q=0.5", "de", "en-US"},
        {"en", "en-US", "en-GB"},
        {"da, en-gb;q=0.8, en;q=0.7", "en", "en-GB"},
        {"*", "fr", "de"},
        {"zh-Hant-TW", "zh-Hant", "zh"},
        {"en;q=0", "en"},
        {"ja, en;q=0.1", "fr"},
        {"de-CH-1996", "de-CH", "de"},
        {"en-US;q=0.5, fr;q=0.9", "en-US", "fr-FR"},
        {"sr-Latn", "sr-Cyrl-RS", "sr-Latn-RS"},
        {"EN-us", "en-US"},
        {"fr;q=0.2, de;q=0.8", "fr", "de"},
        {"fr, de", "de", "fr"},
        {"pt-BR, pt;q=0.9", "pt-PT", "pt"},
        {"pt-BR", "pt-PT", "es"},
    };

    // {preference list joined by '|', available...}; every range weight 1.0
    static final String[][] NEGOTIATE_LIST = {
        {"de-AT|en", "en", "de"},
        {"fr-CA|fr", "fr-FR", "fr"},
        {"it|es", "es-ES", "it-IT"},
        {"ja", "en"},
    };

    // POSIX locale name → the fields the brief maps it to (language, script,
    // region, variant, -u- cu value). Java canonicalises the result.
    static final String[][] POSIX = {
        // name, language, script, region, variant, cu
        {"de_DE.UTF-8@euro", "de", "", "DE", "", "eur"},
        {"de_DE.UTF-8", "de", "", "DE", "", ""},
        {"en_US", "en", "", "US", "", ""},
        {"en_US.ISO8859-1", "en", "", "US", "", ""},
        {"fr", "fr", "", "", "", ""},
        {"pt_BR.utf8", "pt", "", "BR", "", ""},
        {"sr_RS@latin", "sr", "Latn", "RS", "", ""},
        {"sr_RS.UTF-8@cyrillic", "sr", "Cyrl", "RS", "", ""},
        {"ca_ES.UTF-8@valencia", "ca", "", "ES", "valencia", ""},
        {"es_419.UTF-8", "es", "", "419", "", ""},
        {"zh_TW.Big5", "zh", "", "TW", "", ""},
        {"uz_UZ@cyrillic", "uz", "Cyrl", "UZ", "", ""},
        {"be_BY@latin", "be", "Latn", "BY", "", ""},
        {"nl_NL@euro", "nl", "", "NL", "", "eur"},
        {"de_AT@unknownmod", "de", "", "AT", "", ""},
        {"EN_us.utf-8", "en", "", "US", "", ""},
        {"C", "", "", "", "", ""},
        {"POSIX", "", "", "", "", ""},
        {"C.UTF-8", "", "", "", "", ""},
        {"en", "en", "", "", "", ""},
        {"iw_IL.UTF-8", "iw", "", "IL", "", ""},
    };

    // POSIX codesets (the part after '.' in a POSIX locale name) as glibc and
    // macOS spell them. Java's canonical charset name, lowercased, is the
    // encoding keyword's name (docs/BRIEF.md, Text encoding). Java rejects
    // the last group: their records say NIL (unknown-codeset). The glibc
    // short spellings Java rejects (iso885915, koi8r) are checked in tests/
    // against these records.
    static final String[] CODESETS = {
        "UTF-8", "utf-8", "utf8", "UTF8",
        "US-ASCII", "ASCII", "ANSI_X3.4-1968",
        "ISO8859-1", "ISO-8859-1", "8859_1", "ISO8859-2", "ISO8859-3", "ISO8859-4",
        "ISO8859-5", "ISO8859-6", "ISO8859-7", "ISO8859-8", "ISO8859-9",
        "ISO8859-13", "ISO8859-15", "ISO-8859-15", "8859_15",
        "eucJP", "EUC-JP", "euc-jp", "SJIS", "sjis", "Shift_JIS",
        "GB18030", "GB2312", "eucCN", "GBK", "Big5", "big5", "eucKR", "EUC-KR",
        "KOI8-R", "KOI8-U",
        "CP1250", "CP1251", "CP1252", "CP1253", "CP1254", "CP1255", "CP1256",
        "CP1257", "CP1258", "windows-1251", "CP866", "ibm866", "CP437", "ibm437",
        "TIS-620",
        // unknown to Java
        "ARMSCII-8", "GEORGIAN-PS", "PT154", "VISCII", "ISO8859-10", "ISO8859-11",
        "ISO8859-14", "ISO8859-16", "foo",
    };

    static StringBuilder out = new StringBuilder();

    static String q(String s) {
        if (s == null || s.isEmpty()) return "nil";
        StringBuilder b = new StringBuilder("\"");
        for (char c : s.toCharArray()) {
            if (c == '"' || c == '\\') b.append('\\');
            b.append(c);
        }
        return b.append('"').toString();
    }

    static String list(Collection<String> xs) {
        if (xs.isEmpty()) return "()";
        StringJoiner j = new StringJoiner(" ", "(", ")");
        for (String x : xs) j.add(q(x));
        return j.toString();
    }

    // Java's Locale, with variant subtags lowercased: the one deviation from
    // Java in canonical form (docs/BRIEF.md; RFC 5646 2.1.1, as ICU does).
    static Locale build(String tag) {
        // Tags are case-insensitive; Java is not quite ("UND" keeps a language
        // "und", "und" has none), so it gets the lowercased tag.
        Locale l = new Locale.Builder().setLanguageTag(tag.toLowerCase(Locale.ROOT)).build();
        if (l.getVariant().isEmpty()) return l;
        return new Locale.Builder().setLocale(l)
                .setVariant(l.getVariant().toLowerCase(Locale.ROOT)).build();
    }

    // Parent chain per the brief: drop extensions + private use, then
    // variants from the last, then region, then script, then language (root).
    static List<String> chain(Locale l) {
        List<String> r = new ArrayList<>();
        r.add(l.toLanguageTag());
        Locale.Builder b = new Locale.Builder().setLocale(l);
        if (!l.getExtensionKeys().isEmpty()) {
            b.clearExtensions();
            r.add(b.build().toLanguageTag());
        }
        List<String> vs = new ArrayList<>(l.getVariant().isEmpty()
                ? List.of() : Arrays.asList(l.getVariant().split("_")));
        while (!vs.isEmpty()) {
            vs.remove(vs.size() - 1);
            b.setVariant(String.join("_", vs));
            r.add(b.build().toLanguageTag());
        }
        if (!l.getCountry().isEmpty()) { b.setRegion(""); r.add(b.build().toLanguageTag()); }
        if (!l.getScript().isEmpty()) { b.setScript(""); r.add(b.build().toLanguageTag()); }
        if (!l.getLanguage().isEmpty()) { b.setLanguage(""); r.add(b.build().toLanguageTag()); }
        // a root locale with only extensions removed is already "und"
        List<String> dedup = new ArrayList<>();
        for (String t : r) if (dedup.isEmpty() || !dedup.get(dedup.size() - 1).equals(t)) dedup.add(t);
        return dedup;
    }

    // The root has no language: NIL in the brief, "" in Java.
    static void wellFormed(String tag) {
        Locale l = build(tag);
        List<String> variants = l.getVariant().isEmpty()
                ? List.of() : Arrays.asList(l.getVariant().split("_"));
        StringBuilder ext = new StringBuilder("(");
        for (Character c : new TreeSet<>(l.getExtensionKeys())) {
            if (c == 'x') continue;
            ext.append("(#\\").append(c).append(" . ").append(q(l.getExtension(c))).append(")");
        }
        ext.append(")");
        StringBuilder kw = new StringBuilder("(");
        for (String k : new TreeSet<>(l.getUnicodeLocaleKeys())) {
            kw.append("(").append(q(k)).append(" . \"").append(l.getUnicodeLocaleType(k)).append("\")");
        }
        kw.append(")");
        out.append("(:tag ").append(q(tag))
           .append("\n :canonical ").append(q(l.toLanguageTag()))
           .append("\n :language ").append(q(l.getLanguage().equals("und") ? "" : l.getLanguage()))
           .append(" :script ").append(q(l.getScript()))
           .append(" :region ").append(q(l.getCountry()))
           .append("\n :variants ").append(list(variants))
           .append("\n :extensions ").append(ext)
           .append("\n :private-use ").append(q(l.getExtension('x')))
           .append("\n :unicode-keywords ").append(kw)
           .append("\n :unicode-attributes ").append(list(new TreeSet<>(l.getUnicodeLocaleAttributes())))
           .append("\n :parents ").append(list(chain(l)))
           .append(")\n");
    }

    static void illFormed(String tag) {
        try {
            build(tag);
            throw new IllegalStateException("expected ill-formed: " + tag);
        } catch (IllformedLocaleException e) {
            out.append("(:malformed ").append(q(tag))
               .append(" :position ").append(e.getErrorIndex()).append(")\n");
        }
    }

    static String negotiate(List<Locale.LanguageRange> ranges, List<String> available) {
        String hit = Locale.lookupTag(ranges, available);
        if (hit == null) {
            List<String> f = Locale.filterTags(ranges, available);
            hit = f.isEmpty() ? null : f.get(0);
        }
        return hit == null ? null : build(hit).toLanguageTag();
    }

    public static void main(String[] args) {
        out.append(";;;; Generated by tests/fixtures/GenerateLocaleFixtures.java with ")
           .append(System.getProperty("java.vendor")).append(" ")
           .append(System.getProperty("java.version")).append(". Do not edit.\n");
        out.append(";;; Well-formed tags: canonical form, readers, parent chain.\n");
        for (String t : WELL_FORMED) wellFormed(t);
        out.append(";;; Ill-formed tags: 0-based index of the first bad subtag.\n");
        for (String t : ILL_FORMED) illFormed(t);
        out.append(";;; Negotiation: RFC 4647 Lookup, then basic filtering (first hit).\n");
        for (String[] c : NEGOTIATE_HEADER) {
            List<String> av = Arrays.asList(c).subList(1, c.length);
            out.append("(:negotiate ").append(q(c[0])).append(" :available ").append(list(av))
               .append(" :result ").append(q(negotiate(Locale.LanguageRange.parse(c[0]), av))).append(")\n");
        }
        for (String[] c : NEGOTIATE_LIST) {
            List<String> av = Arrays.asList(c).subList(1, c.length);
            List<String> prefs = Arrays.asList(c[0].split("\\|"));
            List<Locale.LanguageRange> ranges = new ArrayList<>();
            for (String p : prefs) ranges.add(new Locale.LanguageRange(p));
            out.append("(:negotiate-list ").append(list(prefs)).append(" :available ").append(list(av))
               .append(" :result ").append(q(negotiate(ranges, av))).append(")\n");
        }
        out.append(";;; POSIX locale names (mapping in docs/BRIEF.md, canonical form by Java).\n");
        for (String[] p : POSIX) {
            Locale.Builder b = new Locale.Builder();
            b.setLanguage(p[1]).setScript(p[2]).setRegion(p[3]).setVariant(p[4]);
            if (!p[5].isEmpty()) b.setUnicodeLocaleKeyword("cu", p[5]);
            out.append("(:posix ").append(q(p[0])).append(" :canonical ")
               .append(q(b.build().toLanguageTag())).append(")\n");
        }
        out.append(";;; POSIX codesets: java.nio.charset.Charset.forName(codeset).name(), lowercased.\n");
        for (String c : CODESETS) {
            String name;
            try {
                name = java.nio.charset.Charset.forName(c).name().toLowerCase(Locale.ROOT);
            } catch (IllegalArgumentException e) { // unsupported or illegal name
                name = null;
            }
            out.append("(:codeset ").append(q(c)).append(" :encoding ").append(q(name)).append(")\n");
        }
        System.out.print(out);
    }
}
