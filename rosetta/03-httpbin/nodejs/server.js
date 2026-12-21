import http from "node:http";

const port = Number(process.env.PORT || "8080");

function sendJson(res, status, payload) {
  const raw = Buffer.from(JSON.stringify(payload), "utf8");
  res.writeHead(status, {
    "Content-Type": "application/json",
    "Content-Length": raw.length,
  });
  res.end(raw);
}

function sendText(res, status, text) {
  const raw = Buffer.from(text, "utf8");
  res.writeHead(status, {
    "Content-Type": "text/plain",
    "Content-Length": raw.length,
  });
  res.end(raw);
}

function readBody(req) {
  return new Promise((resolve, reject) => {
    const chunks = [];
    req.on("data", (c) => chunks.push(c));
    req.on("end", () => resolve(Buffer.concat(chunks)));
    req.on("error", reject);
  });
}

const server = http.createServer(async (req, res) => {
  const path = (req.url || "/").split("?")[0];
  const method = req.method || "GET";

  if (method === "GET" && path === "/livez") {
    return sendJson(res, 200, { status: "live" });
  }
  if (method === "GET" && path === "/readyz") {
    return sendJson(res, 200, { status: "ready" });
  }
  if (method === "GET" && path === "/get") {
    return sendJson(res, 200, {
      method: "GET",
      path: "/get",
      header: String(req.headers["x-test-header"] || ""),
    });
  }
  if (method === "POST" && path === "/post") {
    const buf = await readBody(req);
    return sendJson(res, 200, {
      method: "POST",
      path: "/post",
      data: buf.toString("utf8"),
      length: buf.length,
    });
  }
  if (method === "PUT" && path === "/put") {
    const buf = await readBody(req);
    return sendJson(res, 200, {
      method: "PUT",
      path: "/put",
      data: buf.toString("utf8"),
      length: buf.length,
    });
  }
  if (method === "DELETE" && path === "/delete") {
    return sendJson(res, 200, { method: "DELETE", path: "/delete" });
  }
  if (method === "GET" && path.startsWith("/status/")) {
    const code = Number(path.slice("/status/".length));
    if (Number.isInteger(code) && code >= 200 && code <= 599) {
      return sendJson(res, code, { status: code });
    }
    return sendJson(res, 400, { status: 400 });
  }
  if (method === "GET" && path === "/headers") {
    return sendJson(res, 200, {
      authorization: String(req.headers["authorization"] || ""),
      x_custom: String(req.headers["x-custom"] || ""),
    });
  }
  if (method === "GET" && path.startsWith("/base64/")) {
    const val = path.slice("/base64/".length);
    if (!/^[A-Za-z0-9+/=_-]+$/.test(val)) {
      return sendText(res, 400, "invalid base64");
    }
    const dec = Buffer.from(val, "base64").toString("utf8");
    return sendText(res, 200, dec);
  }
  if (method === "GET" && path.startsWith("/anything/")) {
    const id = path.slice("/anything/".length);
    return sendJson(res, 200, {
      method: "GET",
      id,
      x_trace: String(req.headers["x-trace"] || ""),
    });
  }
  return sendJson(res, 404, { error: "not_found" });
});

server.listen(port, "127.0.0.1");
