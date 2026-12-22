# 09-auth-guards

Composable HTTP authentication and role-authorization middleware with RFC 9457 (`application/problem+json`) denials across all six Rosetta languages. Demonstrates `llmlang`'s declarative `M "guard"` stacking, typed request context (`set_ctx_str` / `ctx_str`), and built-in RFC 9457 `guard_deny` against idiomatic middleware implementations in Go, Python, Node.js, C#, and Java.

## Contract (`PORT` env var, default `8080`)

### Guards
1. **`auth`**: Reads `X-API-Key`:
   - `"key-clerk"` -> sets `user="alice"`, `role="clerk"`.
   - `"key-approver"` -> sets `user="bob"`, `role="approver"`.
   - Otherwise -> `401`, `Content-Type: application/problem+json`, `{"type":"about:blank","title":"Unauthorized","status":401,"detail":"unauthorized","instance":"<path>"}` (internal details are redacted from the wire response per `llmlang 1.1.0` default guard hardening).
2. **`role:<required>`**: Reads `role` from request context:
   - Matches `<required>` -> allows.
   - Otherwise -> `403`, `Content-Type: application/problem+json`, `{"type":"about:blank","title":"Forbidden","status":403,"detail":"forbidden","instance":"<path>"}`.

### Routes
- `GET /readyz` (public) -> `200`, `{"status":"ready"}`
- `GET /me` (`auth`) -> `200`, `{"user":"<user>","role":"<role>"}`
- `POST /expenses/:id/approve` (`auth`, `role:approver`) -> `200`, `{"approved":"<id>","by":"<user>"}`
- Fallback -> `404`, `{"error":"not_found"}`

## Verification

```bash
./spec/test.sh
```
