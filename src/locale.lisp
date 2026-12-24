(in-package #:locale-protocol)

(defclass locale ()
  ((tag :initarg :tag :reader %tag)
   (language :initarg :language :reader %language)
   (script :initarg :script :reader %script)
   (region :initarg :region :reader %region)
   (variants :initarg :variants :reader %variants)
   (extensions :initarg :extensions :reader %extensions)
   (private-use :initarg :private-use :reader %private-use)
   (unicode-keywords :initarg :unicode-keywords :reader %unicode-keywords)
   (unicode-attributes :initarg :unicode-attributes :reader %unicode-attributes)
   (parameters :initarg :parameters :initform nil :reader %parameters))
  (:documentation "An immutable BCP 47 locale in canonical form, with optional
parameter overrides. Build one with PARSE-LOCALE, MAKE-LOCALE or LOCALE."))

(defvar *root*)

(defun %build (language script region variants extensions private-use
               &optional parameters)
  "The one constructor: a locale for canonical parts and normalised PARAMETERS.
The root object for tag und without overrides."
  (let ((tag (%render language script region variants extensions private-use)))
    (if (and (null parameters) (string= tag "und") (boundp '*root*))
        *root*
        (let ((u (cdr (assoc #\u extensions))))
          (multiple-value-bind (attributes keywords)
              (if u (%unicode-parts (%split-on #\- u)) (values nil nil))
            (make-instance 'locale
                           :tag tag :language language :script script :region region
                           :variants variants :extensions extensions
                           :private-use private-use
                           :unicode-keywords keywords :unicode-attributes attributes
                           :parameters parameters))))))

(defun %parts (locale)
  "LOCALE's canonical parts, as %ANALYZE answers them."
  (list (%language locale) (%script locale) (%region locale) (%variants locale)
        (%extensions locale) (%private-use locale)))

(defvar *root* (%build nil nil nil nil nil nil))

(defun root-locale ()
  "The root locale, tag \"und\". The same object on every call."
  *root*)

(defun localep (object)
  "True when OBJECT is a locale."
  (typep object 'locale))

(defun %malformed (string position)
  "Signal MALFORMED-LOCALE-TAG for STRING with a USE-VALUE restart that takes a
locale designator."
  (restart-case (error 'malformed-locale-tag :string string :position position)
    (use-value (designator)
      :report "Use another locale designator."
      :interactive (lambda ()
                     (format *query-io* "Locale designator (evaluated): ")
                     (finish-output *query-io*)
                     (list (eval (read *query-io*))))
      (locale designator))))

(defun parse-locale (string)
  "Parse the BCP 47 tag STRING (RFC 5646) into a locale in canonical form.
Signals MALFORMED-LOCALE-TAG (restart USE-VALUE) or, for a non-string, TYPE-ERROR."
  (check-type string string)
  (multiple-value-bind (parts position) (%analyze string)
    (if parts
        (apply #'%build parts)
        (%malformed string position))))

(defun locale (designator)
  "Coerce DESIGNATOR: a locale is returned as is, a string goes through
PARSE-LOCALE; anything else is a TYPE-ERROR."
  (typecase designator
    (locale designator)
    (string (parse-locale designator))
    (t (error 'type-error :datum designator :expected-type '(or locale string)))))

(defun make-locale (&key language script region variants extensions private-use)
  "A locale from its parts (strings, any case; VARIANTS a list; EXTENSIONS an
alist (char . \"subtags\")). Each part is checked against its RFC 5646
production; the result is what PARSE-LOCALE returns for the joined tag. A bad
part signals MALFORMED-LOCALE-TAG with position NIL."
  (check-type language (or null string))
  (check-type script (or null string))
  (check-type region (or null string))
  (check-type private-use (or null string))
  (unless (and (listp variants) (every #'stringp variants))
    (error 'type-error :datum variants :expected-type 'list))
  (unless (and (listp extensions)
               (every (lambda (e) (and (consp e) (characterp (car e)) (stringp (cdr e))))
                      extensions))
    (error 'type-error :datum extensions :expected-type 'list))
  (let* ((language (and language (%ascii-downcase language)))
         (script (and script (%ascii-downcase script)))
         (region (and region (%ascii-downcase region)))
         (variants (mapcar #'%ascii-downcase variants))
         (extensions (loop for (char . value) in extensions
                           collect (cons (%ascii-char-downcase char) (%ascii-downcase value))))
         (private-use (and private-use (%ascii-downcase private-use)))
         (given (append (and language (list language))
                        (and script (list script))
                        (and region (list region))
                        variants
                        (loop for (char . value) in extensions
                              append (list (string char) value))
                        (and private-use (list "x" private-use))))
         (joined (%join given)))
    (flet ((bad () (error 'malformed-locale-tag :string joined :position nil)))
      (unless (and (or (null language) (%language-p language))
                   (or (null script) (%script-p script))
                   (or (null region) (%region-p region))
                   (every #'%variant-p variants)
                   (every (lambda (e)
                            (and (%singleton-p (string (car e)))
                                 (%subtags-p #'%extension-subtag-p (cdr e))))
                          extensions)
                   (or (null private-use) (%subtags-p #'%private-subtag-p private-use)))
        (bad))
      (if (null given)
          (root-locale)
          (let ((parts (%analyze (%join (if language given (cons "und" given))))))
            (if parts (apply #'%build parts) (bad)))))))

;;; Readers: each takes a designator. Lists are fresh copies.

(defun locale-tag (locale)
  "The canonical BCP 47 tag of the locale designator LOCALE."
  (%tag (locale locale)))

(defun locale-language (locale)
  "Lowercase language subtag, NIL for the root / und."
  (%language (locale locale)))

(defun locale-script (locale)
  "Titlecase 4-letter script subtag or NIL."
  (%script (locale locale)))

(defun locale-region (locale)
  "Uppercase 2-letter or 3-digit region subtag, or NIL."
  (%region (locale locale)))

(defun locale-variants (locale)
  "Lowercase variant subtags, in tag order."
  (copy-list (%variants (locale locale))))

(defun locale-extensions (locale)
  "Alist (singleton-char . \"subtags\") of every extension but x, sorted by singleton."
  (copy-alist (%extensions (locale locale))))

(defun locale-extension (locale char)
  "The subtags string for singleton CHAR (case-insensitive), or NIL; #\\x answers
the private use."
  (check-type char character)
  (let ((locale (locale locale))
        (char (%ascii-char-downcase char)))
    (if (char= char #\x)
        (%private-use locale)
        (cdr (assoc char (%extensions locale))))))

(defun locale-private-use (locale)
  "The private use part without the x-, or NIL."
  (%private-use (locale locale)))

(defun locale-unicode-keywords (locale)
  "Alist (\"key\" . \"type\") of the -u- keywords, sorted by key; no type is \"\"."
  (copy-alist (%unicode-keywords (locale locale))))

(defun locale-unicode-keyword (locale key)
  "The type string for the -u- KEY (case-insensitive), or NIL."
  (check-type key string)
  (cdr (assoc (%ascii-downcase key) (%unicode-keywords (locale locale))
              :test #'string=)))

(defun locale-unicode-attributes (locale)
  "Sorted list of the -u- attributes."
  (copy-list (%unicode-attributes (locale locale))))

(defun locale-parameters (locale)
  "Plist of parameter overrides, NIL for none."
  (copy-list (%parameters (locale locale))))

(defun locale-root-p (locale)
  "True when the tag of LOCALE is und (overrides do not matter)."
  (string= "und" (%tag (locale locale))))

(defun %same-parameters-p (a b)
  "True when plists A and B hold the same keys with EQUAL values."
  (and (= (length a) (length b))
       (loop for (key value) on a by #'cddr
             always (let ((other (getf b key '%none)))
                      (and (not (eq other '%none)) (equal value other))))))

(defun locale= (a b)
  "True when designators A and B have STRING= canonical tags and the same
parameter overrides (EQUAL values, key order ignored)."
  (let ((a (locale a)) (b (locale b)))
    (and (string= (%tag a) (%tag b))
         (%same-parameters-p (%parameters a) (%parameters b)))))

;;; Parent chain: truncation.

(defun locale-parent (locale)
  "The next locale up the truncation chain, without overrides; NIL for the root."
  (let ((l (locale locale)))
    (destructuring-bind (language script region variants extensions private-use) (%parts l)
      (cond ((string= (%tag l) "und") nil)
            ((or extensions private-use) (%build language script region variants nil nil))
            (variants (%build language script region (butlast variants) nil nil))
            (region (%build language script nil nil nil nil))
            (script (%build language nil nil nil nil nil))
            (t (root-locale))))))

(defun locale-parents (locale)
  "The chain from LOCALE itself down to the root, inclusive."
  (loop for l = (locale locale) then (locale-parent l)
        while l
        collect l))

;;; Printing and externalisation.

(defmethod print-object ((locale locale) stream)
  (cond (*print-readably* (error 'print-not-readable :object locale))
        (*print-escape*
         (format stream "#<LOCALE ~A~{ ~S ~S~}>" (%tag locale) (%parameters locale)))
        (t (write-string (%tag locale) stream))))

(defmethod make-load-form ((locale locale) &optional environment)
  (declare (ignore environment))
  (let ((base (if (eq locale *root*)
                  '(root-locale)
                  `(parse-locale ,(%tag locale)))))
    (if (%parameters locale)
        `(locale-with-parameters ,base
                                 ,@(loop for (key value) on (%parameters locale) by #'cddr
                                         collect `(quote ,key) collect `(quote ,value)))
        base)))

;;; Locale identity, current locale, OS discovery, negotiation and
;;; parameters: see docs/BRIEF.md.
