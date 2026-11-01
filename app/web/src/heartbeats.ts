// The wire contract with API's GET /api/heartbeats. Worker has no listener, so Web
// never talks to it: API reads the heartbeats Worker wrote to Db and passes them on.

import { getJSON, type Result } from './getJSON'

export interface Heartbeat {
  replica: string
  node: string
  version: string
  beat_at: string
  age_seconds: number
  hits_last_minute: number
  replicas_last_minute: number
}

export interface HeartbeatsResponse {
  heartbeats: Heartbeat[]
}

export type HeartbeatsResult = Result<HeartbeatsResponse>

export function fetchHeartbeats(signal: AbortSignal): Promise<HeartbeatsResult> {
  return getJSON('/api/heartbeats', isHeartbeatsResponse, 'a list of heartbeats', signal)
}

function isHeartbeatsResponse(body: unknown): body is HeartbeatsResponse {
  if (typeof body !== 'object' || body === null) return false
  const { heartbeats } = body as Record<string, unknown>
  return Array.isArray(heartbeats) && heartbeats.every(isHeartbeat)
}

function isHeartbeat(value: unknown): value is Heartbeat {
  if (typeof value !== 'object' || value === null) return false
  const h = value as Record<string, unknown>
  return (
    typeof h.replica === 'string' &&
    typeof h.node === 'string' &&
    typeof h.version === 'string' &&
    typeof h.beat_at === 'string' &&
    typeof h.age_seconds === 'number' &&
    typeof h.hits_last_minute === 'number' &&
    typeof h.replicas_last_minute === 'number'
  )
}
