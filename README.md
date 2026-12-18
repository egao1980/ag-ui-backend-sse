# ag-ui-backend-sse

Default AG-UI transport: `POST RunAgentInput` → `text/event-stream` of typed events.

Uses [`sse-protocol`](https://github.com/egao1980/sse-protocol) +
[`http-server-protocol`](https://github.com/egao1980/http-server-protocol). **Not JSON-RPC.**

```lisp
(asdf:load-system "ag-ui-backend-sse")
(asdf:load-system "http-server-backend-hunchentoot")

(let ((backend (ag-ui-backend-sse:make-sse-ag-ui-backend
                :agent (ag-ui-protocol:make-ag-ui-agent))))
  (ag-ui-protocol:serve-ag-ui backend :host "127.0.0.1" :port 8080 :path "/"))
```

The app (ag-ui-protocol 0.6.0) answers 403 to a Host or Origin that is not a
loopback name, 415 to a non-JSON POST and 413 past the body cap. Behind a
proxy or on another name, say so:

```lisp
(ag-ui-protocol:serve-ag-ui backend :host "0.0.0.0" :port 8080
                            :allowed-hosts '("agent.example")
                            :allowed-origins '("https://ui.example")
                            :max-body-bytes (* 1024 1024))
```

Same keys and defaults as `make-ag-ui-app`: `:max-body-bytes` defaults to
`http-server-protocol:*max-request-body-bytes*`, NIL means no limit.

Client (same process, no URL) runs the local echo agent. With `:url`, POSTs via `http-protocol`.

Tracks [cl-stack#187](https://github.com/egao1980/cl-stack/issues/187).

## License

MIT
