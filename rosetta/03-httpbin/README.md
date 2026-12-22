# 03-httpbin

An `httpbin`-style HTTP inspection service paired with an automated HTTP client in each of the six Rosetta languages. Every language implements both the server and the client using only its standard library or built-in runtime components, and `spec/test.sh` exercises each server/client pair over an ephemeral userspace TCP port.

## Contract

### Server (`PORT` env var, default `8080`)

| Method & Path | Status | Content-Type | Response Body |
| --- | --- | --- | --- |
| `GET /livez` | `200` | `application/json` | `{"status":"live"}` |
| `GET /readyz` | `200` | `application/json` | `{"status":"ready"}` |
| `GET /get` | `200` | `application/json` | `{"method":"GET","path":"/get","header":"<X-Test-Header>"}` |
| `POST /post` | `200` | `application/json` | `{"method":"POST","path":"/post","data":"<body>","length":<bytes>}` |
| `PUT /put` | `200` | `application/json` | `{"method":"PUT","path":"/put","data":"<body>","length":<bytes>}` |
| `DELETE /delete` | `200` | `application/json` | `{"method":"DELETE","path":"/delete"}` |
| `GET /status/:code` | `<code>` (`200..599`, else `400`) | `application/json` | `{"status":<code>}` |
| `GET /headers` | `200` | `application/json` | `{"authorization":"<Authorization>","x_custom":"<X-Custom>"}` |
| `GET /base64/:value` | `200` (or `400` on invalid input) | `text/plain` | Base64-decoded `:value` |
| `GET /anything/:id` | `200` | `application/json` | `{"method":"GET","id":"<id>","x_trace":"<X-Trace>"}` |
| *(any other route)* | `404` | `application/json` | `{"error":"not_found"}` |

### Client (`BASE_URL` env var, default `http://127.0.0.1:8080`)

Executes 12 HTTP requests verifying every endpoint above (including `201`, `418`, `404`, header reflection, `POST`/`PUT` body echo and length, Base64 decoding, and dynamic path parameters). Prints `OK 12/12\n` to `stdout` and exits `0` on full pass; writes diagnostics to `stderr` and exits non-zero on any failure.

*(Note: As of `llmlang 1.1.0`, `lib/fetch` blocks loopback and private-network addresses by default for SSRF protection; `spec/test.sh` sets `LLM_FETCH_ALLOW_PRIVATE_NET=1` when invoking the local `llmlang` client against `127.0.0.1`.)*

## Shared Assets (`./spec/`)

- [spec/expected_stdout.txt](./spec/expected_stdout.txt): Exact expected client stdout (`OK 12/12\n`).
- [spec/test.sh](./spec/test.sh): Allocates an ephemeral userspace port, builds both server and client into a temporary directory, starts the server, waits for `/readyz`, runs the client, tears down the server, and reports compile time, run time, total time, and full deployable size.

## Verification

Run all six language pairs:

```bash
./spec/test.sh
```

Run a subset of languages or a cross-language `server:client` pair:

```bash
./spec/test.sh llmlang go
./spec/test.sh --pair llmlang:python
```
