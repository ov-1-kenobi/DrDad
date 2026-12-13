# S037 - Basalt serve/handler.py - the HTTP server's routes, authentication and CORS (jesdga95/basalt, branch main)

- Title: serve/handler.py - "The HTTP server and its request handler: routes, authentication, CORS and
  streaming" (Python server source)
- Publisher: the jesdga95/basalt repository on GitHub (MIT)
- URL: https://raw.githubusercontent.com/jesdga95/basalt/main/serve/handler.py
- Fetched: 2026-12-13
- Published: undated. Source file read from branch `main` on 2026-12-13; it carries no date or version.
- Capture note: EXCERPT, verbatim. Reproduced: the module's route tables (POST-only routes, the OpenAI
  families answered 501, the page-only routes, the /v1/v1 alias for Anthropic clients), the Host-header
  and Origin checks, the CORS headers, and the API-key check, plus the `serve()` signature with its
  defaults. Omitted: imports, the GET/POST dispatch bodies and streaming helpers. The fetch tool also
  dropped some text inside the GET handler where the source holds an HTML script tag (it strips
  markup), so the dispatch of individual GET routes such as `/v1/models` could not be read from this
  fetch; `/v1/models` is documented in S035. The full file is at the URL above.
- Captured for: Q4 of the 2026-12-12 topic (Basalt's server: exact route paths, whether embeddings are
  served, whether a key is required and how it is sent, the default host and port).

---

