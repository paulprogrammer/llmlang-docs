import json
import os
import sys
import urllib.error
import urllib.request


def request(method: str, url: str, headers: dict[str, str] | None = None, body: str = "") -> tuple[int, str]:
    data = body.encode("utf-8") if body else None
    req = urllib.request.Request(url, data=data, headers=headers or {}, method=method)
    try:
        with urllib.request.urlopen(req, timeout=5) as resp:
            return resp.status, resp.read().decode("utf-8")
    except urllib.error.HTTPError as e:
        return e.code, e.read().decode("utf-8")


def fail(msg: str) -> None:
    print(f"FAIL: {msg}", file=sys.stderr)
    sys.exit(1)


def main() -> None:
    base = os.environ.get("BASE_URL") or "http://127.0.0.1:8080"

    code, body = request("GET", f"{base}/livez")
    if code != 200 or json.loads(body).get("status") != "live":
        fail("GET /livez")

    code, body = request("GET", f"{base}/readyz")
    if code != 200 or json.loads(body).get("status") != "ready":
        fail("GET /readyz")

    code, body = request("GET", f"{base}/get", {"X-Test-Header": "rosetta-ok"})
    j = json.loads(body)
    if code != 200 or j.get("method") != "GET" or j.get("path") != "/get" or j.get("header") != "rosetta-ok":
        fail("GET /get")

    code, body = request("POST", f"{base}/post", {"Content-Type": "text/plain"}, "hello-httpbin")
    j = json.loads(body)
    if code != 200 or j.get("method") != "POST" or j.get("data") != "hello-httpbin" or j.get("length") != 13:
        fail("POST /post")

    code, body = request("PUT", f"{base}/put", {"Content-Type": "text/plain"}, "updated-payload")
    j = json.loads(body)
    if code != 200 or j.get("method") != "PUT" or j.get("data") != "updated-payload" or j.get("length") != 15:
        fail("PUT /put")

    code, body = request("DELETE", f"{base}/delete")
    j = json.loads(body)
    if code != 200 or j.get("method") != "DELETE" or j.get("path") != "/delete":
        fail("DELETE /delete")

    code, body = request("GET", f"{base}/status/201")
    if code != 201 or json.loads(body).get("status") != 201:
        fail("GET /status/201")

    code, body = request("GET", f"{base}/status/418")
    if code != 418 or json.loads(body).get("status") != 418:
        fail("GET /status/418")

    code, body = request(
        "GET",
        f"{base}/headers",
        {"Authorization": "Bearer tok-42", "X-Custom": "val-99"},
    )
    j = json.loads(body)
    if code != 200 or j.get("authorization") != "Bearer tok-42" or j.get("x_custom") != "val-99":
        fail("GET /headers")

    code, body = request("GET", f"{base}/base64/SGVsbG8gaHR0cGJpbg==")
    if code != 200 or body != "Hello httpbin":
        fail("GET /base64")

    code, body = request("GET", f"{base}/anything/item-7", {"X-Trace": "tr-123"})
    j = json.loads(body)
    if code != 200 or j.get("id") != "item-7" or j.get("x_trace") != "tr-123":
        fail("GET /anything")

    code, body = request("GET", f"{base}/no-such-route")
    if code != 404 or json.loads(body).get("error") != "not_found":
        fail("GET /no-such-route")

    print("OK 12/12")


if __name__ == "__main__":
    main()
