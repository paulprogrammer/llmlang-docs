const base = process.env.BASE_URL || "http://127.0.0.1:8080";

function fail(msg) {
  console.error(`FAIL: ${msg}`);
  process.exit(1);
}

async function req(method, path, headers = {}, body = undefined) {
  const res = await fetch(`${base}${path}`, { method, headers, body });
  const text = await res.text();
  return { status: res.status, text };
}

{
  const r = await req("GET", "/livez");
  if (r.status !== 200 || JSON.parse(r.text).status !== "live") fail("GET /livez");
}
{
  const r = await req("GET", "/readyz");
  if (r.status !== 200 || JSON.parse(r.text).status !== "ready") fail("GET /readyz");
}
{
  const r = await req("GET", "/get", { "X-Test-Header": "rosetta-ok" });
  const j = JSON.parse(r.text);
  if (r.status !== 200 || j.method !== "GET" || j.path !== "/get" || j.header !== "rosetta-ok") {
    fail("GET /get");
  }
}
{
  const r = await req("POST", "/post", { "Content-Type": "text/plain" }, "hello-httpbin");
  const j = JSON.parse(r.text);
  if (r.status !== 200 || j.method !== "POST" || j.data !== "hello-httpbin" || j.length !== 13) {
    fail("POST /post");
  }
}
{
  const r = await req("PUT", "/put", { "Content-Type": "text/plain" }, "updated-payload");
  const j = JSON.parse(r.text);
  if (r.status !== 200 || j.method !== "PUT" || j.data !== "updated-payload" || j.length !== 15) {
    fail("PUT /put");
  }
}
{
  const r = await req("DELETE", "/delete");
  const j = JSON.parse(r.text);
  if (r.status !== 200 || j.method !== "DELETE" || j.path !== "/delete") fail("DELETE /delete");
}
{
  const r = await req("GET", "/status/201");
  if (r.status !== 201 || JSON.parse(r.text).status !== 201) fail("GET /status/201");
}
{
  const r = await req("GET", "/status/418");
  if (r.status !== 418 || JSON.parse(r.text).status !== 418) fail("GET /status/418");
}
{
  const r = await req("GET", "/headers", {
    Authorization: "Bearer tok-42",
    "X-Custom": "val-99",
  });
  const j = JSON.parse(r.text);
  if (r.status !== 200 || j.authorization !== "Bearer tok-42" || j.x_custom !== "val-99") {
    fail("GET /headers");
  }
}
{
  const r = await req("GET", "/base64/SGVsbG8gaHR0cGJpbg==");
  if (r.status !== 200 || r.text !== "Hello httpbin") fail("GET /base64");
}
{
  const r = await req("GET", "/anything/item-7", { "X-Trace": "tr-123" });
  const j = JSON.parse(r.text);
  if (r.status !== 200 || j.id !== "item-7" || j.x_trace !== "tr-123") fail("GET /anything");
}
{
  const r = await req("GET", "/no-such-route");
  if (r.status !== 404 || JSON.parse(r.text).error !== "not_found") fail("GET /no-such-route");
}

console.log("OK 12/12");
