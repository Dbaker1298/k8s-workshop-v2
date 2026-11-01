import { useEffect, useState } from 'react'
import { fetchHeartbeats, type Heartbeat, type HeartbeatsResult } from './heartbeats'
import { VersionBadge } from './VersionBadge'

// How long to wait after one answer before asking again. Reading heartbeats records no hit, so polling is free,
// and it lets the room watch Worker stay alive, or stop, without refreshing.
const pollMs = 5000

// How old the newest heartbeat may be before Worker is shown as late, then as silent.
// Worker ticks every 5s by default and Web polls every 5s, so a healthy age stays
// under about 10s; these leave room for a slow tick before raising the alarm.
const lateAfterSeconds = 15
const silentAfterSeconds = 60

// Worker cannot be reached, by design, so this is the only view of it on screen:
// the heartbeats it wrote to Db, and the rolling aggregate the newest one carries.
export function WorkerHeartbeats() {
  const [result, setResult] = useState<HeartbeatsResult | null>(null)

  useEffect(() => {
    const controller = new AbortController()
    let timer: ReturnType<typeof setTimeout> | undefined
    // The next poll starts only once this one has answered, so a slow answer can
    // never arrive after a newer one and put older heartbeats back on screen.
    const poll = () => {
      fetchHeartbeats(controller.signal).then(
        (next) => {
          if (controller.signal.aborted) return
          setResult(next)
          timer = setTimeout(poll, pollMs)
        },
        () => {
          // Aborted because the component unmounted; there is nothing left to render.
        },
      )
    }
    poll()
    return () => {
      clearTimeout(timer)
      controller.abort()
    }
  }, [])

  const newest = result?.ok === true ? result.data.heartbeats[0] : undefined
  const state = newest === undefined ? 'unknown' : liveness(newest.age_seconds)

  return (
    <section className="card heartbeats" aria-label="Worker heartbeats">
      <header className="card-header">
        <div>
          <p className="eyebrow">Worker</p>
          <h2>Heartbeats</h2>
        </div>
        <span className={`liveness ${state}`}>
          <span className="pulse" aria-hidden="true" />
          {livenessLabel[state]}
        </span>
      </header>
      {result === null && <p className="status">Reading Worker's heartbeats…</p>}
      {result?.ok === false && <p className="status">Heartbeats unavailable: {result.reason}.</p>}
      {result?.ok === true && <HeartbeatList heartbeats={result.data.heartbeats} />}
    </section>
  )
}

type Liveness = 'alive' | 'late' | 'silent' | 'unknown'

const livenessLabel: Record<Liveness, string> = {
  alive: 'Alive',
  late: 'Late',
  silent: 'Silent',
  unknown: 'Waiting',
}

function liveness(ageSeconds: number): Liveness {
  if (ageSeconds > silentAfterSeconds) return 'silent'
  if (ageSeconds > lateAfterSeconds) return 'late'
  return 'alive'
}

function HeartbeatList({ heartbeats }: { heartbeats: Heartbeat[] }) {
  const [newest] = heartbeats
  if (newest === undefined) {
    return <p className="status">No heartbeats yet: Worker has not written to Db.</p>
  }
  return (
    <>
      <div className="stats">
        <div className="stat">
          <span className="stat-value" data-field="hits-last-minute">{newest.hits_last_minute}</span>
          <span className="stat-label">Hits, last minute</span>
        </div>
        <div className="stat">
          <span className="stat-value" data-field="replicas-last-minute">
            {newest.replicas_last_minute}
          </span>
          <span className="stat-label">
            API {newest.replicas_last_minute === 1 ? 'replica' : 'replicas'} answering
          </span>
        </div>
        <div className="stat">
          <span className="stat-value" data-field="heartbeat-age">{ago(newest.age_seconds)}</span>
          <span className="stat-label">Last heartbeat</span>
        </div>
      </div>
      <dl className="facts">
        <div>
          <dt>Replica</dt>
          <dd className="mono" data-field="worker-replica">{newest.replica}</dd>
        </div>
        <div>
          <dt>Node</dt>
          <dd className="mono" data-field="worker-node">{newest.node}</dd>
        </div>
        <div>
          <dt>Version</dt>
          <dd>
            <VersionBadge version={newest.version} field="worker-version" />
          </dd>
        </div>
      </dl>
      <h3 className="timeline-title">Recent heartbeats</h3>
      <ol className="timeline" aria-label="Recent heartbeats">
        {heartbeats.map((h) => (
          <li key={h.beat_at + h.replica} data-field="heartbeat">
            <span className="age">{ago(h.age_seconds)}</span>
            <span className="mono replica">{h.replica}</span>
            <span className="count">{h.hits_last_minute} hits/min</span>
          </li>
        ))}
      </ol>
    </>
  )
}

function ago(seconds: number): string {
  return `${String(Math.max(0, Math.round(seconds)))}s ago`
}
