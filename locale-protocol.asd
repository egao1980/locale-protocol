(defsystem "locale-protocol"
  :version "0.1.0"
  :description "Locale identity for cl-stack: BCP 47 tags, the current locale, OS discovery, Accept-Language negotiation and locale parameters"
  :author "Nikolai Matiushev"
  :license "MIT"
  :depends-on ("uiop")
  :serial t
  :pathname "src"
  :components ((:file "package")
               (:file "locale")))
