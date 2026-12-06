package main

// Seam 2: the real API router over HTTP, backed by a real Postgres in a throwaway
// container. Nothing here fakes Db.

import (
	"context"
	"encoding/json"
	"errors"
	"fmt"
	"log"
	"net"
	"net/http"
	"net/http/httptest"
	"os"
	"sync/atomic"
	"testing"
	"time"

	"github.com/jackc/pgx/v5/pgxpool"
	"github.com/testcontainers/testcontainers-go"
	tcpostgres "github.com/testcontainers/testcontainers-go/modules/postgres"
)

var dbURL string

func TestMain(m *testing.M) {
	os.Exit(runWithDb(m))
}

func runWithDb(m *testing.M) int {
	// The image app/compose.yaml runs Db from, digest and all, so the tests run
	// against the Postgres that ships. scripts/go-test.sh sets it.
	image := os.Getenv("DB_IMAGE")
	if image == "" {
		log.Print("DB_IMAGE is not set: run the tests with task seam2")
		return 1
	}
	ctx := context.Background()
	container, err := tcpostgres.Run(ctx, image,
		tcpostgres.WithDatabase("clusterboard"),
		tcpostgres.WithUsername("clusterboard"),
		tcpostgres.WithPassword("throwaway"),
		tcpostgres.BasicWaitStrategies(),
	)
	defer func() {
		if err := testcontainers.TerminateContainer(container); err != nil {
			log.Printf("terminate Db container: %v", err)
		}
	}()
	if err != nil {
		log.Printf("start Db container: %v", err)
		return 1
	}
	dbURL, err = container.ConnectionString(ctx, "sslmode=disable")
	if err != nil {
		log.Printf("Db connection string: %v", err)
		return 1
	}
	return m.Run()
}

// newTestAPI starts API against an empty Db, as a freshly created Db would be.
func newTestAPI(t *testing.T, id servedBy) *httptest.Server {
	t.Helper()
	srv, _ := newTestAPIWithPool(t, id)
	return srv
}

func newTestAPIWithPool(t *testing.T, id servedBy) (*httptest.Server, *pgxpool.Pool) {
	t.Helper()
	ctx := context.Background()
	pool, err := pgxpool.New(ctx, dbURL)
	if err != nil {
		t.Fatal(err)
	}
	t.Cleanup(pool.Close)
	if _, err := pool.Exec(ctx, "DROP TABLE IF EXISTS hits"); err != nil {
		t.Fatal(err)
	}
	return newTestServer(t, id, pool), pool
}

// newTestServer serves API's router over pool, as main does.
func newTestServer(t *testing.T, id servedBy, pool *pgxpool.Pool) *httptest.Server {
	t.Helper()
	srv := httptest.NewServer(newRouter(id, newHitStore(pool), &heartbeatStore{pool: pool}))
	t.Cleanup(srv.Close)
	return srv
}

// servedByResponse is the wire contract as Web will read it, declared here on
// purpose rather than reusing servedBy: a renamed JSON tag in the router must fail
// this test, not silently change both sides together.
type servedByResponse struct {
	ServedBy struct {
		Replica string `json:"replica"`
		Node    string `json:"node"`
		Version string `json:"version"`
	} `json:"served_by"`
	Hits int64 `json:"hits"`
}

func getServedBy(t *testing.T, srv *httptest.Server) servedByResponse {
	t.Helper()
	res, err := http.Get(srv.URL + "/api/served-by")
	if err != nil {
		t.Fatal(err)
	}
	defer func() { _ = res.Body.Close() }()
	if res.StatusCode != http.StatusOK {
		t.Fatalf("status = %d, want 200", res.StatusCode)
	}
	if ct := res.Header.Get("Content-Type"); ct != "application/json" {
		t.Errorf("Content-Type = %q, want application/json", ct)
	}
	var body servedByResponse
	if err := json.NewDecoder(res.Body).Decode(&body); err != nil {
		t.Fatal(err)
	}
	return body
}

