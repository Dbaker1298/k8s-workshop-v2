package main

// Seam 2: one Worker tick against a real Postgres in a throwaway container. Worker
// has no listener, so what it leaves in Db is the only behaviour there is to see.

import (
	"context"
	"log"
	"os"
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

// hitsTable is the hits table as API creates it, declared here on purpose rather
// than shared: if API changes it, this test must fail rather than follow along.
const hitsTable = `
CREATE TABLE hits (
	id        bigserial   PRIMARY KEY,
	replica   text        NOT NULL,
	node      text        NOT NULL,
	version   text        NOT NULL,
	served_at timestamptz NOT NULL DEFAULT now()
)`

// newTestWorker opens Worker against an empty Db, as a freshly created Db would be.
func newTestWorker(t *testing.T, id identity) (*worker, *pgxpool.Pool) {
	t.Helper()
	ctx := context.Background()
	pool, err := pgxpool.New(ctx, dbURL)
	if err != nil {
		t.Fatal(err)
	}
	t.Cleanup(pool.Close)
	mustExec(t, pool, "DROP TABLE IF EXISTS heartbeats, hits")
	w, err := openWorker(ctx, pool, id)
	if err != nil {
		t.Fatal(err)
	}
	return w, pool
}

// storedHeartbeat is one heartbeats row, the contract API reads for the dashboard.
type storedHeartbeat struct {
	Replica, Node, Version string
	BeatAt                 time.Time
	HitsLastMinute         int64
	ReplicasLastMinute     int64
}

func heartbeats(t *testing.T, pool *pgxpool.Pool) []storedHeartbeat {
	t.Helper()
	rows, err := pool.Query(context.Background(), `
		SELECT replica, node, version, beat_at, hits_last_minute, replicas_last_minute
		FROM heartbeats ORDER BY id`)
	if err != nil {
		t.Fatal(err)
	}
	defer rows.Close()
	var got []storedHeartbeat
	for rows.Next() {
		var h storedHeartbeat
		if err := rows.Scan(&h.Replica, &h.Node, &h.Version, &h.BeatAt, &h.HitsLastMinute, &h.ReplicasLastMinute); err != nil {
			t.Fatal(err)
		}
		got = append(got, h)
	}
	if err := rows.Err(); err != nil {
		t.Fatal(err)
	}
	return got
}

func TestATickWritesOneHeartbeat(t *testing.T) {
	w, pool := newTestWorker(t, identity{Replica: "worker-5c8d-q7r2m", Node: "worker-1", Version: "v1.0.0"})

	if _, err := w.tick(context.Background()); err != nil {
		t.Fatal(err)
	}

	got := heartbeats(t, pool)
	if len(got) != 1 {
		t.Fatalf("heartbeats = %d, want 1", len(got))
	}
	if h := got[0]; h.Replica != "worker-5c8d-q7r2m" || h.Node != "worker-1" || h.Version != "v1.0.0" {
		t.Errorf("heartbeat = %+v, want replica worker-5c8d-q7r2m, node worker-1, version v1.0.0", h)
	}
	if age := time.Since(got[0].BeatAt).Abs(); age > time.Minute {
		t.Errorf("beat_at = %v, want about now", got[0].BeatAt)
	}
}

func TestAHeartbeatCountsTheHitsOfTheLastMinuteAndTheReplicasThatServedThem(t *testing.T) {
	w, pool := newTestWorker(t, identity{Replica: "worker-1", Node: "node-1", Version: "v1.0.0"})
	mustExec(t, pool, hitsTable)
	// Three recent hits across two API replicas, and two older ones that have left
	// the window, one of them from a third replica.
	for _, hit := range []struct {
		replica string
		ago     string
	}{
		{"api-a", "5 seconds"},
		{"api-a", "20 seconds"},
		{"api-b", "50 seconds"},
		{"api-b", "2 minutes"},
		{"api-c", "1 hour"},
	} {
		mustExec(t, pool,
			"INSERT INTO hits (replica, node, version, served_at) VALUES ($1, 'node-1', 'v1.0.0', now() - $2::interval)",
			hit.replica, hit.ago)
	}

	beat, err := w.tick(context.Background())
	if err != nil {
		t.Fatal(err)
	}

	got := heartbeats(t, pool)[0]
	if got.HitsLastMinute != 3 || got.ReplicasLastMinute != 2 {
		t.Errorf("stored hits_last_minute = %d, replicas_last_minute = %d, want 3 and 2",
			got.HitsLastMinute, got.ReplicasLastMinute)
	}
	if beat.HitsLastMinute != 3 || beat.ReplicasLastMinute != 2 {
		t.Errorf("tick returned %+v, want 3 hits across 2 replicas", beat)
	}
}

// API creates the hits table, and under Kubernetes nothing makes it start first.
func TestATickBeforeAPIHasCreatedHitsStillWritesAHeartbeat(t *testing.T) {
	w, pool := newTestWorker(t, identity{Replica: "worker-1", Node: "node-1", Version: "v1.0.0"})

	if _, err := w.tick(context.Background()); err != nil {
		t.Fatal(err)
	}

	got := heartbeats(t, pool)
	if len(got) != 1 || got[0].HitsLastMinute != 0 || got[0].ReplicasLastMinute != 0 {
		t.Errorf("heartbeats = %+v, want one with no hits", got)
	}
}

func mustExec(t *testing.T, pool *pgxpool.Pool, sql string, args ...any) {
	t.Helper()
	if _, err := pool.Exec(context.Background(), sql, args...); err != nil {
		t.Fatalf("%s: %v", sql, err)
	}
}
