// Asks API for one JSON document on the same origin: nginx forwards /api/ to wherever
// API_URL points, so nothing here names API's address. Every way the request can go
// wrong comes back as a reason the dashboard can show, rather than as an exception.

export type Result<T> = { ok: true; data: T } | { ok: false; reason: string }

export async function getJSON<T>(
  path: string,
  isValid: (body: unknown) => body is T,
  expected: string,
  signal: AbortSignal,
): Promise<Result<T>> {
  let res: Response
  try {
    res = await fetch(path, { signal, cache: 'no-store' })
  } catch (err) {
    if (signal.aborted) throw err
    return { ok: false, reason: `the request failed: ${String(err)}` }
  }
  if (!res.ok) {
    return { ok: false, reason: `GET ${path} answered ${String(res.status)} ${res.statusText}` }
  }
  let body: unknown
  try {
    body = await res.json()
  } catch {
    return { ok: false, reason: `GET ${path} did not answer with JSON` }
  }
  if (!isValid(body)) {
    return { ok: false, reason: `GET ${path} answered without ${expected}` }
  }
  return { ok: true, data: body }
}