func TestServedByReportsTheReplicaThatAnswered(t *testing.T) {
	srv := newTestAPI(t, servedBy{Replica: "api-7d9f-x2x4q", Node: "worker-2", Version: "v2.0.0"})

	got := getServedBy(t, srv).ServedBy

	if got.Replica != "api-7d9f-x2x4q" || got.Node != "worker-2" || got.Version != "v2.0.0" {
		t.Errorf("served_by = %+v, want replica api-7d9f-x2x4q, node worker-2, version v2.0.0", got)
	}
}

func TestEachRequestRecordsAHitAndReturnsTheTotal(t *testing.T) {
	srv := newTestAPI(t, servedBy{Replica: "api-1", Node: "node-1", Version: "v1.0.0"})

	for want := int64(1); want <= 3; want++ {
		if got := getServedBy(t, srv).Hits; got != want {
			t.Fatalf("request %d: hits = %d, want %d", want, got, want)
		}
	}
}

func healthStatus(t *testing.T, srv *httptest.Server) int {
	t.Helper()
	res, err := http.Get(srv.URL + "/healthz")
	if err != nil {
		t.Fatal(err)
	}
	_ = res.Body.Close()
	return res.StatusCode
}

func TestHealthIsOKWhileDbIsReachable(t *testing.T) {
	srv := newTestAPI(t, servedBy{Replica: "api-1", Node: "node-1", Version: "v1.0.0"})

	if got := healthStatus(t, srv); got != http.StatusOK {
		t.Errorf("status = %d, want 200", got)
	}
}

func TestHealthFailsOnceDbIsUnreachable(t *testing.T) {
	srv, pool := newTestAPIWithPool(t, servedBy{Replica: "api-1", Node: "node-1", Version: "v1.0.0"})
	pool.Close()

	if got := healthStatus(t, srv); got != http.StatusServiceUnavailable {
		t.Errorf("status = %d, want 503", got)
	}
}

// A Db that accepts a connection and never answers is what API meets on the
// course's k3s while Db's Kubernetes Service has no ready pod: the connection is
// neither refused nor answered. The kubelet gives a probe one second, so /healthz
// must say 503 within it, or the probe reports a timeout instead of Db.
func TestHealthAnswersInTimeWhenDbNeverAnswers(t *testing.T) {
	ln, err := net.Listen("tcp", "127.0.0.1:0")
	if err != nil {
		t.Fatal(err)
	}
	t.Cleanup(func() { _ = ln.Close() })
	go func() {
		for {
			conn, err := ln.Accept()
			if err != nil {
				return
			}
			t.Cleanup(func() { _ = conn.Close() })
		}
	}()

	pool, err := pgxpool.New(context.Background(), "postgres://clusterboard@"+ln.Addr().String()+"/clusterboard")
	if err != nil {
		t.Fatal(err)
	}
	t.Cleanup(pool.Close)
	srv := newTestServer(t, servedBy{Replica: "api-1", Node: "node-1", Version: "v1.0.0"}, pool)

	start := time.Now()
	got := healthStatus(t, srv)
	if took := time.Since(start); took >= time.Second {
		t.Errorf("/healthz took %v, want under a probe's 1s", took)
	}
	if got != http.StatusServiceUnavailable {
		t.Errorf("status = %d, want 503", got)
	}
}

func TestAFailedRequestLeavesNoHitBehind(t *testing.T) {
	ctx := context.Background()
	id := servedBy{Replica: "api-1", Node: "node-1", Version: "v1.0.0"}

	admin, err := pgxpool.New(ctx, dbURL)
	if err != nil {
		t.Fatal(err)
	}
	t.Cleanup(admin.Close)
	mustExec(t, admin, "DROP TABLE IF EXISTS hits")
	if err := newHitStore(admin).createTable(ctx); err != nil {
		t.Fatal(err)
	}

	// A Db role that may record a hit but not read the total, so each request
	// fails after its insert has succeeded.
	mustExec(t, admin, "CREATE ROLE hits_writer LOGIN PASSWORD 'writer'")
	t.Cleanup(func() {
		mustExec(t, admin, "DROP OWNED BY hits_writer")
		mustExec(t, admin, "DROP ROLE hits_writer")
	})
	mustExec(t, admin, "GRANT CREATE ON SCHEMA public TO hits_writer")
	mustExec(t, admin, "GRANT INSERT ON hits TO hits_writer")
	mustExec(t, admin, "GRANT USAGE ON SEQUENCE hits_id_seq TO hits_writer")

	cfg, err := pgxpool.ParseConfig(dbURL)
	if err != nil {
		t.Fatal(err)
	}
	cfg.ConnConfig.User = "hits_writer"
	cfg.ConnConfig.Password = "writer"
	writer, err := pgxpool.NewWithConfig(ctx, cfg)
	if err != nil {
		t.Fatal(err)
	}
	t.Cleanup(writer.Close)
	srv := newTestServer(t, id, writer)

	res, err := http.Get(srv.URL + "/api/served-by")
	if err != nil {
		t.Fatal(err)
	}
	_ = res.Body.Close()
	if res.StatusCode != http.StatusServiceUnavailable {
		t.Fatalf("status = %d, want 503 while the total cannot be read", res.StatusCode)
	}

	mustExec(t, admin, "GRANT SELECT ON hits TO hits_writer")

	if got := getServedBy(t, srv).Hits; got != 1 {
		t.Errorf("hits = %d, want 1: the failed request must not have recorded a hit", got)
	}
}

