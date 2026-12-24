(defsystem "locale-protocol"
  :version "0.2.0"
  :description "Locale identity for cl-stack: BCP 47 tags, the current locale, OS discovery, Accept-Language negotiation and locale parameters"
  :author "Nikolai Matiushev"
  :license "MIT"
  :depends-on ("uiop")
  :serial t
  :pathname "src"
  :components ((:file "package")
               (:file "conditions")
               (:file "tag")
               (:file "locale")
               (:file "encoding")
               (:file "os")
               (:file "negotiate")
               (:file "parameters"))
  :in-order-to ((test-op (test-op "locale-protocol/tests"))))

(defsystem "locale-protocol/tests"
  :depends-on ("locale-protocol"
               (:version "concurrency-protocol" "0.2.0")
               (:version "rove" "0.15.0"))
  :pathname "tests"
  :serial t
  :components ((:file "package")
               (:static-file "fixtures/java-locale.sexp")
               (:static-file "fixtures/GenerateLocaleFixtures.java")
               (:file "tag-test")
               (:file "api-test")
               (:file "current-test")
               (:file "parameter-test")
               (:file "encoding-test"))
  :perform (test-op (o c)
                    (unless (symbol-call :rove :run c)
                      (error "tests failed for ~A" (component-name c)))))
