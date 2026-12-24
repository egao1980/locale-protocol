;;;; Text encoding and line end: POSIX codesets and the platform line end
;;;; (docs/BRIEF.md, Text encoding and line end).

(in-package locale-protocol)

(defparameter *codeset-encodings*
  (let ((table (make-hash-table :test #'equal)))
    (loop for (encoding . keys)
            in '((:utf-8 "utf8")
                 (:us-ascii "usascii" "ascii" "ansix341968")
                 (:iso-8859-1 "iso88591")
                 (:iso-8859-2 "iso88592")
                 (:iso-8859-3 "iso88593")
                 (:iso-8859-4 "iso88594")
                 (:iso-8859-5 "iso88595")
                 (:iso-8859-6 "iso88596")
                 (:iso-8859-7 "iso88597")
                 (:iso-8859-8 "iso88598")
                 (:iso-8859-9 "iso88599")
                 (:iso-8859-13 "iso885913")
                 (:iso-8859-15 "iso885915")
                 (:euc-jp "eucjp")
                 (:shift_jis "sjis" "shiftjis")
                 (:gb18030 "gb18030")
                 (:gb2312 "gb2312" "euccn")
                 (:gbk "gbk")
                 (:big5 "big5")
                 (:euc-kr "euckr")
                 (:koi8-r "koi8r")
                 (:koi8-u "koi8u")
                 (:windows-1250 "cp1250" "windows1250")
                 (:windows-1251 "cp1251" "windows1251")
                 (:windows-1252 "cp1252" "windows1252")
                 (:windows-1253 "cp1253" "windows1253")
                 (:windows-1254 "cp1254" "windows1254")
                 (:windows-1255 "cp1255" "windows1255")
                 (:windows-1256 "cp1256" "windows1256")
                 (:windows-1257 "cp1257" "windows1257")
                 (:windows-1258 "cp1258" "windows1258")
                 (:ibm866 "cp866" "ibm866")
                 (:ibm437 "cp437" "ibm437")
                 (:tis-620 "tis620"))
          do (dolist (key keys)
               (setf (gethash key table) encoding)))
    table)
  "Normalised POSIX codeset keys and their encoding keywords (IANA / Java names,
lowercased). Exactly the brief's table.")

(defun %normalise-codeset (string)
  "STRING normalised as glibc's _nl_normalize_codeset: ASCII letters and digits
kept and lowercased; all digits get the prefix iso."
  (let ((kept (remove-if-not #'%alnum-p (%ascii-downcase string))))
    (if (and (plusp (length kept)) (every #'%digit-p kept))
        (concatenate 'string "iso" kept)
        kept)))

(defun %codeset-keyword (string)
  "The encoding keyword for the codeset STRING, or NIL. Never signals."
  (values (gethash (%normalise-codeset string) *codeset-encodings*)))

(defun %unknown-codeset (name)
  "Signal UNKNOWN-CODESET for NAME. Restarts: USE-VALUE (an encoding, returned)
and CONTINUE (returns NIL)."
  (restart-case (error 'unknown-codeset :name name)
    (use-value (encoding)
      :report "Use another encoding keyword."
      :interactive (lambda ()
                     (format *query-io* "Encoding keyword (evaluated): ")
                     (finish-output *query-io*)
                     (list (eval (read *query-io*))))
      encoding)
    (continue ()
      :report "Go on without an encoding."
      nil)))

(defun codeset-encoding (string)
  "The encoding keyword for the POSIX codeset STRING (the part after the dot),
matched with glibc's codeset normalisation. Signals UNKNOWN-CODESET (restarts
USE-VALUE and CONTINUE) when STRING is not in the table."
  (check-type string string)
  (or (%codeset-keyword string)
      (%unknown-codeset string)))

(defgeneric platform-line-end (os)
  (:documentation "The text line end, :LF or :CRLF, on the platform OS (the keyword
UIOP:OPERATING-SYSTEM answers). Methods specialise OS with EQL.")
  (:method (os)
    (declare (ignore os))
    :lf)
  (:method ((os (eql :win)))
    :crlf))
