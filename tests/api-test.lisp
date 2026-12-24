(in-package #:locale-protocol/tests)

;;;; Designators, equality, make-locale, printing, restarts, POSIX names and
;;;; negotiation (docs/BRIEF.md).

(deftest locale-designator
  (let ((l (parse-locale "de-AT")))
    (ok (eq l (locale l)))
    (ok (localep (locale "de-at")))
    (ok (string= "de-AT" (locale-tag (locale "de-at"))))
    (ok (not (localep "de-AT")))
    (ok (signals (locale nil) 'type-error))
    (ok (signals (locale 42) 'type-error))
    (ok (signals (locale :de) 'type-error))
    (ok (signals (locale "en_US") 'malformed-locale-tag))
    (let ((c (condition-of (lambda () (locale nil)))))
      (ok (and (typep c 'type-error)
               (equal '(or locale string) (type-error-expected-type c)))))))

(deftest locale-equality
  (ok (locale= "de-at" "de-AT"))
  (ok (locale= (parse-locale "zh-hant-tw") "ZH-HANT-TW"))
  (ok (locale= "iw" "he"))
  (ok (not (locale= "de" "de-AT")))
  (ok (not (locale= "en-US" "en-US-u-ca-gregory")))
  (ok (not (locale= (locale-with-parameters "de" :x 1) "de")))
  (ok (locale= (locale-with-parameters "de" :x 1) (locale-with-parameters "DE" :x 1)))
  (ok (locale= (locale-with-parameters "de" :x "a") (locale-with-parameters "de" :x "a")))
  (ok (not (locale= (locale-with-parameters "de" :x 1) (locale-with-parameters "de" :x 2)))))

(deftest make-locale-parts
  (ok (string= "und" (locale-tag (make-locale))))
  (ok (locale-root-p (make-locale)))
  (ok (string= "zh-Hant-TW"
               (locale-tag (make-locale :language "zh" :script "hant" :region "tw"))))
  (ok (locale= (parse-locale "ja-JP-u-ca-japanese-x-twain")
               (make-locale :language "ja" :region "JP"
                            :extensions '((#\u . "ca-japanese"))
                            :private-use "twain")))
  (ok (locale= (parse-locale "sl-rozaj-biske")
               (make-locale :language "sl" :variants '("rozaj" "BISKE"))))
  (ok (signals (make-locale :language "e") 'malformed-locale-tag))
  (ok (signals (make-locale :language "en" :region "USA") 'malformed-locale-tag)))

(deftest printing
  (let ((l (parse-locale "de-at")))
    (ok (string= "de-AT" (princ-to-string l)))
    (ok (string= "#<LOCALE de-AT>" (prin1-to-string l)))
    (let ((*package* (find-package '#:keyword)))
      (ok (string= "#<LOCALE de-AT>" (prin1-to-string l))))
    (ok (string= "#<LOCALE de :X 1>"
                 (prin1-to-string (locale-with-parameters "de" :x 1))))
    (ok (string= "de" (princ-to-string (locale-with-parameters "de" :x 1))))
    (ok (signals (let ((*print-readably* t)) (prin1 l (make-broadcast-stream)))
                 'print-not-readable))))

(deftest load-form
  (dolist (l (list (parse-locale "ja-JP-u-ca-japanese")
                   (root-locale)
                   (locale-with-parameters "de" :x 1)))
    (multiple-value-bind (create init) (make-load-form l)
      (ok (null init))
      (ok (locale= l (eval create))))))

(deftest use-value-on-malformed-tags
  (flet ((with-use-value (value thunk)
           (let ((restart-seen nil))
             (values
              (handler-bind ((malformed-locale-tag
                               (lambda (c)
                                 (setf restart-seen (and (find-restart 'use-value c) t))
                                 (use-value value c))))
                (funcall thunk))
              restart-seen))))
    (multiple-value-bind (l seen) (with-use-value "en" (lambda () (parse-locale "en_US")))
      (ok seen)
      (ok (and (localep l) (locale= "en" l))))
    (multiple-value-bind (l seen) (with-use-value "fr" (lambda () (locale "x")))
      (ok seen)
      (ok (and (localep l) (locale= "fr" l))))
    (let ((fallback (parse-locale "pt")))
      (ok (eq fallback (with-use-value fallback (lambda () (parse-locale ""))))))
    (multiple-value-bind (l seen) (with-use-value "de" (lambda () (parse-posix-locale "de-DE")))
      (ok seen)
      (ok (and (localep l) (locale= "de" l))))))

(deftest posix-names
  (dolist (r (records :posix))
    (let ((input (getf r :posix)))
      (testing input
        (ok (string= (getf r :canonical) (locale-tag (parse-posix-locale input))))))))

(deftest-parametrize malformed-posix-names
    ((input)
     ("")
     ("en-US")
     ("de_DE_X")
     ("e_DE")
     ("de_DEUT")
     ("_DE")
     ("de_DE.")
     ("de_DE@"))
  (let ((c (condition-of (lambda () (parse-posix-locale input)))))
    (ok (typep c 'malformed-locale-tag))
    (ok (and (typep c 'malformed-locale-tag)
             (equal input (malformed-locale-tag-string c))))))

(deftest negotiate-header
  (dolist (r (records :negotiate))
    (let ((header (getf r :negotiate)))
      (testing header
        (ok (equal (getf r :result)
                   (tag-of (negotiate-locale header (getf r :available)))))))))

(deftest negotiate-list
  (dolist (r (records :negotiate-list))
    (let ((prefs (getf r :negotiate-list)))
      (testing (format nil "~S" prefs)
        (ok (equal (getf r :result)
                   (tag-of (negotiate-locale prefs (getf r :available)))))
        (ok (equal (getf r :result)
                   (tag-of (negotiate-locale (mapcar #'parse-locale prefs)
                                             (getf r :available)))))))))

(deftest negotiate-details
  (let ((de (parse-locale "de")))
    ;; the matching AVAILABLE element itself when it is a locale
    (ok (eq de (negotiate-locale "de-AT" (list "en" de))))
    ;; DEFAULT when nothing matches, as a locale
    (ok (string= "en" (tag-of (negotiate-locale "ja" '("fr") :default "en"))))
    (ok (eq de (negotiate-locale "ja" '("fr") :default de)))
    (ok (null (negotiate-locale "ja" '("fr"))))
    (ok (null (negotiate-locale "" '("fr"))))
    (ok (null (negotiate-locale "de" '())))
    ;; lenient header: ill-formed ranges and weights drop that entry
    (ok (string= "de" (tag-of (negotiate-locale "en_US, fr;q=abc, de;q=0.5" '("en" "fr" "de")))))
    (ok (string= "de" (tag-of (negotiate-locale "fr;q=2, de" '("fr" "de")))))
    ;; available entries are designators and must be well-formed
    (ok (signals (negotiate-locale "de" '("de_DE")) 'malformed-locale-tag))))
