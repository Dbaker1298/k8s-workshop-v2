package main

import (
	"context"
	"fmt"
	"sync"

	"github.com/jackc/pgx/v5"
	"github.com/jackc/pgx/v5/pgxpool"
)

// API owns the hits table and creates it before recording its first hit, rather than
// at startup: on the cluster API may start before Db exists, and must still serve.
// Several replicas can create it at once, so creation happens under an advisory
// lock: CREATE TABLE IF NOT EXISTS on its own can still collide when two sessions
// run it concurrently.
const hitsSchema = `
SELECT pg_advisory_xact_lock(hashtext('clusterboard.hits'));
CREATE TABLE IF NOT EXISTS hits (
	id        bigserial   PRIMARY KEY,
	replica   text        NOT NULL,
	node      text        NOT NULL,
	version   text        NOT NULL,
	served_at timestamptz NOT NULL DEFAULT now()
);`

type hitStore struct {
	pool *pgxpool.Pool

	mu      sync.Mutex
	created bool // the hits table exists, so it need not be created again
}

func newHitStore(pool *pgxpool.Pool) *hitStore {
	return &hitStore{pool: pool}
}

// createTable creates the hits table once. A failure is not remembered, so the next
// hit tries again: Db may simply not have arrived yet.
func (s *hitStore) createTable(ctx context.Context) error {
	s.mu.Lock()
	defer s.mu.Unlock()
	if s.created {
		return nil
	}
	err := pgx.BeginFunc(ctx, s.pool, func(tx pgx.Tx) error {
		_, err := tx.Exec(ctx, hitsSchema)
		return err
	})
	if err != nil {
		return fmt.Errorf("create hits table: %w", err)
	}
	s.created = true
	return nil
}

// record stores one hit served by id and returns the total number of hits so far.
// Both happen in one transaction, so a request that fails keeps no hit and a
// retry cannot count twice.
func (s *hitStore) record(ctx context.Context, id servedBy) (int64, error) {
	if err := s.createTable(ctx); err != nil {
		return 0, err
	}
	var total int64
	err := pgx.BeginFunc(ctx, s.pool, func(tx pgx.Tx) error {
		_, err := tx.Exec(ctx,
			"INSERT INTO hits (replica, node, version) VALUES ($1, $2, $3)",
			id.Replica, id.Node, id.Version)
		if err != nil {
			return err
		}
		return tx.QueryRow(ctx, "SELECT count(*) FROM hits").Scan(&total)
	})
	if err != nil {
		return 0, fmt.Errorf("record hit: %w", err)
	}
	return total, nil
}

func (s *hitStore) ping(ctx context.Context) error {
	if err := s.pool.Ping(ctx); err != nil {
		return fmt.Errorf("ping Db: %w", err)
	}
	return nil
}
