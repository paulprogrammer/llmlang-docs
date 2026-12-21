import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.util.Map;
import java.util.regex.Matcher;
import java.util.regex.Pattern;

public class Client {
    private static void fail(String msg) {
        System.err.println("FAIL: " + msg);
        System.exit(1);
    }

    private static HttpResponse<String> send(HttpClient http, String method, String url, Map<String, String> headers, String body) throws Exception {
        HttpRequest.Builder b = HttpRequest.newBuilder().uri(URI.create(url));
        for (Map.Entry<String, String> e : headers.entrySet()) {
            b.header(e.getKey(), e.getValue());
        }
        HttpRequest.BodyPublisher pub = body == null
                ? HttpRequest.BodyPublishers.noBody()
                : HttpRequest.BodyPublishers.ofString(body);
        b.method(method, pub);
        return http.send(b.build(), HttpResponse.BodyHandlers.ofString());
    }

    private static String jsonStr(String json, String key) {
        Matcher m = Pattern.compile("\"" + Pattern.quote(key) + "\"\\s*:\\s*\"([^\"]*)\"").matcher(json);
        return m.find() ? m.group(1) : "";
    }

    private static int jsonInt(String json, String key) {
        Matcher m = Pattern.compile("\"" + Pattern.quote(key) + "\"\\s*:\\s*(-?\\d+)").matcher(json);
        return m.find() ? Integer.parseInt(m.group(1)) : -1;
    }

    public static void main(String[] args) throws Exception {
        String base = System.getenv("BASE_URL");
        if (base == null || base.isEmpty()) base = "http://127.0.0.1:8080";

        HttpClient http = HttpClient.newHttpClient();

        HttpResponse<String> r;
        r = send(http, "GET", base + "/livez", Map.of(), null);
        if (r.statusCode() != 200 || !jsonStr(r.body(), "status").equals("live")) fail("GET /livez");

        r = send(http, "GET", base + "/readyz", Map.of(), null);
        if (r.statusCode() != 200 || !jsonStr(r.body(), "status").equals("ready")) fail("GET /readyz");

        r = send(http, "GET", base + "/get", Map.of("X-Test-Header", "rosetta-ok"), null);
        if (r.statusCode() != 200 || !jsonStr(r.body(), "method").equals("GET")
                || !jsonStr(r.body(), "path").equals("/get")
                || !jsonStr(r.body(), "header").equals("rosetta-ok")) fail("GET /get");

        r = send(http, "POST", base + "/post", Map.of("Content-Type", "text/plain"), "hello-httpbin");
        if (r.statusCode() != 200 || !jsonStr(r.body(), "method").equals("POST")
                || !jsonStr(r.body(), "data").equals("hello-httpbin")
                || jsonInt(r.body(), "length") != 13) fail("POST /post");

        r = send(http, "PUT", base + "/put", Map.of("Content-Type", "text/plain"), "updated-payload");
        if (r.statusCode() != 200 || !jsonStr(r.body(), "method").equals("PUT")
                || !jsonStr(r.body(), "data").equals("updated-payload")
                || jsonInt(r.body(), "length") != 15) fail("PUT /put");

        r = send(http, "DELETE", base + "/delete", Map.of(), null);
        if (r.statusCode() != 200 || !jsonStr(r.body(), "method").equals("DELETE")
                || !jsonStr(r.body(), "path").equals("/delete")) fail("DELETE /delete");

        r = send(http, "GET", base + "/status/201", Map.of(), null);
        if (r.statusCode() != 201 || jsonInt(r.body(), "status") != 201) fail("GET /status/201");

        r = send(http, "GET", base + "/status/418", Map.of(), null);
        if (r.statusCode() != 418 || jsonInt(r.body(), "status") != 418) fail("GET /status/418");

        r = send(http, "GET", base + "/headers", Map.of("Authorization", "Bearer tok-42", "X-Custom", "val-99"), null);
        if (r.statusCode() != 200 || !jsonStr(r.body(), "authorization").equals("Bearer tok-42")
                || !jsonStr(r.body(), "x_custom").equals("val-99")) fail("GET /headers");

        r = send(http, "GET", base + "/base64/SGVsbG8gaHR0cGJpbg==", Map.of(), null);
        if (r.statusCode() != 200 || !r.body().equals("Hello httpbin")) fail("GET /base64");

        r = send(http, "GET", base + "/anything/item-7", Map.of("X-Trace", "tr-123"), null);
        if (r.statusCode() != 200 || !jsonStr(r.body(), "id").equals("item-7")
                || !jsonStr(r.body(), "x_trace").equals("tr-123")) fail("GET /anything");

        r = send(http, "GET", base + "/no-such-route", Map.of(), null);
        if (r.statusCode() != 404 || !jsonStr(r.body(), "error").equals("not_found")) fail("GET /no-such-route");

        System.out.println("OK 12/12");
    }
}
