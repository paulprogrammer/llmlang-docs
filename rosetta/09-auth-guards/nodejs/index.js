import http from "node:http";

const port = Number(process.env.PORT || "8080");
const TITLES = { 401: "Unauthorized", 403: "Forbidden" };

function sendJson(res, status, payload, ct = "application/json") {
  const raw = Buffer.from(JSON.stringify(payload), "utf8");
  res.writeHead(status, { "Content-Type": ct, "Content-Length": raw.length });
  res.end(raw);
}

function sendProblem(res, status, detail, instance) {
  sendJson(
    res,
    status,
    { type: "about:blank", title: TITLES[status] || "Error", status, detail, instance },
    "application/problem+json"
  );
}

function authGuard(req, res, path) {
  const key = req.headers["x-api-key"] || "";
  if (key === "key-clerk") return { user: "alice", role: "clerk" };
  if (key === "key-approver") return { user: "bob", role: "approver" };
  sendProblem(res, 401, "missing or invalid API key", path);
  return null;
}

const server = http.createServer((req, res) => {
  const path = (req.url || "/").split("?")[0];
  const method = req.method || "GET";

  if (method === "GET" && path === "/readyz") {
    return sendJson(res, 200, { status: "ready" });
  }
  if (method === "GET" && path === "/me") {
    const ctx = authGuard(req, res, path);
    if (!ctx) return;
    return sendJson(res, 200, ctx);
  }
  if (method === "POST" && path.startsWith("/expenses/") && path.endsWith("/approve")) {
    const ctx = authGuard(req, res, path);
    if (!ctx) return;
    if (ctx.role !== "approver") {
      return sendProblem(res, 403, "requires role approver", path);
    }
    const id = path.slice("/expenses/".length, -"/approve".length);
    return sendJson(res, 200, { approved: id, by: ctx.user });
  }
  return sendJson(res, 404, { error: "not_found" });
});

server.listen(port, "127.0.0.1");
