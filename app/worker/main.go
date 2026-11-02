// Worker runs on a timer: every tick it counts the hits of the last minute and
// writes a heartbeat to Db proving it is alive. It has no listener of any kind, on
// purpose, so there is nothing to curl: its logs and its heartbeats are the only
// way to see it, and it logs every tick so the logs alone can explain it.
//
// Configuration comes from the environment, so that compose environment entries and,
// later, a ConfigMap and a Secret can supply it unchanged:
//
//	REPLICA_NAME     the name its heartbeats carry; defaults to the hostname, which
//	                 is the container ID under compose and the pod name under Kubernetes
//	NODE_NAME        the machine Worker runs on: the Student VM, or a node
//	WORKER_INTERVAL  how long between ticks, e.g. 5s; defaults to 5s
//	PGHOST, PGPORT, PGDATABASE, PGUSER, PGPASSWORD
//	                 how to reach Db, read by the Postgres driver itself
//
// The version is not configuration. It is stamped into the binary at build time,
// so one image always reports one version.
package main

import (
	"context"
	"errors"
	"fmt"
	"log"
	"os"
	"os/signal"
	"syscall"
	"time"

	"github.com/jackc/pgx/v5/pgxpool"
)

// version is set with -ldflags "-X main.version=v1.0.0" when the image is built.
var version = "dev"

const defaultInterval = 5 * time.Second

// dbTimeout bounds every conversation with Db. Without it, a Db address that never
// answers leaves Worker waiting silently forever instead of saying what is wrong.
const dbTimeout = 10 * time.Second

func main() {
	if err := run(); err != nil {
		log.Fatal(err)
	}
}

func run() error {
	id, err := workerIdentity()
	if err != nil {
		return err
	}
	interval, err := tickInterval()
	if err != nil {
		return err
	}

	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()

	// An empty connection string makes the driver read the PG* variables.
	pool, err := pgxpool.New(ctx, "")
	if err != nil {
		return err
	}
	defer pool.Close()
	// Where Worker looks for Db is the first thing to check when it cannot reach it,
	// so say so before trying. The password stays out of the logs.
	db := pool.Config().ConnConfig
	log.Printf("Worker %s starting as replica %s on %s: Db is %s:%d, database %s, user %s; a heartbeat every %s",
		id.Version, id.Replica, id.Node, db.Host, db.Port, db.Database, db.User, interval)

	// Unreachable Db at startup is fatal, so a misconfigured Worker exits and says why.
	openCtx, cancel := context.WithTimeout(ctx, dbTimeout)
	w, err := openWorker(openCtx, pool, id)
	cancel()
	if errors.Is(err, context.DeadlineExceeded) {
		return fmt.Errorf("no answer from Db at %s:%d within %s: %w", db.Host, db.Port, dbTimeout, err)
	}
	if err != nil {
		return err
	}

	ticker := time.NewTicker(interval)
	defer ticker.Stop()
	for {
		tickCtx, cancel := context.WithTimeout(ctx, dbTimeout)
		logTick(w.tick(tickCtx))
		cancel()
		select {
		case <-ctx.Done():
			log.Print("Worker stopping")
			return nil
		case <-ticker.C:
		}
	}
}

// logTick writes one line per tick, so each heartbeat, or its absence, is in the logs.
// A failed tick is logged and the loop goes on: Db may be back by the next one.
func logTick(beat heartbeat, err error) {
	switch {
	case errors.Is(err, context.Canceled):
	case err != nil:
		log.Printf("no heartbeat written: %v", err)
	case !beat.HitsTableExists:
		log.Printf("heartbeat %d written; no hits table yet, so 0 hits: API creates it at its first hit", beat.ID)
	default:
		log.Printf("heartbeat %d written: %d hits in the last minute, across %d API replicas",
			beat.ID, beat.HitsLastMinute, beat.ReplicasLastMinute)
	}
}

func workerIdentity() (identity, error) {
	replica := os.Getenv("REPLICA_NAME")
	if replica == "" {
		host, err := os.Hostname()
		if err != nil {
			return identity{}, err
		}
		replica = host
	}
	node := os.Getenv("NODE_NAME")
	if node == "" {
		return identity{}, errors.New("NODE_NAME is not set: it must name the Student VM or the node")
	}
	return identity{Replica: replica, Node: node, Version: version}, nil
}

func tickInterval() (time.Duration, error) {
	value := os.Getenv("WORKER_INTERVAL")
	if value == "" {
		return defaultInterval, nil
	}
	interval, err := time.ParseDuration(value)
	if err != nil || interval <= 0 {
		return 0, fmt.Errorf("WORKER_INTERVAL is %q: it must be a positive duration such as 5s", value)
	}
	return interval, nil
}
