(in-package #:ag-ui-backend-sse/tests)

(deftest backend-class
  (ok (typep (ag-ui-backend-sse:make-sse-ag-ui-backend)
             'ag-ui-backend-sse:sse-ag-ui-backend))
  (ok (typep ag-ui-protocol:*ag-ui-backend* 'ag-ui-backend-sse:sse-ag-ui-backend)))

(deftest claims-streaming
  (let ((caps (ag-ui-protocol:get-capabilities
               (ag-ui-backend-sse:make-sse-ag-ui-backend
                :agent (ag-ui-protocol:make-ag-ui-agent :name "sse")))))
    (ok (equal "sse" (ag-ui-protocol:identity-name
                      (ag-ui-protocol:capabilities-identity caps))))
    (ok (ag-ui-protocol:transport-streaming-p
         (ag-ui-protocol:capabilities-transport caps)))
    (ng (ag-ui-protocol:transport-http-binary-p
         (ag-ui-protocol:capabilities-transport caps)))))

(deftest local-run-without-url
  (let* ((backend (ag-ui-backend-sse:make-sse-ag-ui-backend
                   :agent (ag-ui-protocol:make-ag-ui-agent)))
         (events (ag-ui-protocol:run-agent
                  backend
                  (ag-ui-protocol:make-run-agent-input
                   :thread-id "t" :run-id "r"
                   :messages (list (ag-ui-protocol:make-ag-ui-message
                                    :role "user" :content "hi"))))))
    (ok (= 5 (length events)))
    (ok (equal "RUN_STARTED"
               (ag-ui-protocol:ag-ui-event-type (first events))))
    (ok (equal "hi" (ag-ui-protocol:text-message-delta (third events))))))

(deftest missing-url-errors-on-http-path
  ;; url bound but no http backend → transport error, not echo
  (let ((backend (ag-ui-backend-sse:make-sse-ag-ui-backend
                  :url "http://127.0.0.1:9/"))
        (http-protocol:*http-backend* nil))
    (ok (signals (ag-ui-protocol:run-agent
                  backend
                  (ag-ui-protocol:make-run-agent-input :thread-id "t" :run-id "r"))
                 'ag-ui-protocol:ag-ui-error))))

(deftest run-agent-use-value
  (let ((backend (ag-ui-backend-sse:make-sse-ag-ui-backend
                  :url "http://127.0.0.1:9/"))
        (http-protocol:*http-backend* nil)
        (events (list (ag-ui-protocol:make-run-started-event
                       :thread-id "t" :run-id "r"))))
    (let ((got (handler-bind ((ag-ui-protocol:ag-ui-error
                               (lambda (c)
                                 (use-value events c))))
                 (ag-ui-protocol:run-agent
                  backend
                  (ag-ui-protocol:make-run-agent-input
                   :thread-id "t" :run-id "r")))))
      (ok (equal events got)))))

;;; serve-ag-ui → make-ag-ui-app guard options (#9). A capture backend keeps
;;; the app; requests run in process, no socket.

(defclass capture-backend (http-server-protocol:http-server-backend) ())

(defclass capture-server (http-server-protocol:http-server) ())

(defmethod http-server-protocol:backend-make-server
    ((backend capture-backend) &key host port app &allow-other-keys)
  (make-instance 'capture-server :host host :port port :app app))

(defmethod http-server-protocol:start
    ((server capture-server) &key background)
  (declare (ignore background))
  (setf (http-server-protocol:running-p server) t)
  server)

(defun %served-app (&rest keys)
  (let ((http-server-protocol:*http-server-backend* (make-instance 'capture-backend)))
    (http-server-protocol:server-app
     (apply #'ag-ui-protocol:serve-ag-ui
            (ag-ui-backend-sse:make-sse-ag-ui-backend
             :agent (ag-ui-protocol:make-ag-ui-agent))
            :path "/" keys))))

(defun %post (app &key (host "127.0.0.1") origin (body "{\"threadId\":\"t\",\"runId\":\"r\",\"messages\":[]}"))
  (let ((headers (make-hash-table :test 'equal)))
    (setf (gethash "host" headers) host
          (gethash "content-type" headers) "application/json")
    (when origin (setf (gethash "origin" headers) origin))
    (first (ag-ui-protocol:invoke-ag-ui-app
            app (list :request-method :post :path-info "/"
                      :headers headers :content-type "application/json"
                      :raw-body body)))))

(deftest serve-default-guard
  (let ((app (%served-app)))
    (ok (= 200 (%post app)) "loopback Host passes")
    (ok (= 403 (%post app :host "agent.example")) "named host refused by default")))

(deftest serve-allowed-hosts
  (let ((app (%served-app :allowed-hosts '("agent.example"))))
    (ok (= 200 (%post app :host "agent.example")))
    (ok (= 403 (%post app :host "evil.example")))))

(deftest serve-allowed-origins
  (let ((app (%served-app :allowed-origins '("https://ui.example"))))
    (ok (= 200 (%post app :origin "https://ui.example")))
    (ok (= 403 (%post app :origin "http://127.0.0.1:8080")))))

(deftest serve-max-body-bytes
  (let ((app (%served-app :max-body-bytes 16)))
    (ok (= 413 (%post app))))
  (let ((app (%served-app :max-body-bytes nil)))
    (ok (= 200 (%post app)) "NIL = no limit")))
