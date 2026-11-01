import type { CSSProperties } from 'react'

// Gives each version its own hue, so during a rolling update the room can see which
// version answered without reading the text. The stylesheet turns the hue into a
// gradient, so a version keeps one colour however it is drawn.
export function versionColour(version: string): CSSProperties {
  let hash = 0
  for (const char of version) {
    hash = (hash * 31 + (char.codePointAt(0) ?? 0)) % 360
  }
  return { '--version-hue': String(hash) } as CSSProperties
}
