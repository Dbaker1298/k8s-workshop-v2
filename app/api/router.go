package main

import (
	"context"
	"encoding/json"
	"log"
	"net/http"
	"time"
)

// servedBy is the identity of whatever answered a request: a replica under
// Kubernetes, a container under compose. The same three fields come back from both.
type servedBy struct {
	Replica string `json:"replica"`
	Node    string `json:"node"`
	Version string `json:"version"`
}

func newRouter(id servedBy, hits *hitStore, beats *heartbeatStore) http.Handler {
	mux := http.NewServeMux()
	mux.HandleFunc("GET /api/served-by", func(w http.ResponseWriter, r *http.Request) {
		total, err := hits.record(r.Context(), id)
		if err != nil {
			log.Print(err)
			writeJSON(w, http.StatusServiceUnavailable, map[string]any{"served_by": id, "error": "Db unavailable"})
			return
		}
		writeJSON(w, http.StatusOK, map[string]any{"served_by": id, "hits": total})
	})
	// Worker has no listener, so the dashboard learns it is alive from here. Reading
	// heartbeats records no hit: only asking who is serving counts as one.
	mux.HandleFunc("GET /api/heartbeats", func(w http.ResponseWriter, r *http.Request) {
		recent, err := beats.recent(r.Context())
		if err != nil {
			log.Print(err)
			writeJSON(w, http.StatusServiceUnavailable, map[string]string{"error": "Db unavailable"})
			return
		}
		writeJSON(w, http.StatusOK, map[string]any{"heartbeats": recent})
	})
	// Healthy means able to serve: a replica that cannot reach Db reports unhealthy,
	// so later a readiness probe takes it out of its Kubernetes Service.
	mux.HandleFunc("GET /healthz", func(w http.ResponseWriter, r *http.Request) {
		ctx, cancel := context.WithTimeout(r.Context(), healthzTimeout)
		defer cancel()
		if err := hits.ping(ctx); err != nil {
			log.Print(err)
			writeJSON(w, http.StatusServiceUnavailable, map[string]string{"status": "Db unavailable"})
			return
		}
		writeJSON(w, http.StatusOK, map[string]string{"status": "ok"})
	})
	return mux
}

// healthzTimeout bounds /healthz's question to Db within a probe's default
// one-second timeout. A Db that never answers, such as a Kubernetes Service with
// no ready pod, then gets 503 from /healthz, and not a probe that timed out.
const healthzTimeout = 500 * time.Millisecond

func writeJSON(w http.ResponseWriter, status int, body any) {
	w.Header().Set("Content-Type", "application/json")
	w.WriteHeader(status)
	// The status line is already sent, so a failed write can only be logged.
	if err := json.NewEncoder(w).Encode(body); err != nil {
		log.Printf("write response: %v", err)
	}
}
