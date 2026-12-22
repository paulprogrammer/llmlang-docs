import json
import os
import sys
import urllib.error
import urllib.request


def req(method: str, url: str, headers: dict[str, str] | None = None) -> tuple[int, str, str]:
    r = urllib.request.Request(url, headers=headers or {}, method=method)
    try:
        with urllib.request.urlopen(r, timeout=5) as resp:
            ct = resp.headers.get("Content-Type", "")
            return resp.status, ct, resp.read().decode("utf-8")
    except urllib.error.HTTPError as e:
        ct = e.headers.get("Content-Type", "")
        return e.code, ct, e.read().decode("utf-8")


def fail(msg: str) -> None:
    print(f"FAIL: {msg}", file=sys.stderr)
    sys.exit(1)


def main() -> None:
    base = os.environ["BASE_URL"]

    # 1. Missing API key -> 401 RFC 9457
    st, ct, body = req("GET", f"{base}/me")
    j = json.loads(body)
    if st != 401 or "application/problem+json" not in ct or j.get("status") != 401 or j.get("instance") != "/me" or j.get("detail") != "missing or invalid API key":
        fail(f"1 missing key: st={st} ct={ct} body={body}")

    # 2. Invalid API key -> 401 RFC 9457
    st, ct, body = req("POST", f"{base}/expenses/EXP-7/approve", {"X-API-Key": "bogus"})
    j = json.loads(body)
    if st != 401 or "application/problem+json" not in ct or j.get("status") != 401 or j.get("instance") != "/expenses/EXP-7/approve":
        fail(f"2 invalid key: st={st} ct={ct} body={body}")

    # 3. Clerk on /me -> 200
    st, ct, body = req("GET", f"{base}/me", {"X-API-Key": "key-clerk"})
    j = json.loads(body)
    if st != 200 or j.get("user") != "alice" or j.get("role") != "clerk":
        fail(f"3 clerk /me: st={st} body={body}")

    # 4. Clerk on /expenses/EXP-7/approve -> 403 RFC 9457
    st, ct, body = req("POST", f"{base}/expenses/EXP-7/approve", {"X-API-Key": "key-clerk"})
    j = json.loads(body)
    if st != 403 or "application/problem+json" not in ct or j.get("status") != 403 or j.get("detail") != "requires role approver" or j.get("instance") != "/expenses/EXP-7/approve":
        fail(f"4 clerk approve: st={st} ct={ct} body={body}")

    # 5. Approver on /me -> 200
    st, ct, body = req("GET", f"{base}/me", {"X-API-Key": "key-approver"})
    j = json.loads(body)
    if st != 200 or j.get("user") != "bob" or j.get("role") != "approver":
        fail(f"5 approver /me: st={st} body={body}")

    # 6. Approver on /expenses/EXP-7/approve -> 200
    st, ct, body = req("POST", f"{base}/expenses/EXP-7/approve", {"X-API-Key": "key-approver"})
    j = json.loads(body)
    if st != 200 or j.get("approved") != "EXP-7" or j.get("by") != "bob":
        fail(f"6 approver approve: st={st} body={body}")

    print("OK 6/6")


if __name__ == "__main__":
    main()
