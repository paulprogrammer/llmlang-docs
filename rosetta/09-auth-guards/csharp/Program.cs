using System.Net;
using System.Text;
using System.Text.Json;

static void WriteJson(HttpListenerResponse res, int status, object payload, string ct = "application/json")
{
    var bytes = Encoding.UTF8.GetBytes(JsonSerializer.Serialize(payload));
    res.StatusCode = status;
    res.ContentType = ct;
    res.ContentLength64 = bytes.Length;
    res.OutputStream.Write(bytes, 0, bytes.Length);
    res.OutputStream.Close();
}

static void WriteProblem(HttpListenerResponse res, int status, string detail, string instance)
{
    var title = status == 401 ? "Unauthorized" : status == 403 ? "Forbidden" : "Error";
    WriteJson(res, status, new { type = "about:blank", title, status, detail, instance }, "application/problem+json");
}

static (string User, string Role)? Auth(HttpListenerRequest req, HttpListenerResponse res, string path)
{
    return req.Headers["X-API-Key"] switch
    {
        "key-clerk" => ("alice", "clerk"),
        "key-approver" => ("bob", "approver"),
        _ => FailAuth(res, path)
    };
}

static (string User, string Role)? FailAuth(HttpListenerResponse res, string path)
{
    WriteProblem(res, 401, "missing or invalid API key", path);
    return null;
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

    if (method == "GET" && path == "/readyz")
    {
        WriteJson(res, 200, new { status = "ready" });
    }
    else if (method == "GET" && path == "/me")
    {
        var user = Auth(req, res, path);
        if (user is null) continue;
        WriteJson(res, 200, new { user = user.Value.User, role = user.Value.Role });
    }
    else if (method == "POST" && path.StartsWith("/expenses/") && path.EndsWith("/approve"))
    {
        var user = Auth(req, res, path);
        if (user is null) continue;
        if (user.Value.Role != "approver")
        {
            WriteProblem(res, 403, "requires role approver", path);
            continue;
        }
        var id = path["/expenses/".Length..^"/approve".Length];
        WriteJson(res, 200, new { approved = id, by = user.Value.User });
    }
    else
    {
        WriteJson(res, 404, new { error = "not_found" });
    }
}
