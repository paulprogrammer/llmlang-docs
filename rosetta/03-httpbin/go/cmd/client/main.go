package main

import (
	"encoding/json"
	"fmt"
	"io"
	"net/http"
	"os"
	"strings"
)

func doReq(client *http.Client, method, url string, headers map[string]string, body string) (int, string, error) {
	var bodyReader io.Reader
	if body != "" {
		bodyReader = strings.NewReader(body)
	}
	req, err := http.NewRequest(method, url, bodyReader)
	if err != nil {
		return 0, "", err
	}
	for k, v := range headers {
		req.Header.Set(k, v)
	}
	resp, err := client.Do(req)
	if err != nil {
		return 0, "", err
	}
	defer resp.Body.Close()
	b, err := io.ReadAll(resp.Body)
	return resp.StatusCode, string(b), err
}

func fail(msg string) {
	fmt.Fprintf(os.Stderr, "FAIL: %s\n", msg)
	os.Exit(1)
}

func mustJSON(body string, ctx string) map[string]any {
	var m map[string]any
	if err := json.Unmarshal([]byte(body), &m); err != nil {
		fail(ctx + ": invalid json: " + err.Error())
	}
	return m
}

func main() {
	base := os.Getenv("BASE_URL")
	if base == "" {
		base = "http://127.0.0.1:8080"
	}
	client := &http.Client{}

	// 1. /livez
	if code, body, err := doReq(client, "GET", base+"/livez", nil, ""); err != nil || code != 200 || mustJSON(body, "livez")["status"] != "live" {
		fail("GET /livez")
	}
	// 2. /readyz
	if code, body, err := doReq(client, "GET", base+"/readyz", nil, ""); err != nil || code != 200 || mustJSON(body, "readyz")["status"] != "ready" {
		fail("GET /readyz")
	}
	// 3. /get
	if code, body, err := doReq(client, "GET", base+"/get", map[string]string{"X-Test-Header": "rosetta-ok"}, ""); err != nil || code != 200 {
		fail("GET /get status")
	} else {
		m := mustJSON(body, "get")
		if m["method"] != "GET" || m["path"] != "/get" || m["header"] != "rosetta-ok" {
			fail("GET /get body")
		}
	}
	// 4. /post
	if code, body, err := doReq(client, "POST", base+"/post", map[string]string{"Content-Type": "text/plain"}, "hello-httpbin"); err != nil || code != 200 {
		fail("POST /post status")
	} else {
		m := mustJSON(body, "post")
		if m["method"] != "POST" || m["data"] != "hello-httpbin" || m["length"] != float64(13) {
			fail("POST /post body")
		}
	}
	// 5. /put
	if code, body, err := doReq(client, "PUT", base+"/put", map[string]string{"Content-Type": "text/plain"}, "updated-payload"); err != nil || code != 200 {
		fail("PUT /put status")
	} else {
		m := mustJSON(body, "put")
		if m["method"] != "PUT" || m["data"] != "updated-payload" || m["length"] != float64(15) {
			fail("PUT /put body")
		}
	}
	// 6. /delete
	if code, body, err := doReq(client, "DELETE", base+"/delete", nil, ""); err != nil || code != 200 {
		fail("DELETE /delete status")
	} else {
		m := mustJSON(body, "delete")
		if m["method"] != "DELETE" || m["path"] != "/delete" {
			fail("DELETE /delete body")
		}
	}
	// 7. /status/201
	if code, body, err := doReq(client, "GET", base+"/status/201", nil, ""); err != nil || code != 201 || mustJSON(body, "201")["status"] != float64(201) {
		fail("GET /status/201")
	}
	// 8. /status/418
	if code, body, err := doReq(client, "GET", base+"/status/418", nil, ""); err != nil || code != 418 || mustJSON(body, "418")["status"] != float64(418) {
		fail("GET /status/418")
	}
	// 9. /headers
	if code, body, err := doReq(client, "GET", base+"/headers", map[string]string{"Authorization": "Bearer tok-42", "X-Custom": "val-99"}, ""); err != nil || code != 200 {
		fail("GET /headers status")
	} else {
		m := mustJSON(body, "headers")
		if m["authorization"] != "Bearer tok-42" || m["x_custom"] != "val-99" {
			fail("GET /headers body")
		}
	}
	// 10. /base64
	if code, body, err := doReq(client, "GET", base+"/base64/SGVsbG8gaHR0cGJpbg==", nil, ""); err != nil || code != 200 || body != "Hello httpbin" {
		fail("GET /base64")
	}
	// 11. /anything/item-7
	if code, body, err := doReq(client, "GET", base+"/anything/item-7", map[string]string{"X-Trace": "tr-123"}, ""); err != nil || code != 200 {
		fail("GET /anything status")
	} else {
		m := mustJSON(body, "anything")
		if m["id"] != "item-7" || m["x_trace"] != "tr-123" {
			fail("GET /anything body")
		}
	}
	// 12. 404
	if code, body, err := doReq(client, "GET", base+"/no-such-route", nil, ""); err != nil || code != 404 || mustJSON(body, "404")["error"] != "not_found" {
		fail("GET /no-such-route")
	}

	fmt.Println("OK 12/12")
}
