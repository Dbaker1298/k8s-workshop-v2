package main

import (
	"context"
	"errors"
	"fmt"
	"time"

	"github.com/jackc/pgx/v5"
	"github.com/jackc/pgx/v5/pgconn"
	"github.com/jackc/pgx/v5/pgxpool"
)

// undefinedTable is the Postgres error code for a table that does not exist.
const undefinedTable = "42P01"

// recentHeartbeats is how many heartbeats the dashboard shows.
const recentHeartbeats = 5

// heartbeat is one record Worker wrote, carrying the rolling aggregate it computed.
// API only reads heartbeats: Worker owns the table, and Worker is the component
// nothing can reach, so API is how the dashboard sees it.
type heartbeat struct {
	Replica            string    `json:"replica"`
	Node               string    `json:"node"`
	Version            string    `json:"version"`
	BeatAt             time.Time `json:"beat_at"`
	AgeSeconds         float64   `json:"age_seconds"`
	HitsLastMinute     int64     `json:"hits_last_minute"`
	ReplicasLastMinute int64     `json:"replicas_last_minute"`
}

type heartbeatStore struct {
	pool *pgxpool.Pool
}

// recent returns the latest heartbeats, newest first. Their age is measured by Db's
// clock, the same one that stamped them, so a skewed browser clock cannot make a
// silent Worker look alive.
func (s *heartbeatStore) recent(ctx context.Context) ([]heartbeat, error) {
	// A failed query also fails CollectRows, so its error is handled there.
	rows, _ := s.pool.Query(ctx, `
		SELECT replica, node, version, beat_at, extract(epoch FROM now() - beat_at)::float8,
		       hits_last_minute, replicas_last_minute
		FROM heartbeats
		ORDER BY id DESC
		LIMIT $1`, recentHeartbeats)
	beats, err := pgx.CollectRows(rows, func(row pgx.CollectableRow) (heartbeat, error) {
		var h heartbeat
		err := row.Scan(&h.Replica, &h.Node, &h.Version, &h.BeatAt, &h.AgeSeconds,
			&h.HitsLastMinute, &h.ReplicasLastMinute)
		return h, err
	})
	// Worker creates the table when it first starts; until then there are no heartbeats.
	var pgErr *pgconn.PgError
	if errors.As(err, &pgErr) && pgErr.Code == undefinedTable {
		return []heartbeat{}, nil
	}
	if err != nil {
		return nil, fmt.Errorf("read heartbeats: %w", err)
	}
	return beats, nil
}
