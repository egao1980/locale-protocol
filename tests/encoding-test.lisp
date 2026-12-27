(in-package #:locale-protocol/tests)

;;;; Text encoding and line end as standard locale parameters (docs/BRIEF.md,
;;;; Text encoding and line end; locale-protocol#2). Expected encodings come
;;;; from java.nio.charset.Charset (fixture :codeset records); the OS cases
;;;; agree with JDK 27 native.encoding and CPython 3.15 locale.getencoding()
;;;; where the brief says so. RESOLVE is defined in parameter-test.lisp.

(defun encoding-keyword (name)
  "The encoding keyword for NAME, a lowercased Java charset name."
  (intern (string-upcase name) '#:keyword))

(defun env-locale (environment &rest keys &key (os :locale-protocol-test-none) category)
  "OS-LOCALE for ENVIRONMENT on OS (no platform methods), CATEGORY if given."
  (declare (ignore category))
  (apply #'os-locale :environment environment :os os keys))

(defun env-encoding (environment &rest keys)
  "RESOLVE of :ENCODING for ENV-LOCALE."
  (resolve :encoding (apply #'env-locale environment keys)))

;;; A test OS whose line end is CRLF (PLATFORM-LINE-END is extensible).
(defmethod platform-line-end ((os (eql :locale-protocol-test-crlf)))
  :crlf)

(defun host-line-end ()
  (platform-line-end (uiop:operating-system)))

;;; Standard parameters: registered by locale-protocol itself.

(deftest standard-parameters
  (ok (equal '(:utf-8 :default) (resolve :encoding "de-DE")))
  (ok (equal '(:utf-8 :default) (resolve :encoding (root-locale))))
  ;; line end: the root's LOCALE-DEFAULT answers the running platform's
  (ok (equal (list (host-line-end) "und") (resolve :line-end "de-DE")))
  (ok (equal (list (host-line-end) "und") (resolve :line-end (root-locale))))
  ;; BCP 47 has no encoding: no tag form, private use and -u- included
  (ok (equal '(:utf-8 :default) (resolve :encoding "de-DE-x-iso8859-1")))
  (ok (equal '(:utf-8 :default) (resolve :encoding "ja-JP-u-ca-japanese"))))

;;; CODESET-ENCODING

(deftest codeset-encoding-java
  (let ((records (records :codeset)))
    (ok (< 50 (length records)))
    (dolist (r records)
      (let ((codeset (getf r :codeset))
            (expected (getf r :encoding)))
        (testing codeset
          (if expected
              (ok (eq (encoding-keyword expected) (codeset-encoding codeset)))
              (ok (signals (codeset-encoding codeset) 'unknown-codeset))))))))

;;; glibc spellings (locale -a: de_DE.iso885915, en_US.utf8) Java does not
;;; accept: glibc's codeset normalisation, then the same encoding.
(deftest-parametrize codeset-glibc-spellings
    ((short long)
     ("utf8" "UTF-8")
     ("Utf-8" "UTF-8")
     ("iso88591" "ISO8859-1")
     ("iso88592" "ISO8859-2")
     ("iso885915" "ISO8859-15")
     ("ISO_8859-15" "ISO8859-15")
     ("88591" "8859_1")
     ("eucjp" "eucJP")
     ("euccn" "eucCN")
     ("euckr" "eucKR")
     ("koi8r" "KOI8-R")
     ("koi8u" "KOI8-U")
     ("tis620" "TIS-620")
     ("gb18030" "GB18030")
     ("big5" "Big5")
     ("cp1251" "CP1251")
     ("ansix341968" "US-ASCII"))
  (ok (keywordp (codeset-encoding short)))
  (ok (eq (codeset-encoding long) (codeset-encoding short))))

(deftest unknown-codesets
  ;; Java knows these, encoding-protocol has no such charset: not in the table
  (dolist (codeset '("eucTW" "BIG5-HKSCS" "CP949" ""))
    (ok (signals (codeset-encoding codeset) 'unknown-codeset)))
  (let ((c (condition-of (lambda () (codeset-encoding "ARMSCII-8")))))
    (ok (typep c 'unknown-codeset))
    (ok (typep c 'locale-error))
    (ok (and (typep c 'unknown-codeset) (equal "ARMSCII-8" (unknown-codeset-name c))))
    (ok (and c (search "ARMSCII-8" (princ-to-string c)))))
  ;; use-value: that value; continue: NIL
  (ok (eq :iso-8859-1
          (handler-bind ((unknown-codeset (lambda (c) (use-value :iso-8859-1 c))))
            (codeset-encoding "ARMSCII-8"))))
  (ok (null (handler-bind ((unknown-codeset #'continue))
              (codeset-encoding "ARMSCII-8"))))
  (ok (signals (codeset-encoding :utf-8) 'type-error))
  (ok (signals (codeset-encoding nil) 'type-error)))

;;; POSIX names: the codeset becomes the :ENCODING override.

(deftest posix-codeset-becomes-the-encoding
  (dolist (r (records :posix))
    (let* ((input (getf r :posix))
           (l (parse-posix-locale input))
           (dot (position #\. input))
           (codeset (and dot (subseq input (1+ dot) (position #\@ input)))))
      (testing input
        (ok (string= (getf r :canonical) (locale-tag l)))
        (if codeset
            (ok (equal (list (codeset-encoding codeset) :override) (resolve :encoding l)))
            (ok (equal '(:utf-8 :default) (resolve :encoding l))))
        ;; a POSIX name has no line end
        (ok (null (getf (locale-parameters l) :line-end)))))))

(deftest-parametrize bare-codeset-spellings
    ;; #8: letters, digits, - and _, a letter or digit at both ends
    ((name encoding)
     ("UTF-8" :utf-8)
     ("utf8" :utf-8)
     ("UTF_8" :utf-8)
     ("8859_1" :iso-8859-1)
     (".UTF-8" nil)
     ("UTF-8." nil)
     ("8859.1" nil)
     (" utf8 " nil)
     ("-UTF-8" nil)
     ("UTF-8_" nil)
     ("UTF 8" nil))
  (cond (encoding
         (let ((l (parse-posix-locale name)))
           (ok (locale-root-p l))
           (ok (equal (list :encoding encoding) (locale-parameters l)))))
        (t (ok (signals (parse-posix-locale name) 'malformed-locale-tag))
           (ok (eq (root-locale)
                   (handler-bind ((malformed-locale-tag (lambda (c) (use-value (root-locale) c))))
                     (parse-posix-locale name)))
               "use-value"))))

(deftest posix-encoding-details
  (let ((l (parse-posix-locale "ja_JP.eucJP")))
    (ok (string= "ja-JP" (locale-tag l)))
    (ok (equal '(:encoding :euc-jp) (locale-parameters l)))
    (ok (string= "#<LOCALE ja-JP :ENCODING :EUC-JP>" (prin1-to-string l)))
    (ok (string= "ja-JP" (princ-to-string l)))
    (ok (locale= l (locale-with-parameters "ja-JP" :encoding :euc-jp)))
    (ok (not (locale= l "ja-JP"))))
  ;; C / POSIX: the root; a codeset is still the encoding
  (ok (null (locale-parameters (parse-posix-locale "C"))))
  (ok (null (locale-parameters (parse-posix-locale "POSIX"))))
  (ok (locale-root-p (parse-posix-locale "C.UTF-8")))
  (ok (equal '(:encoding :utf-8) (locale-parameters (parse-posix-locale "C.UTF-8"))))
  ;; @euro sets the currency, never the encoding
  (ok (null (locale-parameters (parse-posix-locale "de_DE@euro"))))
  (let ((l (parse-posix-locale "de_DE.ISO8859-15@euro")))
    (ok (string= "de-DE-u-cu-eur" (locale-tag l)))
    (ok (equal '(:encoding :iso-8859-15) (locale-parameters l))))
  ;; a known codeset by itself (macOS LC_CTYPE=UTF-8): the root with it
  (let ((l (parse-posix-locale "UTF-8")))
    (ok (locale-root-p l))
    (ok (equal '(:encoding :utf-8) (locale-parameters l))))
  (ok (equal '(:encoding :utf-8) (locale-parameters (parse-posix-locale "utf8"))))
  ;; the grammar first: a 2-3 letter name is a language
  (ok (string= "gbk" (locale-tag (parse-posix-locale "gbk"))))
  (ok (null (locale-parameters (parse-posix-locale "gbk"))))
  ;; neither a name nor a known codeset
  (ok (signals (parse-posix-locale "ARMSCII-8") 'malformed-locale-tag)))

(deftest posix-unknown-codeset
  (ok (signals (parse-posix-locale "hy_AM.ARMSCII-8") 'unknown-codeset))
  (let ((c (condition-of (lambda () (parse-posix-locale "hy_AM.ARMSCII-8")))))
    (ok (and (typep c 'unknown-codeset) (equal "ARMSCII-8" (unknown-codeset-name c)))))
  ;; malformed is checked first
  (ok (signals (parse-posix-locale "hy-AM.ARMSCII-8") 'malformed-locale-tag))
  ;; continue: the locale without an encoding
  (let ((l (handler-bind ((unknown-codeset #'continue))
             (parse-posix-locale "hy_AM.ARMSCII-8"))))
    (ok (string= "hy-AM" (locale-tag l)))
    (ok (null (locale-parameters l))))
  ;; use-value: that encoding
  (let ((l (handler-bind ((unknown-codeset (lambda (c) (use-value :armscii-8 c))))
             (parse-posix-locale "hy_AM.ARMSCII-8"))))
    (ok (string= "hy-AM" (locale-tag l)))
    (ok (equal '(:encoding :armscii-8) (locale-parameters l)))))

;;; OS-LOCALE: the encoding follows LC_ALL > LC_CTYPE > LANG, whatever the
;;; category. Each case: JDK 27 native.encoding and CPython 3.15
;;; locale.getencoding() name the same charset on macOS, unless noted.

(deftest os-locale-encoding-precedence
  (ok (equal '(:utf-8 :override) (env-encoding '(("LANG" . "de_DE.UTF-8")))))
  (ok (equal '(:euc-jp :override)
             (env-encoding '(("LANG" . "de_DE.UTF-8") ("LC_CTYPE" . "ja_JP.eucJP")))))
  (ok (equal '(:koi8-r :override)
             (env-encoding '(("LC_ALL" . "ru_RU.KOI8-R") ("LC_CTYPE" . "ja_JP.eucJP")
                             ("LANG" . "de_DE.UTF-8")))))
  ;; empty = unset
  (ok (equal '(:shift_jis :override)
             (env-encoding '(("LC_CTYPE" . "") ("LANG" . "ja_JP.SJIS")))))
  ;; the tag follows the category, the encoding LC_CTYPE
  (let ((l (env-locale '(("LANG" . "de_DE.UTF-8") ("LC_CTYPE" . "ja_JP.eucJP"))
                       :category :messages)))
    (ok (string= "de-DE" (locale-tag l)))
    (ok (eq :euc-jp (locale-parameter :encoding l))))
  (let ((l (env-locale '(("LANG" . "de_DE.UTF-8") ("LC_TIME" . "ru_RU.KOI8-R"))
                       :category :time)))
    (ok (string= "ru-RU" (locale-tag l)))
    (ok (eq :utf-8 (locale-parameter :encoding l))))
  ;; macOS Terminal: LC_CTYPE=UTF-8, no LANG
  (ok (equal '(:utf-8 :override) (env-encoding '(("LC_CTYPE" . "UTF-8")))))
  (ok (locale-root-p (env-locale '(("LC_CTYPE" . "UTF-8")))))
  (ok (equal '(:utf-8 :override) (env-encoding '(("LANG" . "C.UTF-8")))))
  ;; no codeset, C, POSIX, nothing set: the default. Java native.encoding
  ;; says US-ASCII for C and ISO8859-1 for de_DE (locale data); Java's
  ;; default charset and Python's UTF-8 mode say UTF-8 (brief).
  (ok (equal '(:utf-8 :default) (env-encoding '(("LANG" . "de_DE")))))
  (ok (equal '(:utf-8 :default)
             (env-encoding '(("LC_ALL" . "C") ("LANG" . "ja_JP.eucJP")))))
  (ok (equal '(:utf-8 :default) (env-encoding '(("LANG" . "POSIX")))))
  (ok (equal '(:utf-8 :default) (env-encoding '())))
  ;; @euro: the currency only
  (ok (equal '(:utf-8 :default) (env-encoding '(("LANG" . "fr_FR@euro"))))))

(deftest os-locale-encoding-skips-malformed
  (let ((env '(("LC_CTYPE" . "en-US") ("LANG" . "ja_JP.eucJP"))))
    ;; another category: the malformed LC_CTYPE adds nothing, signals nothing
    (ok (equal '(:euc-jp :override) (env-encoding env :category :messages)))
    ;; :ctype: the tag signals as before; continue skips it for both
    (ok (signals (env-locale env :category :ctype) 'malformed-locale-tag))
    (let ((l (handler-bind ((malformed-locale-tag #'continue))
               (env-locale env :category :ctype))))
      (ok (string= "ja-JP" (locale-tag l)))
      (ok (eq :euc-jp (locale-parameter :encoding l))))))

(deftest os-locale-malformed-bare-codeset
  ;; #8
  (let ((env '(("LC_ALL" . ".UTF-8") ("LANG" . "ja_JP.eucJP"))))
    (ok (signals (env-locale env) 'malformed-locale-tag))
    (let ((l (handler-bind ((malformed-locale-tag #'continue)) (env-locale env))))
      (ok (string= "ja-JP" (locale-tag l)))
      (ok (eq :euc-jp (locale-parameter :encoding l))))))

(deftest os-locale-unknown-codeset
  (let ((env '(("LANG" . "hy_AM.ARMSCII-8"))))
    (ok (signals (env-locale env) 'unknown-codeset))
    (let ((l (handler-bind ((unknown-codeset #'continue)) (env-locale env))))
      (ok (string= "hy-AM" (locale-tag l)))
      (ok (equal '(:utf-8 :default) (resolve :encoding l))))
    (let ((l (handler-bind ((unknown-codeset (lambda (c) (use-value :iso-8859-1 c))))
               (env-locale env))))
      (ok (string= "hy-AM" (locale-tag l)))
      (ok (equal '(:iso-8859-1 :override) (resolve :encoding l))))
    ;; once, from the encoding sources, though the tag reads the same variable
    (let ((n 0))
      (handler-bind ((unknown-codeset (lambda (c) (incf n) (continue c))))
        (env-locale env))
      (ok (= 1 n))))
  ;; the tag never fails for its codeset: LC_TIME is not an encoding source
  (let ((l (env-locale '(("LANG" . "de_DE.UTF-8") ("LC_TIME" . "hy_AM.ARMSCII-8"))
                       :category :time)))
    (ok (string= "hy-AM" (locale-tag l)))
    (ok (eq :utf-8 (locale-parameter :encoding l)))))

;;; Line end: from the platform, through PLATFORM-LINE-END and the OS seam.

(deftest platform-line-end-methods
  (ok (eq :crlf (platform-line-end :win)))
  (dolist (os '(:macosx :linux :freebsd :cygwin :locale-protocol-test-none))
    (ok (eq :lf (platform-line-end os))))
  (ok (eq :crlf (platform-line-end :locale-protocol-test-crlf))))

(deftest os-locale-line-end
  (let ((env '(("LANG" . "de_DE.UTF-8"))))
    (ok (equal '(:crlf :override) (resolve :line-end (env-locale env :os :win))))
    (ok (equal '(:lf :override) (resolve :line-end (env-locale env :os :linux))))
    (ok (string= "#<LOCALE de-DE :ENCODING :UTF-8 :LINE-END :CRLF>"
                 (prin1-to-string (env-locale env :os :win)))))
  (ok (equal '(:crlf :override)
             (resolve :line-end (env-locale '() :os :locale-protocol-test-crlf))))
  ;; every result carries it, the root from C included
  (ok (equal '(:lf :override) (resolve :line-end (env-locale '(("LANG" . "C")) :os :macosx))))
  (ok (string= "#<LOCALE de-DE :LINE-END :LF>"
               (prin1-to-string (env-locale '(("LANG" . "de_DE")) :os :linux))))
  (ok (locale= (env-locale '(("LANG" . "ja_JP.eucJP")) :os :linux)
               (locale-with-parameters "ja-JP" :encoding :euc-jp :line-end :lf)))
  (ok (not (locale= (env-locale '(("LANG" . "ja_JP.eucJP")) :os :linux) "ja-JP")))
  ;; a USE-VALUE locale keeps its own overrides on top of the OS ones
  (let ((l (handler-bind ((malformed-locale-tag
                            (lambda (c)
                              (use-value (locale-with-parameters "pt" :line-end :crlf
                                                                     :encoding :iso-8859-1)
                                         c))))
             (env-locale '(("LANG" . "bad-")) :os :linux))))
    (ok (string= "pt" (locale-tag l)))
    (ok (equal '(:crlf :override) (resolve :line-end l)))
    (ok (equal '(:iso-8859-1 :override) (resolve :encoding l)))))

(deftest current-locale-carries-the-os-parameters
  (let ((*locale* nil))
    (ok (equal (list (host-line-end) :override) (resolve :line-end (current-locale))))
    (ok (member (nth-value 1 (locale-parameter :encoding)) '(:override :default)))))

;;; Explicit: parameters only, through the existing mechanism.

(deftest explicit-overrides
  (let ((l (locale-with-parameters "ja-JP" :encoding :shift_jis :line-end :crlf)))
    (ok (equal '(:shift_jis :override) (resolve :encoding l)))
    (ok (equal '(:crlf :override) (resolve :line-end l)))
    (ok (string= "#<LOCALE ja-JP :ENCODING :SHIFT_JIS :LINE-END :CRLF>" (prin1-to-string l))))
  ;; an explicit value beats the OS one
  (let ((l (locale-with-parameters (env-locale '(("LANG" . "ja_JP.eucJP")) :os :linux)
                                   :encoding :utf-8)))
    (ok (equal '(:utf-8 :override) (resolve :encoding l)))
    (ok (equal '(:lf :override) (resolve :line-end l))))
  (with-locale "de-DE"
    (with-locale-parameters (:encoding :iso-8859-15 :line-end :crlf)
      (ok (eq :iso-8859-15 (locale-parameter :encoding)))
      (ok (eq :crlf (locale-parameter :line-end)))
      ;; a nested WITH-LOCALE drops them (cl-stack#1083, answer 2)
      (with-locale "fr-FR"
        (ok (eq :utf-8 (locale-parameter :encoding)))))
    (ok (eq :utf-8 (locale-parameter :encoding))))
  ;; values are not checked here: consumers do
  (ok (eq :no-such-encoding
          (locale-parameter :encoding
                            (locale-with-parameters "en" :encoding :no-such-encoding)))))
