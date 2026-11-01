import { versionColour } from './versionColour'

// A version in its own colour, for the components shown smaller than API's panel.
export function VersionBadge({ version, field }: { version: string; field: string }) {
  return (
    <span className="badge" style={versionColour(version)} data-field={field}>
      {version}
    </span>
  )
}
