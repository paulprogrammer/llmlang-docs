import com.sun.net.httpserver.HttpExchange;
import com.sun.net.httpserver.HttpServer;
import java.io.IOException;
import java.io.OutputStream;
import java.net.InetSocketAddress;
import java.nio.charset.StandardCharsets;
import java.util.concurrent.Executors;

public class Main {
    record Principal(String user, String role) {}

    private static void send(HttpExchange ex, int status, String ct, String json) throws IOException {
        byte[] body = json.getBytes(StandardCharsets.UTF_8);
        ex.getResponseHeaders().set("Content-Type", ct);
        ex.sendResponseHeaders(status, body.length);
        try (OutputStream os = ex.getResponseBody()) {
            os.write(body);
        }
    }

    private static void sendProblem(HttpExchange ex, int status, String detail, String instance) throws IOException {
        String title = status == 401 ? "Unauthorized" : status == 403 ? "Forbidden" : "Error";
        String json = "{\"type\":\"about:blank\",\"title\":\"" + title + "\",\"status\":" + status
                + ",\"detail\":\"" + detail + "\",\"instance\":\"" + instance + "\"}";
        send(ex, status, "application/problem+json", json);
    }

    private static Principal auth(HttpExchange ex, String path) throws IOException {
        String key = ex.getRequestHeaders().getFirst("X-API-Key");
        if ("key-clerk".equals(key)) return new Principal("alice", "clerk");
        if ("key-approver".equals(key)) return new Principal("bob", "approver");
        sendProblem(ex, 401, "missing or invalid API key", path);
        return null;
    }

    public static void main(String[] args) throws Exception {
        String portStr = System.getenv("PORT");
        int port = (portStr == null || portStr.isEmpty()) ? 8080 : Integer.parseInt(portStr);

        HttpServer server = HttpServer.create(new InetSocketAddress("127.0.0.1", port), 0);
        server.setExecutor(Executors.newVirtualThreadPerTaskExecutor());
        server.createContext("/", ex -> {
            String method = ex.getRequestMethod();
            String path = ex.getRequestURI().getPath();

            if (method.equals("GET") && path.equals("/readyz")) {
                send(ex, 200, "application/json", "{\"status\":\"ready\"}");
            } else if (method.equals("GET") && path.equals("/me")) {
                Principal p = auth(ex, path);
                if (p == null) return;
                send(ex, 200, "application/json", "{\"user\":\"" + p.user() + "\",\"role\":\"" + p.role() + "\"}");
            } else if (method.equals("POST") && path.startsWith("/expenses/") && path.endsWith("/approve")) {
                Principal p = auth(ex, path);
                if (p == null) return;
                if (!p.role().equals("approver")) {
                    sendProblem(ex, 403, "requires role approver", path);
                    return;
                }
                String id = path.substring("/expenses/".length(), path.length() - "/approve".length());
                send(ex, 200, "application/json", "{\"approved\":\"" + id + "\",\"by\":\"" + p.user() + "\"}");
            } else {
                send(ex, 404, "application/json", "{\"error\":\"not_found\"}");
            }
        });
        server.start();
    }
}
