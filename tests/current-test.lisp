(in-package #:locale-protocol/tests)

;;;; The current locale (dynamic binding only) and OS discovery through the
;;;; ENVIRONMENT seam of OS-LOCALE (docs/BRIEF.md).

(deftest with-locale-binds-and-nests
  (with-locale "de-AT"
    (ok (localep *locale*))
    (ok (string= "de-AT" (locale-tag (current-locale))))
    (with-locale "fr"
      (ok (string= "fr" (locale-tag (current-locale)))))
    (ok (string= "de-AT" (locale-tag (current-locale))))))

(deftest with-locale-keeps-a-locale-object
  (let ((l (parse-locale "ja-JP")))
    (with-locale l
      (ok (eq l *locale*))
      (ok (eq l (current-locale))))))

(deftest with-locale-evaluates-its-designator-once
  (let ((n 0))
    (with-locale (progn (incf n) "de")
      (current-locale)
      (current-locale))
    (ok (= 1 n))))

(deftest with-locale-restores-on-non-local-exit
  (with-locale "fr"
    (catch 'out
      (with-locale "de"
        (throw 'out nil)))
    (ok (string= "fr" (locale-tag (current-locale))))
    (ignore-errors
     (with-locale "de"
       (error "boom")))
    (ok (string= "fr" (locale-tag (current-locale))))))

(deftest with-locale-rejects-bad-designators
  (ok (signals (with-locale nil (current-locale)) 'type-error))
  (ok (signals (with-locale "en_US" (current-locale)) 'malformed-locale-tag)))

(deftest unbound-current-locale-is-the-os-locale
  (let ((*locale* nil))
    (ok (localep (current-locale)))
    (ok (locale= (os-locale) (current-locale)))))

(deftest no-global-setter
  (ok (not (fboundp '(setf current-locale))))
  (ok (not (fboundp '(setf locale-tag)))))

(deftest threads-see-the-global-value
  (let ((os (os-locale)))
    (with-locale "de-AT"
      (let ((thread (stack-concurrency:make-thread
                     (lambda ()
                       (list *locale* (locale-tag (current-locale)))))))
        (destructuring-bind (global tag) (stack-concurrency:join-thread thread)
          (ok (null global))
          (ok (string= (locale-tag os) tag))))
      ;; the creator passes its binding on explicitly
      (let ((thread (stack-concurrency:make-thread
                     (lambda () (locale-tag (current-locale)))
                     :initial-bindings `((*locale* . ,*locale*)))))
        (ok (string= "de-AT" (stack-concurrency:join-thread thread))))
      ;; a thread's own binding does not leak into this one
      (let ((thread (stack-concurrency:make-thread
                     (lambda ()
                       (with-locale "ja"
                         (sleep 0.05)
                         (locale-tag (current-locale)))))))
        (ok (string= "ja" (stack-concurrency:join-thread thread)))
        (ok (string= "de-AT" (locale-tag (current-locale))))))))

;;; OS discovery. :OS :LOCALE-PROTOCOL-TEST-OS has a PLATFORM-LOCALE-NAME
;;; method here; :LOCALE-PROTOCOL-TEST-NONE has none (default method → NIL).

(defmethod platform-locale-name ((os (eql :locale-protocol-test-os)) category)
  (if (eq category :time)
      (parse-locale "ja-JP")
      (parse-locale "fr-CA")))

(defun os-tag (environment &key (os :locale-protocol-test-none) (category :messages))
  "The tag OS-LOCALE answers for ENVIRONMENT, CATEGORY and OS."
  (locale-tag (os-locale :environment environment :os os :category category)))

(deftest platform-default-method
  (ok (null (platform-locale-name :locale-protocol-test-none :messages)))
  (ok (string= "fr-CA" (locale-tag (platform-locale-name :locale-protocol-test-os :messages)))))

(deftest os-locale-with-nothing-set
  (ok (string= "und" (os-tag '())))
  (ok (string= "und" (os-tag '(("HOME" . "/home/x") ("LANGUAGE" . "de:fr")))))
  (ok (locale-root-p (os-locale :environment '() :os :locale-protocol-test-none)))
  (ok (string= "fr-CA" (os-tag '() :os :locale-protocol-test-os)))
  (ok (string= "ja-JP" (os-tag '() :os :locale-protocol-test-os :category :time))))

(deftest os-locale-precedence
  (let ((env '(("LANG" . "de_DE.UTF-8"))))
    (ok (string= "de-DE" (os-tag env)))
    (ok (string= "de-DE" (os-tag env :os :locale-protocol-test-os))))
  (let ((env '(("LANG" . "de_DE.UTF-8") ("LC_MESSAGES" . "fr_FR.UTF-8"))))
    (ok (string= "fr-FR" (os-tag env)))
    (ok (string= "fr-FR" (os-tag env :category :messages)))
    (ok (string= "de-DE" (os-tag env :category :time))))
  (let ((env '(("LANG" . "de_DE.UTF-8") ("LC_MESSAGES" . "fr_FR") ("LC_ALL" . "it_IT"))))
    (ok (string= "it-IT" (os-tag env)))
    (ok (string= "it-IT" (os-tag env :category :time))))
  ;; empty counts as unset
  (let ((env '(("LC_ALL" . "") ("LC_MESSAGES" . "") ("LANG" . "pt_BR.UTF-8"))))
    (ok (string= "pt-BR" (os-tag env))))
  (ok (string= "fr-CA" (os-tag '(("LANG" . "")) :os :locale-protocol-test-os)))
  ;; a set variable decides, even C: the platform is not asked
  (ok (string= "und" (os-tag '(("LANG" . "C")) :os :locale-protocol-test-os)))
  (ok (string= "und" (os-tag '(("LC_ALL" . "POSIX") ("LANG" . "de_DE")))))
  (ok (string= "de-DE-u-cu-eur" (os-tag '(("LANG" . "de_DE.UTF-8@euro"))))))

(deftest-parametrize os-locale-categories
    ((category variable)
     (:messages "LC_MESSAGES")
     (:ctype "LC_CTYPE")
     (:collate "LC_COLLATE")
     (:monetary "LC_MONETARY")
     (:numeric "LC_NUMERIC")
     (:time "LC_TIME"))
  (let ((env `(("LANG" . "en_US") (,variable . "nl_NL"))))
    (ok (string= "nl-NL" (os-tag env :category category)))
    (dolist (other '(:messages :ctype :collate :monetary :numeric :time))
      (unless (eq other category)
        (ok (string= "en-US" (os-tag env :category other)))))))

(deftest os-locale-bad-category
  (ok (signals (os-locale :category :foo :environment '()) 'type-error))
  (ok (signals (os-locale :category "LC_TIME" :environment '()) 'type-error)))

(deftest os-locale-malformed-values
  (let ((env '(("LC_ALL" . "en-US") ("LANG" . "de_DE.UTF-8"))))
    (ok (signals (os-locale :environment env :os :locale-protocol-test-none)
            'malformed-locale-tag))
    ;; continue: skip that variable, go on to the next source
    (let ((seen '()))
      (ok (string= "de-DE"
                   (locale-tag
                    (handler-bind ((malformed-locale-tag
                                     (lambda (c)
                                       (push (malformed-locale-tag-string c) seen)
                                       (continue c))))
                      (os-locale :environment env :os :locale-protocol-test-none)))))
      (ok (equal '("en-US") seen)))
    ;; use-value: a designator in its place
    (ok (string= "pt"
                 (locale-tag
                  (handler-bind ((malformed-locale-tag (lambda (c) (use-value "pt" c))))
                    (os-locale :environment env :os :locale-protocol-test-none))))))
  ;; every source skipped: the platform, then the root
  (flet ((skip-all (os)
           (locale-tag
            (handler-bind ((malformed-locale-tag (lambda (c) (continue c))))
              (os-locale :environment '(("LC_ALL" . "bad-") ("LANG" . "x_")) :os os)))))
    (ok (string= "fr-CA" (skip-all :locale-protocol-test-os)))
    (ok (string= "und" (skip-all :locale-protocol-test-none)))))
