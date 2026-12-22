import json
import os
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

TITLES = {401: "Unauthorized", 403: "Forbidden"}


class GuardHandler(BaseHTTPRequestHandler):
    def log_message(self, format: str, *args: object) -> None:
        return

    def _send_json(self, status: int, payload: dict, content_type: str = "application/json") -> None:
        raw = json.dumps(payload, separators=(",", ":")).encode("utf-8")
        self.send_response(status)
        self.send_header("Content-Type", content_type)
        self.send_header("Content-Length", str(len(raw)))
        self.end_headers()
        self.wfile.write(raw)

    def _problem(self, status: int, detail: str, instance: str) -> None:
        self._send_json(
            status,
            {
                "type": "about:blank",
                "title": TITLES.get(status, "Error"),
                "status": status,
                "detail": detail,
                "instance": instance,
            },
            "application/problem+json",
        )

    def _auth(self, path: str) -> tuple[str, str] | None:
        key = self.headers.get("X-API-Key", "")
        if key == "key-clerk":
            return ("alice", "clerk")
        if key == "key-approver":
            return ("bob", "approver")
        self._problem(401, "missing or invalid API key", path)
        return None

    def do_GET(self) -> None:
        path = self.path.split("?", 1)[0]
        if path == "/readyz":
            self._send_json(200, {"status": "ready"})
        elif path == "/me":
            ctx = self._auth(path)
            if ctx is None:
                return
            self._send_json(200, {"user": ctx[0], "role": ctx[1]})
        else:
            self._send_json(404, {"error": "not_found"})

    def do_POST(self) -> None:
        path = self.path.split("?", 1)[0]
        if path.startswith("/expenses/") and path.endswith("/approve"):
            ctx = self._auth(path)
            if ctx is None:
                return
            if ctx[1] != "approver":
                self._problem(403, "requires role approver", path)
                return
            exp_id = path[len("/expenses/") : -len("/approve")]
            self._send_json(200, {"approved": exp_id, "by": ctx[0]})
        else:
            self._send_json(404, {"error": "not_found"})


def main() -> None:
    port = int(os.environ.get("PORT") or "8080")
    ThreadingHTTPServer(("127.0.0.1", port), GuardHandler).serve_forever()


if __name__ == "__main__":
    main()
