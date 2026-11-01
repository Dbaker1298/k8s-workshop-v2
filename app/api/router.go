package main

import (
	"encoding/json"
	"log"
	"net/http"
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
		if err := hits.ping(r.Context()); err != nil {
			log.Print(err)
			writeJSON(w, http.StatusServiceUnavailable, map[string]string{"status": "Db unavailable"})
			return
		}
		writeJSON(w, http.StatusOK, map[string]string{"status": "ok"})
	})
	return mux
}

func writeJSON(w http.ResponseWriter, status int, body any) {
	w.Header().Set("Content-Type", "application/json")
	w.WriteHeader(status)
	// The status line is already sent, so a failed write can only be logged.
	if err := json.NewEncoder(w).Encode(body); err != nil {
		log.Printf("write response: %v", err)
	}
}
