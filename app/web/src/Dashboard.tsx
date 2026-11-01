import { ServedByCard } from './ServedByCard'
import { webVersion } from './version'
import { VersionBadge } from './VersionBadge'
import { WorkerHeartbeats } from './WorkerHeartbeats'

export function Dashboard() {
  return (
    <div className="page">
      <header className="topbar">
        <div className="brand">
          <Logo />
          <h1>Clusterboard</h1>
        </div>
        <div className="web-version">
          <span className="eyebrow">Web</span>
          <VersionBadge version={webVersion} field="web-version" />
        </div>
      </header>
      <main className="dashboard">
        <ServedByCard />
        <WorkerHeartbeats />
      </main>
      <footer className="footer">
        © {new Date().getFullYear()} Still Learning LLC. All rights reserved.
      </footer>
    </div>
  )
}

// Three nodes, one of them lit: the cluster, and the replica that answered.
function Logo() {
  return (
    <svg className="logo" viewBox="0 0 32 32" aria-hidden="true">
      <rect x="2" y="2" width="28" height="28" rx="8" className="logo-frame" />
      <circle cx="11" cy="12" r="3.5" className="logo-node" />
      <circle cx="21" cy="12" r="3.5" className="logo-node" />
      <circle cx="16" cy="21" r="3.5" className="logo-lit" />
    </svg>
  )
}
