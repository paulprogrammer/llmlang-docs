package main

import (
	"context"
	"encoding/json"
	"log"
	"net/http"
	"os"
	"strings"
)

type ctxKey string

const (
	ctxUser ctxKey = "user"
	ctxRole ctxKey = "role"
)

func writeJSON(w http.ResponseWriter, status int, ct string, v any) {
	w.Header().Set("Content-Type", ct)
	w.WriteHeader(status)
	_ = json.NewEncoder(w).Encode(v)
}

func writeProblem(w http.ResponseWriter, status int, detail, instance string) {
	writeJSON(w, status, "application/problem+json", map[string]any{
		"type":     "about:blank",
		"title":    http.StatusText(status),
		"status":   status,
		"detail":   detail,
		"instance": instance,
	})
}

func authGuard(next http.Handler) http.Handler {
	return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		var user, role string
		switch r.Header.Get("X-API-Key") {
		case "key-clerk":
			user, role = "alice", "clerk"
		case "key-approver":
			user, role = "bob", "approver"
		default:
			writeProblem(w, http.StatusUnauthorized, "missing or invalid API key", r.URL.Path)
			return
		}
		ctx := context.WithValue(r.Context(), ctxUser, user)
		ctx = context.WithValue(ctx, ctxRole, role)
		next.ServeHTTP(w, r.WithContext(ctx))
	})
}

func roleGuard(wanted string, next http.Handler) http.Handler {
	return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		role, _ := r.Context().Value(ctxRole).(string)
		if role != wanted {
			writeProblem(w, http.StatusForbidden, "requires role "+wanted, r.URL.Path)
			return
		}
		next.ServeHTTP(w, r)
	})
}

func main() {
	port := os.Getenv("PORT")
	if port == "" {
		port = "8080"
	}

	meHandler := authGuard(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		writeJSON(w, http.StatusOK, "application/json", map[string]string{
			"user": r.Context().Value(ctxUser).(string),
			"role": r.Context().Value(ctxRole).(string),
		})
	}))

	approveHandler := authGuard(roleGuard("approver", http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		rest := strings.TrimPrefix(r.URL.Path, "/expenses/")
		id := strings.TrimSuffix(rest, "/approve")
		writeJSON(w, http.StatusOK, "application/json", map[string]string{
			"approved": id,
			"by":       r.Context().Value(ctxUser).(string),
		})
	})))

	mux := http.NewServeMux()
	mux.HandleFunc("/readyz", func(w http.ResponseWriter, r *http.Request) {
		writeJSON(w, http.StatusOK, "application/json", map[string]string{"status": "ready"})
	})
	mux.Handle("/me", meHandler)
	mux.HandleFunc("/expenses/", func(w http.ResponseWriter, r *http.Request) {
		if r.Method == http.MethodPost && strings.HasSuffix(r.URL.Path, "/approve") {
			approveHandler.ServeHTTP(w, r)
			return
		}
		writeJSON(w, http.StatusNotFound, "application/json", map[string]string{"error": "not_found"})
	})
	mux.HandleFunc("/", func(w http.ResponseWriter, r *http.Request) {
		writeJSON(w, http.StatusNotFound, "application/json", map[string]string{"error": "not_found"})
	})

	log.Fatal(http.ListenAndServe("127.0.0.1:"+port, mux))
}
