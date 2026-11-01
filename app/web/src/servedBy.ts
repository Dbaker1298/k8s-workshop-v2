// The wire contract with API's GET /api/served-by.

import { getJSON, type Result } from './getJSON'

export interface ServedBy {
  replica: string
  node: string
  version: string
}

export interface ServedByResponse {
  served_by: ServedBy
  hits: number
}

export type ServedByResult = Result<ServedByResponse>

export function fetchServedBy(signal: AbortSignal): Promise<ServedByResult> {
  return getJSON('/api/served-by', isServedByResponse, 'served-by and hits', signal)
}

function isServedByResponse(body: unknown): body is ServedByResponse {
  if (typeof body !== 'object' || body === null) return false
  const { served_by: servedBy, hits } = body as Record<string, unknown>
  if (typeof servedBy !== 'object' || servedBy === null || typeof hits !== 'number') return false
  const { replica, node, version } = servedBy as Record<string, unknown>
  return typeof replica === 'string' && typeof node === 'string' && typeof version === 'string'
}
