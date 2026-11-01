package main

import (
	"context"
	"fmt"
	"time"

	"github.com/jackc/pgx/v5"
	"github.com/jackc/pgx/v5/pgxpool"
)

// Worker owns the heartbeats table and creates it on startup. Several replicas can
// start at once, so creation happens under an advisory lock, as API does for hits.
const heartbeatsSchema = `
SELECT pg_advisory_xact_lock(hashtext('clusterboard.heartbeats'));
CREATE TABLE IF NOT EXISTS heartbeats (
	id                   bigserial   PRIMARY KEY,
	replica              text        NOT NULL,
	node                 text        NOT NULL,
	version              text        NOT NULL,
	beat_at              timestamptz NOT NULL DEFAULT now(),
	hits_last_minute     bigint      NOT NULL,
	replicas_last_minute bigint      NOT NULL
);`

// identity is which Worker wrote a heartbeat: the same three fields API reports as
// served-by, so the dashboard can say which replica on which node is alive.
type identity struct {
	Replica, Node, Version string
}

// heartbeat is what one tick wrote.
type heartbeat struct {
	ID                 int64
	BeatAt             time.Time
	HitsLastMinute     int64
	ReplicasLastMinute int64
	// HitsTableExists is false until API has started once and created hits.
	HitsTableExists bool
}

type worker struct {
	pool *pgxpool.Pool
	id   identity
}

func openWorker(ctx context.Context, pool *pgxpool.Pool, id identity) (*worker, error) {
	err := pgx.BeginFunc(ctx, pool, func(tx pgx.Tx) error {
		_, err := tx.Exec(ctx, heartbeatsSchema)
		return err
	})
	if err != nil {
		return nil, fmt.Errorf("create heartbeats table: %w", err)
	}
	return &worker{pool: pool, id: id}, nil
}

// tick is one iteration of Worker's loop: it counts the hits of the last minute and
// the API replicas that served them, and writes both into one heartbeat.
func (w *worker) tick(ctx context.Context) (heartbeat, error) {
	var beat heartbeat
	err := w.pool.QueryRow(ctx, "SELECT to_regclass('hits') IS NOT NULL").Scan(&beat.HitsTableExists)
	if err != nil {
		return heartbeat{}, fmt.Errorf("look for the hits table: %w", err)
	}
	insert := insertHeartbeatWithoutHits
	if beat.HitsTableExists {
		insert = insertHeartbeat
	}
	err = w.pool.QueryRow(ctx, insert, w.id.Replica, w.id.Node, w.id.Version).
		Scan(&beat.ID, &beat.BeatAt, &beat.HitsLastMinute, &beat.ReplicasLastMinute)
	if err != nil {
		return heartbeat{}, fmt.Errorf("write heartbeat: %w", err)
	}
	return beat, nil
}

// The aggregate and the heartbeat are one statement, so they cannot disagree.
const insertHeartbeat = `
INSERT INTO heartbeats (replica, node, version, hits_last_minute, replicas_last_minute)
SELECT $1, $2, $3, count(*), count(DISTINCT replica)
FROM hits
WHERE served_at > now() - interval '1 minute'
RETURNING id, beat_at, hits_last_minute, replicas_last_minute`

// Until API has created the hits table, no hit has been recorded.
const insertHeartbeatWithoutHits = `
INSERT INTO heartbeats (replica, node, version, hits_last_minute, replicas_last_minute)
VALUES ($1, $2, $3, 0, 0)
RETURNING id, beat_at, hits_last_minute, replicas_last_minute`
