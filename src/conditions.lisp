(in-package #:locale-protocol)

;;; Condition types (docs/BRIEF.md, Conditions).

(define-condition locale-error (error)
  ()
  (:report (lambda (condition stream)
             (declare (ignore condition))
             (write-string "Locale error." stream)))
  (:documentation "Root of the locale-protocol errors."))

(define-condition malformed-locale-tag (locale-error)
  ((string :initarg :string :initform nil :reader malformed-locale-tag-string)
   (position :initarg :position :initform nil :reader malformed-locale-tag-position))
  (:report (lambda (condition stream)
             (let ((position (malformed-locale-tag-position condition)))
               (format stream "Malformed locale tag ~S~@[ at position ~D~]."
                       (malformed-locale-tag-string condition) position))))
  (:documentation "A string is not a well-formed BCP 47 tag or POSIX locale name.
STRING is the input, POSITION the 0-based index of the first bad subtag or NIL."))

(define-condition locale-parameter-error (locale-error)
  ((key :initarg :key :initform nil :reader locale-parameter-error-key)
   (locale :initarg :locale :initform nil :reader locale-parameter-error-locale))
  (:report (lambda (condition stream)
             (format stream "Locale parameter ~S for ~A failed."
                     (locale-parameter-error-key condition)
                     (locale-parameter-error-locale condition))))
  (:documentation "A locale parameter could not be resolved. KEY is the parameter,
LOCALE the locale asked."))

(define-condition unknown-locale-parameter (locale-parameter-error)
  ()
  (:report (lambda (condition stream)
             (format stream "Unknown locale parameter ~S (asked for ~A)."
                     (locale-parameter-error-key condition)
                     (locale-parameter-error-locale condition))))
  (:documentation "The parameter key was never registered with DEFINE-LOCALE-PARAMETER."))

(define-condition missing-locale-parameter (locale-parameter-error)
  ()
  (:report (lambda (condition stream)
             (format stream "No value for locale parameter ~S in ~A."
                     (locale-parameter-error-key condition)
                     (locale-parameter-error-locale condition))))
  (:documentation "No override, extension, LOCALE-DEFAULT method or registered default
answers the parameter."))

(define-condition unknown-codeset (locale-error)
  ((name :initarg :name :initform nil :reader unknown-codeset-name))
  (:report (lambda (condition stream)
             (format stream "Unknown POSIX codeset ~S." (unknown-codeset-name condition))))
  (:documentation "A POSIX codeset is not in the codeset table. NAME is the codeset
string as given."))