func mustExec(t *testing.T, pool *pgxpool.Pool, sql string) {
	t.Helper()
	if _, err := pool.Exec(context.Background(), sql); err != nil {
		t.Fatalf("%s: %v", sql, err)
	}
}

// heartbeatsTable is the heartbeats table as Worker creates it, declared here on
// purpose rather than shared: if Worker changes it, this test must fail.
const heartbeatsTable = `
CREATE TABLE heartbeats (
	id                   bigserial   PRIMARY KEY,
	replica              text        NOT NULL,
	node                 text        NOT NULL,
	version              text        NOT NULL,
	beat_at              timestamptz NOT NULL DEFAULT now(),
	hits_last_minute     bigint      NOT NULL,
	replicas_last_minute bigint      NOT NULL
)`

// heartbeatsResponse is the wire contract as Web will read it.
type heartbeatsResponse struct {
	Heartbeats []struct {
		Replica            string  `json:"replica"`
		Node               string  `json:"node"`
		Version            string  `json:"version"`
		BeatAt             string  `json:"beat_at"`
		AgeSeconds         float64 `json:"age_seconds"`
		HitsLastMinute     int64   `json:"hits_last_minute"`
		ReplicasLastMinute int64   `json:"replicas_last_minute"`
	} `json:"heartbeats"`
}

func getHeartbeats(t *testing.T, srv *httptest.Server) heartbeatsResponse {
	t.Helper()
	res, err := http.Get(srv.URL + "/api/heartbeats")
	if err != nil {
		t.Fatal(err)
	}
	defer func() { _ = res.Body.Close() }()
	if res.StatusCode != http.StatusOK {
		t.Fatalf("status = %d, want 200", res.StatusCode)
	}
	var body heartbeatsResponse
	if err := json.NewDecoder(res.Body).Decode(&body); err != nil {
		t.Fatal(err)
	}
	return body
}

func TestHeartbeatsAreTheMostRecentFiveNewestFirst(t *testing.T) {
	srv, pool := newTestAPIWithPool(t, servedBy{Replica: "api-1", Node: "node-1", Version: "v1.0.0"})
	mustExec(t, pool, "DROP TABLE IF EXISTS heartbeats")
	mustExec(t, pool, heartbeatsTable)
	for i := range 7 {
		mustExec(t, pool, fmt.Sprintf(`
			INSERT INTO heartbeats (replica, node, version, beat_at, hits_last_minute, replicas_last_minute)
			VALUES ('worker-%d', 'node-2', 'v1.0.0', now() - interval '%d seconds', %d, 2)`, i, 60-5*i, 10+i))
	}

	got := getHeartbeats(t, srv).Heartbeats

	if len(got) != 5 {
		t.Fatalf("heartbeats = %d, want 5", len(got))
	}
	newest := got[0]
	if newest.Replica != "worker-6" || newest.Node != "node-2" || newest.Version != "v1.0.0" ||
		newest.HitsLastMinute != 16 || newest.ReplicasLastMinute != 2 {
		t.Errorf("newest = %+v, want worker-6 on node-2 at v1.0.0 with 16 hits across 2 replicas", newest)
	}
	if newest.AgeSeconds < 25 || newest.AgeSeconds > 35 {
		t.Errorf("newest age_seconds = %v, want about 30", newest.AgeSeconds)
	}
	if newest.BeatAt == "" {
		t.Error("newest beat_at is empty")
	}
	if oldest := got[4]; oldest.Replica != "worker-2" {
		t.Errorf("oldest shown = %s, want worker-2", oldest.Replica)
	}
}

