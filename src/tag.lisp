;;;; BCP 47 syntax (RFC 5646) over strings, canonical form as Java
;;;; java.util.Locale with the three differences in docs/BRIEF.md.
;;;; Nothing here signals: %ANALYZE answers parts or a position.

(in-package #:locale-protocol)

;;; ASCII only: non-ASCII letters must never fold into the grammar.

(declaim (inline %alpha-p %digit-p %alnum-p))

(defun %alpha-p (char)
  "True for a lowercase ASCII letter."
  (char<= #\a char #\z))

(defun %digit-p (char)
  "True for an ASCII digit."
  (char<= #\0 char #\9))

(defun %alnum-p (char)
  "True for a lowercase ASCII letter or an ASCII digit."
  (or (%alpha-p char) (%digit-p char)))

(defun %ascii-char-downcase (char)
  "CHAR lowercased when it is A-Z."
  (if (char<= #\A char #\Z) (code-char (+ (char-code char) 32)) char))

(defun %ascii-downcase (string)
  "STRING with A-Z lowercased, nothing else changed (same length)."
  (map 'string #'%ascii-char-downcase string))

(defun %ascii-upcase (string)
  "STRING with a-z uppercased, nothing else changed."
  (map 'string (lambda (c)
                 (if (char<= #\a c #\z) (code-char (- (char-code c) 32)) c))
       string))

(defun %ascii-titlecase (string)
  "STRING lowercased with its first character uppercased (ASCII only)."
  (let ((result (%ascii-downcase string)))
    (if (plusp (length result))
        (concatenate 'string (%ascii-upcase (subseq result 0 1)) (subseq result 1))
        result)))

(defun %join (strings &optional (separator #\-))
  "STRINGS joined with SEPARATOR."
  (with-output-to-string (out)
    (loop for (s . more) on strings
          do (write-string s out)
             (when more (write-char separator out)))))

(defun %split-on (char string)
  "STRING split on CHAR; empty pieces kept."
  (loop for start = 0 then (1+ end)
        for end = (position char string :start start)
        collect (subseq string start end)
        while end))

;;; Productions on folded (lowercase) subtags.

(defun %every-between (predicate string min max)
  (and (<= min (length string) max) (every predicate string)))

(defun %language-p (s) (%every-between #'%alpha-p s 2 8))
(defun %extlang-p (s) (%every-between #'%alpha-p s 3 3))
(defun %script-p (s) (%every-between #'%alpha-p s 4 4))

(defun %region-p (s)
  (or (%every-between #'%alpha-p s 2 2) (%every-between #'%digit-p s 3 3)))

(defun %variant-p (s)
  (or (%every-between #'%alnum-p s 5 8)
      (and (= (length s) 4) (%digit-p (char s 0)) (every #'%alnum-p s))))

(defun %singleton-p (s)
  "An extension singleton: one alphanumeric other than x."
  (and (= (length s) 1) (%alnum-p (char s 0)) (char/= (char s 0) #\x)))

(defun %extension-subtag-p (s) (%every-between #'%alnum-p s 2 8))
(defun %private-subtag-p (s) (%every-between #'%alnum-p s 1 8))

(defun %subtags-p (predicate string)
  "True when STRING is one or more PREDICATE subtags joined with -."
  (every predicate (%split-on #\- string)))

;;; Tables, as Java's LanguageTag.

(defparameter *grandfathered*
  '(("art-lojban" . "jbo")
    ("cel-gaulish" . "xtg-x-cel-gaulish")
    ("en-gb-oed" . "en-gb-x-oed")
    ("i-ami" . "ami")
    ("i-bnn" . "bnn")
    ("i-default" . "en-x-i-default")
    ("i-enochian" . "und-x-i-enochian")
    ("i-hak" . "hak")
    ("i-klingon" . "tlh")
    ("i-lux" . "lb")
    ("i-mingo" . "see-x-i-mingo")
    ("i-navajo" . "nv")
    ("i-pwn" . "pwn")
    ("i-tao" . "tao")
    ("i-tay" . "tay")
    ("i-tsu" . "tsu")
    ("no-bok" . "nb")
    ("no-nyn" . "nn")
    ("sgn-be-fr" . "sfb")
    ("sgn-be-nl" . "vgt")
    ("sgn-ch-de" . "sgg")
    ("zh-guoyu" . "cmn")
    ("zh-hakka" . "hak")
    ("zh-min" . "nan-x-zh-min")
    ("zh-min-nan" . "nan")
    ("zh-xiang" . "hsn"))
  "The 26 grandfathered tags (lowercase) and the tags Java maps them to.")

(defparameter *legacy-languages*
  '(("iw" . "he") ("in" . "id") ("ji" . "yi"))
  "Legacy ISO 639 codes and their current codes.")

;;; -u- extension (UTS #35): attributes, then key [type...] groups.

(defun %unicode-parts (subtags)
  "Attributes and keywords of the -u- SUBTAGS: (values sorted-attributes
sorted-keyword-alist). Duplicate attributes collapse; a repeated key keeps the first."
  (let ((attributes '()) (keywords '()) (key nil) (types '()))
    (flet ((flush ()
             (when (and key (not (assoc key keywords :test #'string=)))
               (push (cons key (%join (reverse types))) keywords))))
      (dolist (s subtags)
        (cond ((= (length s) 2) (flush) (setf key s types '()))
              (key (push s types))
              (t (pushnew s attributes :test #'string=))))
      (flush))
    (values (sort attributes #'string<)
            (sort keywords #'string< :key #'car))))

(defun %unicode-string (attributes keywords)
  "The canonical -u- value for ATTRIBUTES and KEYWORDS."
  (%join (append attributes
                 (loop for (key . type) in keywords
                       collect (if (string= type "") key (concatenate 'string key "-" type))))))

(defun %extension-value (singleton subtags)
  "Canonical value string of extension SINGLETON with SUBTAGS."
  (if (char= singleton #\u)
      (multiple-value-call #'%unicode-string (%unicode-parts subtags))
      (%join subtags)))

;;; The parser.

(defun %split (string)
  "Subtags of STRING as a vector of (start . subtag); empty subtags kept."
  (let ((result (make-array 4 :adjustable t :fill-pointer 0)))
    (loop for start = 0 then (1+ end)
          for end = (position #\- string :start start)
          do (vector-push-extend (cons start (subseq string start end)) result)
          while end)
    result))

(defun %analyze (string)
  "Parse the BCP 47 tag STRING without signalling. Answers a list of canonical
parts (language script region variants extensions private-use), or NIL and the
0-based position of the first bad subtag."
  (let* ((folded (%ascii-downcase string))
         (legacy (cdr (assoc folded *grandfathered* :test #'string=)))
         (subtags (%split (or legacy folded)))
         (n (length subtags))
         (i 0)
         language script region variants extensions private-use)
    (labels ((tag (k) (cdr (aref subtags k)))
             (next-p (predicate) (and (< i n) (funcall predicate (tag i))))
             (take () (prog1 (tag i) (incf i)))
             (fail (k) (return-from %analyze (values nil (car (aref subtags k))))))
      (when (next-p #'%language-p)
        (setf language (take))
        ;; Java takes up to three extlangs after any language; the first wins.
        (let ((extlangs (loop repeat 3 while (next-p #'%extlang-p) collect (take))))
          (when extlangs (setf language (first extlangs))))
        (when (next-p #'%script-p) (setf script (take)))
        (when (next-p #'%region-p) (setf region (take)))
        (loop while (next-p #'%variant-p)
              do (when (member (tag i) variants :test #'string=) (fail i))
                 (push (take) variants))
        (loop while (next-p #'%singleton-p)
              do (let ((start i) (singleton (char (take) 0)))
                   (when (assoc singleton extensions) (fail start))
                   (let ((subs (loop while (next-p #'%extension-subtag-p) collect (take))))
                     (unless subs (fail start))
                     (push (cons singleton subs) extensions)))))
      (when (and (< i n) (string= (tag i) "x"))
        (let ((start i))
          (incf i)
          (let ((subs (loop while (next-p #'%private-subtag-p) collect (take))))
            (unless subs (fail start))
            (setf private-use (%join subs)))))
      (when (< i n) (fail i))
      (let ((language (and language
                           (or (cdr (assoc language *legacy-languages* :test #'string=))
                               language))))
        (list (if (equal language "und") nil language)
              (and script (%ascii-titlecase script))
              (and region (%ascii-upcase region))
              (reverse variants)
              (loop for (singleton . subs) in (sort extensions #'char< :key #'car)
                    collect (cons singleton (%extension-value singleton subs)))
              private-use)))))

(defun %render (language script region variants extensions private-use)
  "The tag string for canonical parts. No language: und, except a tag that is
private use only (x-...)."
  (let ((head (cond (language)
                    ((and private-use (not (or script region variants extensions))) nil)
                    (t "und"))))
    (%join (append (and head (list head))
                   (and script (list script))
                   (and region (list region))
                   variants
                   (loop for (singleton . value) in extensions
                         append (list (string singleton) value))
                   (and private-use (list "x" private-use))))))
