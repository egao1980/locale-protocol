;;;; Locale parameters: the mechanism by which a locale supplies defaults to
;;;; explicit l10n parameters. This protocol knows no parameter names.

(in-package #:locale-protocol)

(defstruct (%parameter (:constructor %make-parameter))
  (name nil :type symbol :read-only t)
  (unicode-key nil :type (or null string) :read-only t)
  (parse #'identity :type function :read-only t)
  (default nil :read-only t)
  (default-p nil :read-only t)
  (documentation nil :read-only t))

(defvar *parameters* (make-hash-table :test 'eq)
  "Registered parameters by name. Entries are replaced whole. Register at load
time: a registration concurrent with a look-up is not supported.")

(defun %register-locale-parameter (name &key unicode-key parse
                                         (default nil default-p) documentation)
  "Register parameter NAME; the expansion of DEFINE-LOCALE-PARAMETER."
  (check-type name symbol)
  (check-type unicode-key (or null (string 2)))
  (check-type parse (or null function symbol))
  (check-type documentation (or null string))
  (setf (gethash name *parameters*)
        (%make-parameter :name name
                         :unicode-key (and unicode-key (%ascii-downcase unicode-key))
                         :parse (if parse (coerce parse 'function) #'identity)
                         :default default
                         :default-p default-p
                         :documentation documentation))
  name)

(defmacro define-locale-parameter (name &key unicode-key parse
                                          (default nil default-p) documentation)
  "Register locale parameter NAME (a symbol). UNICODE-KEY: a 2-character -u- key
whose type supplies the value through PARSE (default IDENTITY). DEFAULT: the
value when nothing else answers (absent: none). Arguments are evaluated;
redefinition replaces; returns NAME."
  `(%register-locale-parameter ,name
                               :unicode-key ,unicode-key
                               :parse ,parse
                               ,@(when default-p `(:default ,default))
                               :documentation ,documentation))

(defgeneric locale-default (key locale)
  (:documentation "Locale data for parameter KEY in LOCALE (a locale object):
(values value t), or (values nil nil) when this locale has none. Methods
specialise KEY with EQL.")
  (:method (key locale)
    (declare (ignore key locale))
    (values nil nil)))

(defun %normalise-plist (plist)
  "A fresh copy of PLIST with each key once: a later value replaces an earlier
one in place."
  (let ((result '()))
    (loop for (key value) on plist by #'cddr
          do (let ((cell (loop for cell on result by #'cddr
                               when (eq (car cell) key) return cell)))
               (if cell
                   (setf (cadr cell) value)
                   (setf result (append result (list key value))))))
    result))

(defun locale-with-parameters (designator &rest plist)
  "A new locale with DESIGNATOR's tag and PLIST's overrides on top of its own (a
later value for a key replaces an earlier one)."
  (unless (evenp (length plist))
    (error 'type-error :datum plist :expected-type '(satisfies evenp)))
  (let ((l (locale designator)))
    (apply #'%build (append (%parts l)
                            (list (%normalise-plist (append (%parameters l) plist)))))))

(defmacro with-locale-parameters ((&rest plist) &body body)
  "Run BODY with the current locale carrying the overrides PLIST."
  `(with-locale (locale-with-parameters (current-locale) ,@plist)
     ,@body))

(defun %parameter-error (type key locale)
  "Signal a locale parameter error of TYPE with a USE-VALUE restart."
  (restart-case (error type :key key :locale locale)
    (use-value (value)
      :report "Use a value for the parameter."
      :interactive (lambda ()
                     (format *query-io* "Value (evaluated): ")
                     (finish-output *query-io*)
                     (list (eval (read *query-io*))))
      (values value nil))))

(defun locale-parameter (key &optional (locale (current-locale)))
  "Resolve parameter KEY for the designator LOCALE: (values value source).
Order: an override (:override); the -u- keyword through PARSE (:extension);
LOCALE-DEFAULT over LOCALE-PARENTS (the answering locale); the registered
default (:default). Signals UNKNOWN-LOCALE-PARAMETER or
MISSING-LOCALE-PARAMETER, both with USE-VALUE."
  (let* ((l (locale locale))
         (entry (gethash key *parameters*)))
    (unless entry
      (return-from locale-parameter (%parameter-error 'unknown-locale-parameter key l)))
    (let ((override (getf (%parameters l) key '%none)))
      (unless (eq override '%none)
        (return-from locale-parameter (values override :override))))
    (let* ((unicode-key (%parameter-unicode-key entry))
           (type (and unicode-key
                      (cdr (assoc unicode-key (%unicode-keywords l) :test #'string=)))))
      (when type
        (return-from locale-parameter
          (values (funcall (%parameter-parse entry) type) :extension))))
    (dolist (parent (locale-parents l))
      (multiple-value-bind (value found) (locale-default key parent)
        (when found
          (return-from locale-parameter (values value parent)))))
    (if (%parameter-default-p entry)
        (values (%parameter-default entry) :default)
        (%parameter-error 'missing-locale-parameter key l))))

;;; Standard parameters (docs/BRIEF.md, Text encoding and line end).

(define-locale-parameter :encoding
    :default :utf-8
  :documentation "Text encoding: an encoding keyword, the IANA / Java charset name
lowercased (:utf-8, :euc-jp, :shift_jis, :windows-1251). Values are not checked.")

(define-locale-parameter :line-end
    :documentation "Text line end, :LF or :CRLF. The root locale answers
PLATFORM-LINE-END of the running platform.")

(defmethod locale-default ((key (eql :line-end)) locale)
  "On the root locale: PLATFORM-LINE-END of (UIOP:OPERATING-SYSTEM), read at call
time. Other locales: none."
  (if (locale-root-p locale)
      (values (platform-line-end (uiop:operating-system)) t)
      (values nil nil)))
