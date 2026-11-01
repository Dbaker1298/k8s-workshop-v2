import { useEffect, useState } from 'react'
import { fetchServedBy, type ServedByResponse, type ServedByResult } from './servedBy'
import { versionColour } from './versionColour'

// The latest answer, and the one API gave before it, so a fact that changed between
// the two can be flashed.
interface Answers {
  latest: ServedByResult | null
  before: ServedByResponse | null
}

// Each ask is one request to API, so it records one hit: the page load asks once, and
// "Ask again" asks once more without reloading. Under Kubernetes a different replica,
// on a different node, may answer each time.
export function ServedByCard() {
  const [asked, setAsked] = useState(0)
  const [asking, setAsking] = useState(true)
  const [{ latest: result, before }, setAnswers] = useState<Answers>({ latest: null, before: null })

  useEffect(() => {
    const controller = new AbortController()
    fetchServedBy(controller.signal).then(
      (next) => {
        setAnswers(({ latest }) => ({ latest: next, before: latest?.ok === true ? latest.data : null }))
        setAsking(false)
      },
      () => {
        // Aborted because the component unmounted; there is nothing left to render.
      },
    )
    return () => {
      controller.abort()
    }
  }, [asked])

  const askAgain = () => {
    setAsking(true)
    setAsked((n) => n + 1)
  }

  return (
    <section className="card served-by" aria-label="Served by" aria-busy={asking}>
      <header className="card-header">
        <div>
          <p className="eyebrow">API</p>
          <h2>Served by</h2>
        </div>
        <button type="button" className="ask" onClick={askAgain} disabled={asking}>
          <RefreshIcon spinning={asking} />
          {asking ? 'Asking…' : 'Ask again'}
        </button>
      </header>
      {result === null && <p className="status">Asking API who is serving…</p>}
      {result?.ok === false && (
        <div className="unreachable" role="alert">
          <h3>API unreachable</h3>
          <p>Web is up and served this page, but API did not answer: {result.reason}.</p>
        </div>
      )}
      {result?.ok === true && (
        // Keyed by the ask, so every answer replays its entrance and a new replica is seen arriving.
        <div className="answer" key={asked}>
          <div className="version" style={versionColour(result.data.served_by.version)}>
            <span className="label">Version</span>
            <span className="value" data-field="version">{result.data.served_by.version}</span>
          </div>
          <dl className="facts">
            <div>
              <dt>Replica</dt>
              <dd
                className={flashIfChanged('mono', result.data.served_by.replica, before?.served_by.replica)}
                data-field="replica"
              >
                {result.data.served_by.replica}
              </dd>
            </div>
            <div>
              <dt>Node</dt>
              <dd
                className={flashIfChanged('mono', result.data.served_by.node, before?.served_by.node)}
                data-field="node"
              >
                {result.data.served_by.node}
              </dd>
            </div>
            <div className="hits">
              <dt>Hits</dt>
              <dd className={flashIfChanged('', result.data.hits, before?.hits)} data-field="hits">
                {result.data.hits}
              </dd>
            </div>
          </dl>
        </div>
      )}
    </section>
  )
}

// Adds "changed" when a fact differs from the answer before, so a new replica or node
// catches the eye. The first answer has nothing to differ from, and only arrives.
function flashIfChanged(className: string, now: string | number, then: string | number | undefined): string | undefined {
  const changed = then !== undefined && now !== then
  return [className, changed ? 'changed' : ''].filter(Boolean).join(' ') || undefined
}

function RefreshIcon({ spinning }: { spinning: boolean }) {
  return (
    <svg className={spinning ? 'icon spinning' : 'icon'} viewBox="0 0 24 24" aria-hidden="true">
      <path d="M20 11a8 8 0 1 0-2.34 5.66" />
      <path d="M20 4v7h-7" />
    </svg>
  )
}
