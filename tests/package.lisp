(defpackage #:locale-protocol/tests
  (:use #:cl #:rove #:locale-protocol))

(in-package #:locale-protocol/tests)

;;;; Fixtures: tests/fixtures/java-locale.sexp, generated from java.util.Locale
;;;; by tests/fixtures/GenerateLocaleFixtures.java. Each record is a plist
;;;; whose first key names its kind (:tag, :malformed, :negotiate,
;;;; :negotiate-list, :posix).

(defparameter *fixtures*
  (with-open-file (in (asdf:system-relative-pathname
                       "locale-protocol" "tests/fixtures/java-locale.sexp")
                      :external-format :utf-8)
    (with-standard-io-syntax
      (let ((*read-eval* nil)
            (*package* (find-package '#:locale-protocol/tests)))
        (loop for form = (read in nil in)
              until (eq form in)
              collect form)))))

(defun records (kind)
  "The fixture records of KIND, in file order."
  (remove kind *fixtures* :key #'first :test-not #'eq))

(defun tag-of (locale)
  "LOCALE's canonical tag, or NIL for NIL."
  (and locale (locale-tag locale)))

(defun condition-of (thunk)
  "The condition THUNK signals as an error, or NIL when it returns."
  (handler-case (progn (funcall thunk) nil)
    (error (c) c)))
