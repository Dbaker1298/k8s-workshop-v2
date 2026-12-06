// API answers Web's requests, records each one as a hit in Db, and reports the
// served-by identity of whatever answered: a replica, or a container under compose.
// It also passes on Worker's heartbeats, since Worker itself cannot be reached.
//
// Configuration comes from the environment, so that compose environment entries and,
// later, a ConfigMap and a Secret can supply it unchanged:
//
//	REPLICA_NAME  the name served-by reports; defaults to the hostname, which is
//	              the container ID under compose and the pod name under Kubernetes
//	NODE_NAME     the machine API runs on: the Student VM, or a node
//	PGHOST, PGPORT, PGDATABASE, PGUSER, PGPASSWORD
//	              how to reach Db, read by the Postgres driver itself
//
// The version is not configuration. It is stamped into the binary at build time,
// so one image always reports one version.
package main

import (
	"context"
	"errors"
	"log"
	"net/http"
	"os"
	"os/signal"
	"syscall"
	"time"

	"github.com/jackc/pgx/v5/pgxpool"
)

// version is set with -ldflags "-X main.version=v1.0.0" when the image is built.
var version = "dev"

const (
	listenAddr       = ":8080"
	dbConnectTimeout = 2 * time.Second
)

func main() {
	if err := run(); err != nil {
		log.Fatal(err)
	}
}

func run() error {
	id, err := identity()
	if err != nil {
		return err
	}

	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()

	// An empty connection string makes the driver read the PG* variables.
	cfg, err := pgxpool.ParseConfig("")
	if err != nil {
		return err
	}
	// A connection attempt nothing answers would otherwise wait for the kernel to
	// give up, about two minutes, holding a place in the pool all that time.
	// PGCONNECT_TIMEOUT still sets its own.
	if cfg.ConnConfig.ConnectTimeout == 0 {
		cfg.ConnConfig.ConnectTimeout = dbConnectTimeout
	}
	pool, err := pgxpool.NewWithConfig(ctx, cfg)
	if err != nil {
		return err
	}
	defer pool.Close()

	// API starts whether or not Db is reachable: until Db is, /healthz answers 503.
	srv := &http.Server{
		Addr:              listenAddr,
		Handler:           newRouter(id, newHitStore(pool), &heartbeatStore{pool: pool}),
		ReadHeaderTimeout: 5 * time.Second,
	}
	errc := make(chan error, 1)
	go func() { errc <- srv.ListenAndServe() }()
	log.Printf("API %s serving on %s as replica %s on %s", id.Version, listenAddr, id.Replica, id.Node)

	select {
	case err := <-errc:
		return err
	case <-ctx.Done():
	}
	// Stopping is routine (a rollout, a scale-down), so finish in-flight requests.
	shutdownCtx, cancel := context.WithTimeout(context.Background(), 10*time.Second)
	defer cancel()
	if err := srv.Shutdown(shutdownCtx); err != nil && !errors.Is(err, http.ErrServerClosed) {
		return err
	}
	return nil
}

func identity() (servedBy, error) {
	replica := os.Getenv("REPLICA_NAME")
	if replica == "" {
		host, err := os.Hostname()
		if err != nil {
			return servedBy{}, err
		}
		replica = host
	}
	node := os.Getenv("NODE_NAME")
	if node == "" {
		return servedBy{}, errors.New("NODE_NAME is not set: it must name the machine this runs on")
	}
	return servedBy{Replica: replica, Node: node, Version: version}, nil
}
