(defpackage #:locale-protocol
  (:use #:cl)
  (:nicknames #:stack-locale)
  (:documentation
   "Locale identity for cl-stack: BCP 47 tags in canonical form, the current
locale (dynamic binding only), OS discovery, Accept-Language negotiation and
locale parameters that other protocols resolve from the current locale, text
encoding and line end among them. Pure Lisp, no locale data.")
  (:export
   ;; locale objects
   #:locale
   #:localep
   #:parse-locale
   #:make-locale
   #:root-locale
   #:locale-root-p
   #:locale=
   ;; readers
   #:locale-tag
   #:locale-language
   #:locale-script
   #:locale-region
   #:locale-variants
   #:locale-extensions
   #:locale-extension
   #:locale-private-use
   #:locale-unicode-keywords
   #:locale-unicode-keyword
   #:locale-unicode-attributes
   #:locale-parameters
   ;; parent chain
   #:locale-parent
   #:locale-parents
   ;; current locale
   #:*locale*
   #:current-locale
   #:with-locale
   ;; OS discovery
   #:os-locale
   #:parse-posix-locale
   #:platform-locale-name
   ;; text encoding and line end (parameters :encoding and :line-end)
   #:codeset-encoding
   #:platform-line-end
   ;; negotiation
   #:negotiate-locale
   ;; parameters
   #:define-locale-parameter
   #:locale-default
   #:locale-parameter
   #:locale-with-parameters
   #:with-locale-parameters
   ;; conditions
   #:locale-error
   #:malformed-locale-tag
   #:malformed-locale-tag-string
   #:malformed-locale-tag-position
   #:locale-parameter-error
   #:locale-parameter-error-key
   #:locale-parameter-error-locale
   #:unknown-locale-parameter
   #:missing-locale-parameter
   #:unknown-codeset
   #:unknown-codeset-name))
