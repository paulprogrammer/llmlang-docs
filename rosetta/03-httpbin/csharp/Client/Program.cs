using System.Text;
using System.Text.Json;

static void Fail(string msg)
{
    Console.Error.WriteLine($"FAIL: {msg}");
    Environment.Exit(1);
}

static async Task<(int Status, string Body)> SendAsync(
    HttpClient http, HttpMethod method, string url,
    Dictionary<string, string>? headers = null, string? body = null)
{
    using var req = new HttpRequestMessage(method, url);
    if (headers != null)
    {
        foreach (var kv in headers)
        {
            req.Headers.TryAddWithoutValidation(kv.Key, kv.Value);
        }
    }
    if (body != null)
    {
        req.Content = new StringContent(body, Encoding.UTF8, "text/plain");
    }
    using var res = await http.SendAsync(req);
    return ((int)res.StatusCode, await res.Content.ReadAsStringAsync());
}

var baseUrl = Environment.GetEnvironmentVariable("BASE_URL");
if (string.IsNullOrEmpty(baseUrl)) baseUrl = "http://127.0.0.1:8080";

using var http = new HttpClient();

{
    var (s, b) = await SendAsync(http, HttpMethod.Get, $"{baseUrl}/livez");
    using var doc = JsonDocument.Parse(b);
    if (s != 200 || doc.RootElement.GetProperty("status").GetString() != "live") Fail("GET /livez");
}
{
    var (s, b) = await SendAsync(http, HttpMethod.Get, $"{baseUrl}/readyz");
    using var doc = JsonDocument.Parse(b);
    if (s != 200 || doc.RootElement.GetProperty("status").GetString() != "ready") Fail("GET /readyz");
}
{
    var (s, b) = await SendAsync(http, HttpMethod.Get, $"{baseUrl}/get", new() { ["X-Test-Header"] = "rosetta-ok" });
    using var doc = JsonDocument.Parse(b);
    var r = doc.RootElement;
    if (s != 200 || r.GetProperty("method").GetString() != "GET" || r.GetProperty("path").GetString() != "/get" || r.GetProperty("header").GetString() != "rosetta-ok")
        Fail("GET /get");
}
{
    var (s, b) = await SendAsync(http, HttpMethod.Post, $"{baseUrl}/post", null, "hello-httpbin");
    using var doc = JsonDocument.Parse(b);
    var r = doc.RootElement;
    if (s != 200 || r.GetProperty("method").GetString() != "POST" || r.GetProperty("data").GetString() != "hello-httpbin" || r.GetProperty("length").GetInt32() != 13)
        Fail("POST /post");
}
{
    var (s, b) = await SendAsync(http, HttpMethod.Put, $"{baseUrl}/put", null, "updated-payload");
    using var doc = JsonDocument.Parse(b);
    var r = doc.RootElement;
    if (s != 200 || r.GetProperty("method").GetString() != "PUT" || r.GetProperty("data").GetString() != "updated-payload" || r.GetProperty("length").GetInt32() != 15)
        Fail("PUT /put");
}
{
    var (s, b) = await SendAsync(http, HttpMethod.Delete, $"{baseUrl}/delete");
    using var doc = JsonDocument.Parse(b);
    var r = doc.RootElement;
    if (s != 200 || r.GetProperty("method").GetString() != "DELETE" || r.GetProperty("path").GetString() != "/delete")
        Fail("DELETE /delete");
}
{
    var (s, b) = await SendAsync(http, HttpMethod.Get, $"{baseUrl}/status/201");
    using var doc = JsonDocument.Parse(b);
    if (s != 201 || doc.RootElement.GetProperty("status").GetInt32() != 201) Fail("GET /status/201");
}
{
    var (s, b) = await SendAsync(http, HttpMethod.Get, $"{baseUrl}/status/418");
    using var doc = JsonDocument.Parse(b);
    if (s != 418 || doc.RootElement.GetProperty("status").GetInt32() != 418) Fail("GET /status/418");
}
{
    var (s, b) = await SendAsync(http, HttpMethod.Get, $"{baseUrl}/headers", new() { ["Authorization"] = "Bearer tok-42", ["X-Custom"] = "val-99" });
    using var doc = JsonDocument.Parse(b);
    var r = doc.RootElement;
    if (s != 200 || r.GetProperty("authorization").GetString() != "Bearer tok-42" || r.GetProperty("x_custom").GetString() != "val-99")
        Fail("GET /headers");
}
{
    var (s, b) = await SendAsync(http, HttpMethod.Get, $"{baseUrl}/base64/SGVsbG8gaHR0cGJpbg==");
    if (s != 200 || b != "Hello httpbin") Fail("GET /base64");
}
{
    var (s, b) = await SendAsync(http, HttpMethod.Get, $"{baseUrl}/anything/item-7", new() { ["X-Trace"] = "tr-123" });
    using var doc = JsonDocument.Parse(b);
    var r = doc.RootElement;
    if (s != 200 || r.GetProperty("id").GetString() != "item-7" || r.GetProperty("x_trace").GetString() != "tr-123")
        Fail("GET /anything");
}
{
    var (s, b) = await SendAsync(http, HttpMethod.Get, $"{baseUrl}/no-such-route");
    using var doc = JsonDocument.Parse(b);
    if (s != 404 || doc.RootElement.GetProperty("error").GetString() != "not_found") Fail("GET /no-such-route");
}

Console.WriteLine("OK 12/12");
