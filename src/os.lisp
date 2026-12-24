;;;; POSIX locale names, OS discovery and the current locale.

(in-package #:locale-protocol)

(defun %posix-parts (string)
  "Canonical parts for the POSIX locale name STRING
(language[_territory][.codeset][@modifier]), or NIL when it is malformed."
  (let* ((s (%ascii-downcase string))
         (at (position #\@ s))
         (modifier (and at (subseq s (1+ at))))
         (s (subseq s 0 at))
         (dot (position #\. s))
         (codeset (and dot (subseq s (1+ dot))))
         (s (subseq s 0 dot))
         (underscore (position #\_ s))
         (language (subseq s 0 underscore))
         (territory (and underscore (subseq s (1+ underscore)))))
    (cond ((or (equal modifier "") (equal codeset "")) nil)
          ((and (null territory) (member language '("c" "posix") :test #'string=))
           (%parts (root-locale)))
          ((not (%every-between #'%alpha-p language 2 3)) nil)
          ((and territory (not (%region-p territory))) nil)
          (t (values
              (%analyze
               (%join (append (list language)
                              (cond ((equal modifier "latin") '("latn"))
                                    ((equal modifier "cyrillic") '("cyrl")))
                              (and territory (list territory))
                              (and (equal modifier "valencia") '("valencia"))
                              (and (equal modifier "euro") '("u" "cu" "eur"))))))))))

(defun parse-posix-locale (string)
  "Parse the POSIX locale name STRING (language[_territory][.codeset][@modifier],
case-insensitive) into a canonical locale. The codeset is ignored; C and POSIX are
the root. Signals MALFORMED-LOCALE-TAG (restart USE-VALUE) for anything else."
  (check-type string string)
  (let ((parts (%posix-parts string)))
    (if parts
        (apply #'%build parts)
        (%malformed string nil))))

(defgeneric platform-locale-name (os category)
  (:documentation "The user's locale for CATEGORY from the platform OS (the keyword
UIOP:OPERATING-SYSTEM returns), or NIL. Methods specialise OS with EQL.")
  (:method (os category)
    (declare (ignore os category))
    nil))

(defparameter *category-variables*
  '((:messages . "LC_MESSAGES")
    (:ctype . "LC_CTYPE")
    (:collate . "LC_COLLATE")
    (:monetary . "LC_MONETARY")
    (:numeric . "LC_NUMERIC")
    (:time . "LC_TIME"))
  "Locale categories and their environment variables.")

(defun os-locale (&key (category :messages) (environment nil environment-p)
                    (os (uiop:operating-system)))
  "The OS locale for CATEGORY: LC_ALL, then LC_<CATEGORY>, then LANG (empty =
unset), the first set one through PARSE-POSIX-LOCALE; none set:
PLATFORM-LOCALE-NAME, else the root. ENVIRONMENT, when supplied, is an alist
that replaces the process environment. A malformed value signals
MALFORMED-LOCALE-TAG with restarts USE-VALUE and CONTINUE (skip that variable)."
  (check-type category (member :messages :ctype :collate :monetary :numeric :time))
  (flet ((value (name)
           (let ((value (if environment-p
                            (cdr (assoc name environment :test #'equal))
                            (uiop:getenv name))))
             (and (stringp value) (plusp (length value)) value))))
    (dolist (name (list "LC_ALL" (cdr (assoc category *category-variables*)) "LANG"))
      (let ((value (value name)))
        (when value
          (let ((parts (%posix-parts value)))
            (when parts
              (return-from os-locale (apply #'%build parts)))
            (restart-case (error 'malformed-locale-tag :string value :position nil)
              (use-value (designator)
                :report "Use another locale designator."
                :interactive (lambda ()
                               (format *query-io* "Locale designator (evaluated): ")
                               (finish-output *query-io*)
                               (list (eval (read *query-io*))))
                (return-from os-locale (locale designator)))
              (continue ()
                :report (lambda (stream) (format stream "Ignore ~A." name))))))))
    (let ((name (platform-locale-name os category)))
      (if name (locale name) (root-locale)))))

;;; The current locale: dynamic binding only.

(defvar *locale* nil
  "The current locale, or NIL for the OS locale. Bind it with WITH-LOCALE.")

(defun current-locale ()
  "*LOCALE* when it is a locale, else (OS-LOCALE) with malformed OS values
skipped. Never cached."
  (if (localep *locale*)
      *locale*
      (handler-bind ((malformed-locale-tag #'continue))
        (os-locale))))

(defmacro with-locale (designator &body body)
  "Bind *LOCALE* to (LOCALE DESIGNATOR), evaluated once, around BODY."
  `(let ((*locale* (locale ,designator)))
     ,@body))
