(defsystem "ag-ui-backend-sse"
  :version "0.3.0"
  :description "SSE transport backend for ag-ui-protocol (POST RunAgentInput → events)"
  :author "Nikolai Matiushev"
  :license "MIT"
  :depends-on ((:version "ag-ui-protocol" "0.6.0")
               "sse-protocol"
               "sse-backend-clack"
               "http-protocol"
               "http-server-protocol"
               "babel")
  :properties (:cl-repo (:ci (:with ("dissect"))))
  :serial t
  :pathname "src"
  :components ((:file "package")
               (:file "backend"))
  :in-order-to ((test-op (test-op "ag-ui-backend-sse/tests"))))

(defsystem "ag-ui-backend-sse/tests"
  :depends-on ("ag-ui-backend-sse" (:version "http-server-protocol" "0.11.0")
               (:version "rove" "0.15.1") (:version "rove-fixtures" "0.1.2"))
  :pathname "tests"
  :serial t
  :components ((:file "package")
               (:file "backend-test"))
  :perform (test-op (o c)
             (unless (symbol-call :rove :run c)
               (error "tests failed for ~A" (component-name c)))))
