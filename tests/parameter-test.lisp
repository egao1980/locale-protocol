(in-package #:locale-protocol/tests)

;;;; Locale parameters (docs/BRIEF.md, Parameters) with a toy consumer: the
;;;; names and the data below belong to this test file, as l10n's would
;;;; belong to l10n-protocol.

(defun ensure-toy-parameters ()
  (define-locale-parameter :toy-week-start
    :unicode-key "fw"
    :parse (lambda (type) (intern (string-upcase type) '#:keyword))
    :documentation "First day of the week, a keyword.")
  (define-locale-parameter :toy-calendar
    :unicode-key "ca"
    :default :gregorian)
  (define-locale-parameter :toy-no-default))

;;; Data: en-US starts on Sunday, de and the root on Monday, nothing else.
(defmethod locale-default ((key (eql :toy-week-start)) locale)
  (let ((tag (locale-tag locale)))
    (cond ((string= tag "en-US") (values :sun t))
          ((string= tag "de") (values :mon t))
          ((string= tag "und") (values :mon t))
          (t (values nil nil)))))

(defun resolve (key locale)
  "LOCALE-PARAMETER's two values as a list, a locale source as its tag."
  (multiple-value-bind (value source) (locale-parameter key locale)
    (list value (if (localep source) (locale-tag source) source))))

(deftest define-locale-parameter-returns-the-name
  (ok (eq :toy-redefined (define-locale-parameter :toy-redefined :default 1)))
  (ok (eql 1 (locale-parameter :toy-redefined "en")))
  (define-locale-parameter :toy-redefined :default 2)
  (ok (eql 2 (locale-parameter :toy-redefined "en"))))

(deftest default-method-answers-nothing
  (ensure-toy-parameters)
  (ok (equal '(nil nil)
             (multiple-value-list (locale-default :toy-no-default (parse-locale "en"))))))

(deftest-parametrize parent-chain-lookup
    ((tag value source)
     ("en-US" :sun "en-US")
     ("de" :mon "de")
     ("de-AT" :mon "de")
     ("de-CH-1901" :mon "de")
     ("fr" :mon "und")
     ("en-GB" :mon "und")
     ("und" :mon "und"))
  (ensure-toy-parameters)
  (ok (equal (list value source) (resolve :toy-week-start tag))))

(deftest unicode-extension
  (ensure-toy-parameters)
  (ok (equal '(:sun :extension) (resolve :toy-week-start "de-AT-u-fw-sun")))
  (ok (equal '(:sat :extension) (resolve :toy-week-start "en-US-u-fw-SAT")))
  (ok (equal '("japanese" :extension) (resolve :toy-calendar "ja-JP-u-ca-japanese")))
  ;; parents drop the extension
  (ok (equal '(:mon "de") (resolve :toy-week-start (locale-parent "de-AT-u-fw-sun")))))

(deftest registered-default
  (ensure-toy-parameters)
  (ok (equal '(:gregorian :default) (resolve :toy-calendar "ja-JP")))
  (ok (equal '(:gregorian :default) (resolve :toy-calendar (root-locale)))))

(deftest overrides-on-the-locale
  (ensure-toy-parameters)
  (let ((l (locale-with-parameters "de-AT-u-fw-sun" :toy-week-start :sat)))
    (ok (localep l))
    (ok (string= "de-AT-u-fw-sun" (locale-tag l)))
    (ok (eq :sat (getf (locale-parameters l) :toy-week-start)))
    (ok (equal '(:sat :override) (resolve :toy-week-start l)))
    ;; parents carry no overrides
    (ok (null (locale-parameters (locale-parent l))))
    (ok (equal '(:mon "de") (resolve :toy-week-start (locale-parent l)))))
  (let ((l (locale-with-parameters
            (locale-with-parameters "de" :toy-week-start :sat :toy-calendar :buddhist)
            :toy-week-start :fri)))
    (ok (equal '(:fri :override) (resolve :toy-week-start l)))
    (ok (equal '(:buddhist :override) (resolve :toy-calendar l)))))

(deftest current-locale-supplies-the-parameter
  (ensure-toy-parameters)
  (with-locale "en-US"
    (ok (eq :sun (locale-parameter :toy-week-start)))
    (with-locale-parameters (:toy-week-start :fri)
      (ok (eq :fri (locale-parameter :toy-week-start)))
      (ok (string= "en-US" (locale-tag (current-locale))))
      ;; a new locale replaces the overrides with its own (none)
      (with-locale "de"
        (ok (eq :mon (locale-parameter :toy-week-start)))))
    (ok (eq :sun (locale-parameter :toy-week-start)))
    (ok (null (locale-parameters (current-locale))))))

(deftest unknown-parameter
  (ensure-toy-parameters)
  (ok (signals (locale-parameter :toy-unregistered "en") 'unknown-locale-parameter))
  ;; registration is checked first, before any override
  (ok (signals (locale-parameter :toy-unregistered
                                 (locale-with-parameters "en" :toy-unregistered 1))
          'unknown-locale-parameter))
  (let ((c (condition-of (lambda () (locale-parameter :toy-unregistered "en")))))
    (ok (typep c 'locale-parameter-error))
    (ok (typep c 'locale-error))
    (ok (and (typep c 'locale-parameter-error)
             (eq :toy-unregistered (locale-parameter-error-key c))))
    (ok (and (typep c 'locale-parameter-error)
             (locale= "en" (locale-parameter-error-locale c)))))
  (ok (eql 42 (handler-bind ((unknown-locale-parameter (lambda (c) (use-value 42 c))))
                (locale-parameter :toy-unregistered "en")))))

(deftest missing-parameter
  (ensure-toy-parameters)
  (ok (signals (locale-parameter :toy-no-default "en") 'missing-locale-parameter))
  (let ((c (condition-of (lambda () (locale-parameter :toy-no-default "de-AT")))))
    (ok (typep c 'locale-parameter-error))
    (ok (and (typep c 'locale-parameter-error)
             (eq :toy-no-default (locale-parameter-error-key c))))
    (ok (and (typep c 'locale-parameter-error)
             (locale= "de-AT" (locale-parameter-error-locale c)))))
  (ok (eq :given (handler-bind ((missing-locale-parameter (lambda (c) (use-value :given c))))
                   (locale-parameter :toy-no-default "en")))))
