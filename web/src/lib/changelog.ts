import { useEffect, useState } from "react"
import { getChangelog } from "../api"

// The newest entry this browser has opened "What's new" on. Per device on
// purpose: a dot that follows you between phone and laptop is not worth a
// column and a request.
const SEEN_KEY = "duel.changelog_seen"
const SEEN_EVENT = "duel:changelog-seen"

function seenId(): number {
  try { return Number(localStorage.getItem(SEEN_KEY) || 0) } catch { return 0 }
}

export function markChangelogSeen(latestId: number) {
  try { localStorage.setItem(SEEN_KEY, String(latestId)) } catch { /* private mode */ }
  window.dispatchEvent(new Event(SEEN_EVENT))
}

/** Whether there is an entry newer than the last one seen here; clears the moment the page is opened. */
export function useChangelogUnseen(): boolean {
  const [latest, setLatest] = useState(0)
  const [seen, setSeen] = useState(seenId)

  useEffect(() => {
    getChangelog().then((entries) => setLatest(entries[0]?.id ?? 0)).catch(() => setLatest(0))
    const onSeen = () => setSeen(seenId())
    window.addEventListener(SEEN_EVENT, onSeen)
    return () => window.removeEventListener(SEEN_EVENT, onSeen)
  }, [])

  return latest > seen
}
