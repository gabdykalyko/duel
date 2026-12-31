// Whether the last request got through to the API. Fed by both API clients,
// so no extra native module is needed to say "no connection" over old data.
import { useSyncExternalStore } from "react"

let online = true
const listeners = new Set<() => void>()

export function reportConnection(reached: boolean): void {
  if (reached === online) return
  online = reached
  listeners.forEach((notify) => notify())
}

const subscribe = (notify: () => void) => {
  listeners.add(notify)
  return () => { listeners.delete(notify) }
}

export function useOnline(): boolean {
  return useSyncExternalStore(subscribe, () => online)
}
