(in-package #:locale-protocol/tests)

;;;; BCP 47 parsing, canonical form, readers and parent chain against the
;;;; java.util.Locale fixtures, plus the three differences from Java that
;;;; docs/BRIEF.md locks (lowercase variants are in the fixtures; repeated
;;;; variants / singletons and the empty string are here).

(deftest canonical-form
  (dolist (r (records :tag))
    (let ((input (getf r :tag)))
      (testing input
        (let ((l (parse-locale input)))
          (ok (localep l))
          (ok (string= (getf r :canonical) (locale-tag l)))
          ;; canonical form is a fixed point
          (ok (string= (getf r :canonical)
                       (locale-tag (parse-locale (getf r :canonical))))))))))

(deftest readers
  (dolist (r (records :tag))
    (let ((input (getf r :tag)))
      (testing input
        (let ((l (parse-locale input)))
          (ok (equal (getf r :language) (locale-language l)))
          (ok (equal (getf r :script) (locale-script l)))
          (ok (equal (getf r :region) (locale-region l)))
          (ok (equal (getf r :variants) (locale-variants l)))
          (ok (equal (getf r :extensions) (locale-extensions l)))
          (ok (equal (getf r :private-use) (locale-private-use l)))
          (ok (equal (getf r :unicode-keywords) (locale-unicode-keywords l)))
          (ok (equal (getf r :unicode-attributes) (locale-unicode-attributes l)))
          (ok (null (locale-parameters l))))))))

(deftest single-extension-and-keyword-readers
  (dolist (r (records :tag))
    (let ((input (getf r :tag)))
      (testing input
        (let ((l (parse-locale input)))
          (loop for (char . subtags) in (getf r :extensions)
                do (ok (equal subtags (locale-extension l char)))
                   (ok (equal subtags (locale-extension l (char-upcase char)))))
          (ok (equal (getf r :private-use) (locale-extension l #\x)))
          (ok (null (locale-extension l #\q)))
          (loop for (key . type) in (getf r :unicode-keywords)
                do (ok (equal type (locale-unicode-keyword l key)))
                   (ok (equal type (locale-unicode-keyword l (string-upcase key)))))
          (ok (null (locale-unicode-keyword l "zz"))))))))

(deftest readers-take-designators
  (dolist (r (records :tag))
    (let ((input (getf r :tag)))
      (testing input
        (ok (string= (getf r :canonical) (locale-tag input)))
        (ok (equal (getf r :language) (locale-language input)))
        (ok (equal (getf r :region) (locale-region input)))
        (ok (equal (getf r :variants) (locale-variants input)))))))

(deftest parent-chain
  (dolist (r (records :tag))
    (let ((input (getf r :tag))
          (chain (getf r :parents)))
      (testing input
        (let ((l (parse-locale input)))
          (ok (equal chain (mapcar #'locale-tag (locale-parents l))))
          (ok (every #'localep (locale-parents l)))
          (ok (equal (second chain) (tag-of (locale-parent l))))
          (ok (locale-root-p (car (last (locale-parents l)))))
          (ok (equal chain (mapcar #'locale-tag (locale-parents input)))))))))

(deftest root-has-no-parent
  (ok (null (locale-parent (root-locale))))
  (ok (null (locale-parent "und")))
  (ok (equal '("und") (mapcar #'locale-tag (locale-parents "und"))))
  (ok (eq (root-locale) (root-locale)))
  (ok (string= "und" (locale-tag (root-locale))))
  (ok (null (locale-language (root-locale))))
  (ok (locale-root-p (root-locale)))
  (ok (locale-root-p "und"))
  (ok (locale-root-p "UND"))
  (ok (not (locale-root-p "en")))
  (ok (not (locale-root-p "und-US"))))

(deftest malformed-tags
  (dolist (r (records :malformed))
    (let ((input (getf r :malformed)))
      (testing input
        (ok (signals (parse-locale input) 'malformed-locale-tag))
        (let ((c (condition-of (lambda () (parse-locale input)))))
          (ok (typep c 'malformed-locale-tag))
          (ok (typep c 'locale-error))
          (ok (and (typep c 'malformed-locale-tag)
                   (equal input (malformed-locale-tag-string c))))
          (ok (and (typep c 'malformed-locale-tag)
                   (eql (getf r :position) (malformed-locale-tag-position c)))))))))

(deftest-parametrize differences-from-java
    ((input position)
     ("" 0)
     ("de-DE-1996-1996" 11)
     ("sl-rozaj-ROZAJ" 9)
     ("en-a-bbb-a-ccc" 9)
     ("en-a-bbb-A-ccc" 9))
  (let ((c (condition-of (lambda () (parse-locale input)))))
    (ok (typep c 'malformed-locale-tag))
    (ok (and (typep c 'malformed-locale-tag)
             (equal input (malformed-locale-tag-string c))))
    (ok (and (typep c 'malformed-locale-tag)
             (eql position (malformed-locale-tag-position c))))))

(deftest parse-locale-wants-a-string
  (ok (signals (parse-locale :en) 'type-error))
  (ok (signals (parse-locale nil) 'type-error))
  (ok (signals (parse-locale 42) 'type-error)))

(deftest make-locale-rebuilds-every-fixture
  (dolist (r (records :tag))
    (let ((input (getf r :tag)))
      (testing input
        (ok (locale= (parse-locale input)
                     (make-locale :language (getf r :language)
                                  :script (getf r :script)
                                  :region (getf r :region)
                                  :variants (getf r :variants)
                                  :extensions (getf r :extensions)
                                  :private-use (getf r :private-use))))))))