```python
"""The HTTP server and its request handler: routes, authentication, CORS and streaming."""

# Routes that answer only a POST. A GET on one is a client that probed the address (a connectivity check from an
# editor or an HTTP tool) rather than a path that does not exist, so it is told the method, not "not found" (#1220).
POST_ONLY_PATHS = frozenset({
    "/v1/chat/completions", "/v1/completions", "/v1/messages", "/v1/messages/count_tokens", "/v1/responses",
    "/tokenize", "/detokenize", "/api/v1/generate", "/api/extra/generate/stream", "/api/extra/tokencount",
})
# OpenAI families this server has no route of at all: any path in one - the family or anything under it - is refused
# as not implemented (501), the same way, rather than as an unknown URL. A family it partly serves is not here
# (/v1/chat/completions, /v1/completions, /v1/responses, /v1/messages, /v1/models); their unserved subpaths, like
# stored chat completions, stay unknown URLs.
NOT_IMPLEMENTED_FAMILIES = (
    "/v1/assistants", "/v1/audio", "/v1/batches", "/v1/chatkit", "/v1/containers", "/v1/conversations",
    "/v1/embeddings", "/v1/evals", "/v1/files", "/v1/fine-tunes", "/v1/fine_tuning", "/v1/images",
    "/v1/moderations", "/v1/organization", "/v1/realtime", "/v1/skills", "/v1/threads", "/v1/uploads",
    "/v1/vector_stores", "/v1/videos", "/v1/webhooks",
)


def unimplemented_family(path: str) -> str | None:
    """The OpenAI family `path` belongs to that this server does not implement, or None.  Segment-wise: `/v1/files`
    answers for `/v1/files/file-1/content` and not for `/v1/filestore`."""
    return next((f for f in NOT_IMPLEMENTED_FAMILIES if path == f or path.startswith(f + "/")), None)
# Routes that mutate server/model state: require JSON + same-origin (or trusted origin) before reading any body
OWN_PAGE_ROUTES = {
    "/api/monitor/clear": "the request monitor can be cleared",
    "/sleep": "the model can be put to sleep or woken",
    "/wake": "the model can be put to sleep or woken",
    "/unload": "the model can be loaded or unloaded",
    "/load": "the model can be loaded or unloaded",
    "/v1/load": "the model can be loaded or unloaded",
    "/v1/unload": "the model can be loaded or unloaded",
    "/models/load": "the model can be loaded or unloaded",
    "/models/unload": "the model can be loaded or unloaded",
    "/api/pricing": "pricing can be changed",
    "/api/totals-reset": "totals can be reset",
    "/v1/vram": "the VRAM reserve can be changed",
    "/v1/trace": "a trace dump can be written",
}
# [...]
# Anthropic clients add /v1/messages to their base URL themselves, so a base URL that already ends in /v1 makes them
# post /v1/v1/messages. These two paths mean the same as the real ones; nothing else is aliased.
V1_V1_ALIASES = {"/v1/v1/messages": "/v1/messages", "/v1/v1/messages/count_tokens": "/v1/messages/count_tokens"}
# The page and its own data: with --web-port split from --port, these routes live on the web listener and the API
# listener answers 404 for them (a client with the key through a tunnel must not open the monitor), while the web
# listener answers 404 for the client APIs. The model controls (/load, /v1/load, /sleep, /wake, ...) belong to the
# page: they stay on the web listener, and the page reaches the client APIs on the API origin it is given. The health
# checks answer on both: a proxy in front of the API reads them as much as a watcher of the page does.
WEB_PATHS = frozenset({
    "", "/api-monitor", "/status",
    "/api/state/stream", "/api/logs", "/api/logs/stream", "/api/monitor", "/api/monitor/clear",
    "/api/pricing", "/api/totals-reset", "/api/docs/search", "/api/docs/read", "/api/salty/config",
    "/load", "/unload", "/sleep", "/wake", "/models/load", "/models/unload",
    "/v1/load", "/v1/unload", "/v1/vram", "/v1/trace",
})
WEB_PREFIXES = ("/web/", "/fonts/")
BOTH_PATHS = frozenset({"/health", "/api/health"})


def request_path(target: str) -> str:
    """The route of a request target: no query, no trailing slash, and a doubled /v1 of the two Anthropic paths undone."""
    path = target.split("?")[0].rstrip("/")
    return V1_V1_ALIASES.get(path, path)

# [... inside make_handler(router, ...): the Handler class ...]

        def parse_request(self):
            """Without an API key, check the Host header (DNS-rebinding protection); a key makes the check moot."""
            if not super().parse_request():
                return False
            host = self.headers.get("Host")
            if shared.api_key or host_allowed(host, shared.host_names, "*" in shared.allowed_hosts):
                return True
            # [... logs the refusal and answers 403 "Host ... is not allowed (DNS rebinding protection)" ...]
            return False

        def _foreign_page(self) -> bool:
            """Without an API key, refuse a /v1 or tokenizer POST from another site's page: its Origin must be
            allowed (no Origin is fine) and, with one, the body must be JSON."""
            # [...]

        def _cors(self):
            """CORS headers, only for /v1/* and a listed origin or, with split ports, the server's own page."""
            # [...]
            self.send_header("Access-Control-Allow-Methods", "GET, POST, OPTIONS")
            # echo the requested headers: "*" does not cover Authorization
            asked = (self.headers.get("Access-Control-Request-Headers") or "").strip()
            if not asked or len(asked) > 4096 or not _CORS_HEADER_RE.fullmatch(asked):
                asked = "Authorization, Content-Type, x-api-key, anthropic-version, anthropic-beta"
            # [...]

        def _authorized(self) -> bool:
            if not shared.api_key:
                return True
            auth = self.headers.get("Authorization", "")
            given = auth[7:].strip() if auth.lower().startswith("bearer ") else self.headers.get("x-api-key", "")
            if key_matches(given, shared.api_key):
                return True
            self._json(401, {"error": {"type": "authentication_error", "message": "missing or wrong API key"}})
            return False

# [...]

class Server(ThreadingHTTPServer):
    # On Windows SO_REUSEADDR lets a second process hijack an already-bound port; use SO_EXCLUSIVEADDRUSE instead.
    allow_reuse_address = os.name != "nt"
    # [...]


def serve(target: Service | Router, host="127.0.0.1", port=8080, web_host="127.0.0.1", web_port=None) -> ThreadingHTTPServer:
    """The listening server. With `web_port` apart from `port`, two listeners: the page and its data on
    `web_host`/`web_port`, the client APIs on `host`/`port`; the API-side server is returned, its `.web` holding the
    page-side one, and both end with it. Without `web_port`: one socket."""
    # [...]
```
