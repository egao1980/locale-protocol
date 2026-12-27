;;;; POSIX locale names, OS discovery and the current locale.

(in-package #:locale-protocol)

(defun %posix-parts (string)
  "Canonical parts for the POSIX locale name STRING
(language[_territory][.codeset][@modifier]), or NIL when it is malformed. Second
value: the codeset as given in STRING (case kept), or NIL when there is none."
  (let* ((s (%ascii-downcase string))
         (at (position #\@ s))
         (modifier (and at (subseq s (1+ at))))
         (s (subseq s 0 at))
         (dot (position #\. s))
         (codeset (and dot (subseq s (1+ dot))))
         (given (and dot (subseq string (1+ dot) at)))
         (s (subseq s 0 dot))
         (underscore (position #\_ s))
         (language (subseq s 0 underscore))
         (territory (and underscore (subseq s (1+ underscore))))
         (parts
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
    (values parts (and parts given))))

(defun %bare-codeset-p (string)
  "True when STRING is spelled as a codeset by itself: ASCII letters, digits, - and _,
with a letter or digit at both ends. glibc's normalisation drops all
punctuation, so without this .UTF-8 and 8859.1 would name a codeset too."
  (flet ((alnum-p (c) (and (char< c (code-char 128)) (alphanumericp c))))
    (let ((n (length string)))
      (and (plusp n)
           (alnum-p (char string 0))
           (alnum-p (char string (1- n)))
           (every (lambda (c) (or (alnum-p c) (find c "-_"))) string)))))

(defun %posix-read (string)
  "Read the POSIX locale name STRING without signalling: (values parts codeset
encoding). PARTS is NIL when STRING is malformed; CODESET the codeset as given or
NIL; ENCODING its keyword, or NIL when there is no codeset or it is unknown. A
name that fails the grammar but is a known codeset by itself is the root with
that encoding."
  (multiple-value-bind (parts codeset) (%posix-parts string)
    (cond (parts
           (values parts codeset (and codeset (%codeset-keyword codeset))))
          (t
           (let ((encoding (and (%bare-codeset-p string) (%codeset-keyword string))))
             (if encoding
                 (values (%parts (root-locale)) string encoding)
                 (values nil nil nil)))))))

(defun parse-posix-locale (string)
  "Parse the POSIX locale name STRING (language[_territory][.codeset][@modifier],
case-insensitive) into a canonical locale. The codeset becomes the :ENCODING
override through CODESET-ENCODING; C and POSIX are the root; a known codeset by
itself is the root with that encoding. Signals MALFORMED-LOCALE-TAG (restart
USE-VALUE) for anything else, before UNKNOWN-CODESET (restarts USE-VALUE, an
encoding, and CONTINUE, no encoding) for a well-formed name with an unknown
codeset."
  (check-type string string)
  (multiple-value-bind (parts codeset encoding) (%posix-read string)
    (cond ((null parts) (%malformed string nil))
          ((null codeset) (apply #'%build parts))
          (t (let ((encoding (or encoding (%unknown-codeset codeset))))
               (apply #'%build (append parts
                                       (list (and encoding (list :encoding encoding))))))))))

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
unset), the first set one read with the PARSE-POSIX-LOCALE grammar, its codeset
ignored for the tag; none set: PLATFORM-LOCALE-NAME, else the root. The result
carries the overrides :ENCODING (the codeset of the first set of LC_ALL,
LC_CTYPE, LANG, whatever CATEGORY; malformed ones there are skipped silently)
and :LINE-END (PLATFORM-LINE-END of OS), then the locale's own overrides, which
win. ENVIRONMENT, when supplied, is an alist that replaces the process
environment. A malformed tag source signals MALFORMED-LOCALE-TAG with restarts
USE-VALUE and CONTINUE (skip that variable); an unknown codeset signals
UNKNOWN-CODESET once, with restarts USE-VALUE (an encoding) and CONTINUE (no
encoding)."
  (check-type category (member :messages :ctype :collate :monetary :numeric :time))
  (flet ((value (name)
           (let ((value (if environment-p
                            (cdr (assoc name environment :test #'equal))
                            (uiop:getenv name))))
             (and (stringp value) (plusp (length value)) value))))
    (let* ((tag-locale
             (block tag
               (dolist (name (list "LC_ALL" (cdr (assoc category *category-variables*)) "LANG"))
                 (let ((value (value name)))
                   (when value
                     (let ((parts (%posix-read value)))
                       (when parts
                         (return-from tag (apply #'%build parts)))
                       (restart-case (error 'malformed-locale-tag :string value :position nil)
                         (use-value (designator)
                           :report "Use another locale designator."
                           :interactive (lambda ()
                                          (format *query-io* "Locale designator (evaluated): ")
                                          (finish-output *query-io*)
                                          (list (eval (read *query-io*))))
                           (return-from tag (locale designator)))
                         (continue ()
                           :report (lambda (stream) (format stream "Ignore ~A." name))))))))
               (let ((name (platform-locale-name os category)))
                 (if name (locale name) (root-locale)))))
           (encoding
             (dolist (name '("LC_ALL" "LC_CTYPE" "LANG") nil)
               (let ((value (value name)))
                 (when value
                   (multiple-value-bind (parts codeset encoding) (%posix-read value)
                     (when parts
                       (return (cond (encoding)
                                     (codeset (%unknown-codeset codeset))
                                     (t nil))))))))))
      (apply #'%build
             (append (%parts tag-locale)
                     (list (%normalise-plist
                            (append (and encoding (list :encoding encoding))
                                    (list :line-end (platform-line-end os))
                                    (%parameters tag-locale)))))))))

;;; The current locale: dynamic binding only.

(defvar *locale* nil
  "The current locale, or NIL for the OS locale. Bind it with WITH-LOCALE.")

(defun current-locale ()
  "*LOCALE* when it is a locale, else (OS-LOCALE) with malformed OS values and
unknown codesets skipped (their CONTINUE restarts). Never cached."
  (if (localep *locale*)
      *locale*
      (handler-bind ((malformed-locale-tag #'continue)
                     (unknown-codeset #'continue))
        (os-locale))))

(defmacro with-locale (designator &body body)
  "Bind *LOCALE* to (LOCALE DESIGNATOR), evaluated once, around BODY."
  `(let ((*locale* (locale ,designator)))
     ,@body))
