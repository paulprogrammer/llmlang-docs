using System.Net;
using System.Text;
using System.Text.Json;

static void WriteJson(HttpListenerResponse res, int status, object payload)
{
    var bytes = Encoding.UTF8.GetBytes(JsonSerializer.Serialize(payload));
    res.StatusCode = status;
    res.ContentType = "application/json";
    res.ContentLength64 = bytes.Length;
    res.OutputStream.Write(bytes, 0, bytes.Length);
    res.OutputStream.Close();
}

static void WriteText(HttpListenerResponse res, int status, string text)
{
    var bytes = Encoding.UTF8.GetBytes(text);
    res.StatusCode = status;
    res.ContentType = "text/plain";
    res.ContentLength64 = bytes.Length;
    res.OutputStream.Write(bytes, 0, bytes.Length);
    res.OutputStream.Close();
}

static byte[] ReadBody(HttpListenerRequest req)
{
    using var ms = new MemoryStream();
    req.InputStream.CopyTo(ms);
    return ms.ToArray();
}

var port = Environment.GetEnvironmentVariable("PORT");
if (string.IsNullOrEmpty(port)) port = "8080";

var listener = new HttpListener();
listener.Prefixes.Add($"http://127.0.0.1:{port}/");
listener.Start();

while (true)
{
    var ctx = listener.GetContext();
    var req = ctx.Request;
    var res = ctx.Response;
    var path = req.Url?.AbsolutePath ?? "/";
    var method = req.HttpMethod;

    if (method == "GET" && path == "/livez")
    {
        WriteJson(res, 200, new { status = "live" });
    }
    else if (method == "GET" && path == "/readyz")
    {
        WriteJson(res, 200, new { status = "ready" });
    }
    else if (method == "GET" && path == "/get")
    {
        WriteJson(res, 200, new { method = "GET", path = "/get", header = req.Headers["X-Test-Header"] ?? "" });
    }
    else if (method == "POST" && path == "/post")
    {
        var body = ReadBody(req);
        WriteJson(res, 200, new { method = "POST", path = "/post", data = Encoding.UTF8.GetString(body), length = body.Length });
    }
    else if (method == "PUT" && path == "/put")
    {
        var body = ReadBody(req);
        WriteJson(res, 200, new { method = "PUT", path = "/put", data = Encoding.UTF8.GetString(body), length = body.Length });
    }
    else if (method == "DELETE" && path == "/delete")
    {
        WriteJson(res, 200, new { method = "DELETE", path = "/delete" });
    }
    else if (method == "GET" && path.StartsWith("/status/"))
    {
        var raw = path["/status/".Length..];
        if (int.TryParse(raw, out var code) && code >= 200 && code <= 599)
        {
            WriteJson(res, code, new { status = code });
        }
        else
        {
            WriteJson(res, 400, new { status = 400 });
        }
    }
    else if (method == "GET" && path == "/headers")
    {
        WriteJson(res, 200, new { authorization = req.Headers["Authorization"] ?? "", x_custom = req.Headers["X-Custom"] ?? "" });
    }
    else if (method == "GET" && path.StartsWith("/base64/"))
    {
        var val = path["/base64/".Length..];
        try
        {
            var dec = Encoding.UTF8.GetString(Convert.FromBase64String(val));
            WriteText(res, 200, dec);
        }
        catch
        {
            WriteText(res, 400, "invalid base64");
        }
    }
    else if (method == "GET" && path.StartsWith("/anything/"))
    {
        var id = path["/anything/".Length..];
        WriteJson(res, 200, new { method = "GET", id, x_trace = req.Headers["X-Trace"] ?? "" });
    }
    else
    {
        WriteJson(res, 404, new { error = "not_found" });
    }
}
