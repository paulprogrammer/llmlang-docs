import base64
import json
import os
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer


class HttpbinHandler(BaseHTTPRequestHandler):
    def log_message(self, format: str, *args: object) -> None:
        return

    def _send_json(self, status: int, payload: dict) -> None:
        raw = json.dumps(payload, separators=(",", ":")).encode("utf-8")
        self.send_response(status)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(raw)))
        self.end_headers()
        self.wfile.write(raw)

    def _send_text(self, status: int, text: str) -> None:
        raw = text.encode("utf-8")
        self.send_response(status)
        self.send_header("Content-Type", "text/plain")
        self.send_header("Content-Length", str(len(raw)))
        self.end_headers()
        self.wfile.write(raw)

    def _read_body(self) -> bytes:
        length = int(self.headers.get("Content-Length", "0"))
        return self.rfile.read(length) if length > 0 else b""

    def do_GET(self) -> None:
        path = self.path.split("?", 1)[0]
        if path == "/livez":
            self._send_json(200, {"status": "live"})
        elif path == "/readyz":
            self._send_json(200, {"status": "ready"})
        elif path == "/get":
            self._send_json(
                200,
                {
                    "method": "GET",
                    "path": "/get",
                    "header": self.headers.get("X-Test-Header", ""),
                },
            )
        elif path == "/headers":
            self._send_json(
                200,
                {
                    "authorization": self.headers.get("Authorization", ""),
                    "x_custom": self.headers.get("X-Custom", ""),
                },
            )
        elif path.startswith("/status/"):
            raw = path[len("/status/") :]
            try:
                code = int(raw)
                if 200 <= code <= 599:
                    self._send_json(code, {"status": code})
                    return
            except ValueError:
                pass
            self._send_json(400, {"status": 400})
        elif path.startswith("/base64/"):
            val = path[len("/base64/") :]
            try:
                dec = base64.b64decode(val, validate=True).decode("utf-8")
                self._send_text(200, dec)
            except Exception:
                self._send_text(400, "invalid base64")
        elif path.startswith("/anything/"):
            item_id = path[len("/anything/") :]
            self._send_json(
                200,
                {
                    "method": "GET",
                    "id": item_id,
                    "x_trace": self.headers.get("X-Trace", ""),
                },
            )
        else:
            self._send_json(404, {"error": "not_found"})

    def do_POST(self) -> None:
        path = self.path.split("?", 1)[0]
        if path == "/post":
            body = self._read_body()
            self._send_json(
                200,
                {
                    "method": "POST",
                    "path": "/post",
                    "data": body.decode("utf-8"),
                    "length": len(body),
                },
            )
        else:
            self._send_json(404, {"error": "not_found"})

    def do_PUT(self) -> None:
        path = self.path.split("?", 1)[0]
        if path == "/put":
            body = self._read_body()
            self._send_json(
                200,
                {
                    "method": "PUT",
                    "path": "/put",
                    "data": body.decode("utf-8"),
                    "length": len(body),
                },
            )
        else:
            self._send_json(404, {"error": "not_found"})

    def do_DELETE(self) -> None:
        path = self.path.split("?", 1)[0]
        if path == "/delete":
            self._send_json(200, {"method": "DELETE", "path": "/delete"})
        else:
            self._send_json(404, {"error": "not_found"})


def main() -> None:
    port = int(os.environ.get("PORT") or "8080")
    server = ThreadingHTTPServer(("127.0.0.1", port), HttpbinHandler)
    server.serve_forever()


if __name__ == "__main__":
    main()
