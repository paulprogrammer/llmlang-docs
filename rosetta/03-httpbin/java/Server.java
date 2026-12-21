import com.sun.net.httpserver.HttpExchange;
import com.sun.net.httpserver.HttpServer;
import java.io.IOException;
import java.io.OutputStream;
import java.net.InetSocketAddress;
import java.nio.charset.StandardCharsets;
import java.util.Base64;
import java.util.concurrent.Executors;

public class Server {
    private static String jsonEscape(String s) {
        if (s == null) return "";
        return s.replace("\\", "\\\\")
                .replace("\"", "\\\"")
                .replace("\n", "\\n")
                .replace("\r", "\\r")
                .replace("\t", "\\t");
    }

    private static void send(HttpExchange ex, int status, String contentType, byte[] body) throws IOException {
        ex.getResponseHeaders().set("Content-Type", contentType);
        ex.sendResponseHeaders(status, body.length);
        try (OutputStream os = ex.getResponseBody()) {
            os.write(body);
        }
    }

    private static void sendJson(HttpExchange ex, int status, String json) throws IOException {
        send(ex, status, "application/json", json.getBytes(StandardCharsets.UTF_8));
    }

    private static String headerOrEmpty(HttpExchange ex, String name) {
        String v = ex.getRequestHeaders().getFirst(name);
        return v == null ? "" : v;
    }

    public static void main(String[] args) throws Exception {
        String portStr = System.getenv("PORT");
        int port = (portStr == null || portStr.isEmpty()) ? 8080 : Integer.parseInt(portStr);

        HttpServer server = HttpServer.create(new InetSocketAddress("127.0.0.1", port), 0);
        server.setExecutor(Executors.newVirtualThreadPerTaskExecutor());
        server.createContext("/", ex -> {
            String method = ex.getRequestMethod();
            String path = ex.getRequestURI().getPath();

            if (method.equals("GET") && path.equals("/livez")) {
                sendJson(ex, 200, "{\"status\":\"live\"}");
            } else if (method.equals("GET") && path.equals("/readyz")) {
                sendJson(ex, 200, "{\"status\":\"ready\"}");
            } else if (method.equals("GET") && path.equals("/get")) {
                String h = jsonEscape(headerOrEmpty(ex, "X-Test-Header"));
                sendJson(ex, 200, "{\"method\":\"GET\",\"path\":\"/get\",\"header\":\"" + h + "\"}");
            } else if (method.equals("POST") && path.equals("/post")) {
                byte[] body = ex.getRequestBody().readAllBytes();
                String text = jsonEscape(new String(body, StandardCharsets.UTF_8));
                sendJson(ex, 200, "{\"method\":\"POST\",\"path\":\"/post\",\"data\":\"" + text + "\",\"length\":" + body.length + "}");
            } else if (method.equals("PUT") && path.equals("/put")) {
                byte[] body = ex.getRequestBody().readAllBytes();
                String text = jsonEscape(new String(body, StandardCharsets.UTF_8));
                sendJson(ex, 200, "{\"method\":\"PUT\",\"path\":\"/put\",\"data\":\"" + text + "\",\"length\":" + body.length + "}");
            } else if (method.equals("DELETE") && path.equals("/delete")) {
                sendJson(ex, 200, "{\"method\":\"DELETE\",\"path\":\"/delete\"}");
            } else if (method.equals("GET") && path.startsWith("/status/")) {
                String raw = path.substring("/status/".length());
                try {
                    int code = Integer.parseInt(raw);
                    if (code >= 200 && code <= 599) {
                        sendJson(ex, code, "{\"status\":" + code + "}");
                        return;
                    }
                } catch (NumberFormatException ignored) {}
                sendJson(ex, 400, "{\"status\":400}");
            } else if (method.equals("GET") && path.equals("/headers")) {
                String auth = jsonEscape(headerOrEmpty(ex, "Authorization"));
                String custom = jsonEscape(headerOrEmpty(ex, "X-Custom"));
                sendJson(ex, 200, "{\"authorization\":\"" + auth + "\",\"x_custom\":\"" + custom + "\"}");
            } else if (method.equals("GET") && path.startsWith("/base64/")) {
                String val = path.substring("/base64/".length());
                try {
                    byte[] dec = Base64.getDecoder().decode(val);
                    send(ex, 200, "text/plain", dec);
                } catch (IllegalArgumentException e) {
                    send(ex, 400, "text/plain", "invalid base64".getBytes(StandardCharsets.UTF_8));
                }
            } else if (method.equals("GET") && path.startsWith("/anything/")) {
                String id = jsonEscape(path.substring("/anything/".length()));
                String trace = jsonEscape(headerOrEmpty(ex, "X-Trace"));
                sendJson(ex, 200, "{\"method\":\"GET\",\"id\":\"" + id + "\",\"x_trace\":\"" + trace + "\"}");
            } else {
                sendJson(ex, 404, "{\"error\":\"not_found\"}");
            }
        });
        server.start();
    }
}