// Worker creates the heartbeats table, and under Kubernetes nothing makes it start first.
func TestHeartbeatsAreEmptyBeforeWorkerHasCreatedTheirTable(t *testing.T) {
	srv, pool := newTestAPIWithPool(t, servedBy{Replica: "api-1", Node: "node-1", Version: "v1.0.0"})
	mustExec(t, pool, "DROP TABLE IF EXISTS heartbeats")

	got := getHeartbeats(t, srv).Heartbeats

	if got == nil || len(got) != 0 {
		t.Errorf("heartbeats = %#v, want an empty list", got)
	}
}

// In Session 2, API runs on the cluster before Db exists there. It must still start,
// and still say who served the request, even though it cannot count the hit.
func TestServedByStillReportsTheReplicaWhileDbIsUnreachable(t *testing.T) {
	pool, err := pgxpool.New(context.Background(), "postgres://clusterboard@127.0.0.1:1/clusterboard?connect_timeout=2")
	if err != nil {
		t.Fatal(err)
	}
	t.Cleanup(pool.Close)
	id := servedBy{Replica: "api-6c9f-k7wq2", Node: "worker-1", Version: "v1.0.0"}
	srv := newTestServer(t, id, pool)

	res, err := http.Get(srv.URL + "/api/served-by")
	if err != nil {
		t.Fatal(err)
	}
	defer func() { _ = res.Body.Close() }()
	if res.StatusCode != http.StatusServiceUnavailable {
		t.Errorf("status = %d, want 503 while no hit can be recorded", res.StatusCode)
	}
	var body servedByResponse
	if err := json.NewDecoder(res.Body).Decode(&body); err != nil {
		t.Fatal(err)
	}
	if got := body.ServedBy; got.Replica != "api-6c9f-k7wq2" || got.Node != "worker-1" || got.Version != "v1.0.0" {
		t.Errorf("served_by = %+v, want replica api-6c9f-k7wq2, node worker-1, version v1.0.0", got)
	}
}

// Db arriving after API is the normal order on the cluster, where nothing makes Db
// start first. API must then create its table and count hits without a restart.
func TestAPIStartedBeforeDbCountsHitsOnceDbArrives(t *testing.T) {
	ctx := context.Background()
	admin, err := pgxpool.New(ctx, dbURL)
	if err != nil {
		t.Fatal(err)
	}
	t.Cleanup(admin.Close)
	mustExec(t, admin, "DROP TABLE IF EXISTS hits")

	// The real Db, behind a dialer that refuses to reach it until Db has "arrived".
	var arrived atomic.Bool
	cfg, err := pgxpool.ParseConfig(dbURL)
	if err != nil {
		t.Fatal(err)
	}
	dial := cfg.ConnConfig.DialFunc
	cfg.ConnConfig.DialFunc = func(ctx context.Context, network, addr string) (net.Conn, error) {
		if !arrived.Load() {
			return nil, errors.New("Db has not arrived yet")
		}
		return dial(ctx, network, addr)
	}
	pool, err := pgxpool.NewWithConfig(ctx, cfg)
	if err != nil {
		t.Fatal(err)
	}
	t.Cleanup(pool.Close)
	srv := newTestServer(t, servedBy{Replica: "api-1", Node: "node-1", Version: "v1.0.0"}, pool)

	res, err := http.Get(srv.URL + "/api/served-by")
	if err != nil {
		t.Fatal(err)
	}
	_ = res.Body.Close()
	if res.StatusCode != http.StatusServiceUnavailable {
		t.Fatalf("status = %d, want 503 before Db has arrived", res.StatusCode)
	}

	arrived.Store(true)

	if got := getServedBy(t, srv).Hits; got != 1 {
		t.Errorf("hits = %d, want 1 once Db has arrived", got)
	}
}
