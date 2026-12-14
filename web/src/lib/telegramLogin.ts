import { useCallback, useEffect, useRef, useState } from "react"
import { getTelegramLogin, pollTelegramLogin, startTelegramLogin, unwrapError } from "../api"
import type { User } from "../api"

const POLL_MS = 2000
const TIMEOUT_MS = 10 * 60 * 1000

/** URL-safe random text; 24 bytes make the 32 characters the API expects. */
function randomString(bytes: number): string {
  const data = crypto.getRandomValues(new Uint8Array(bytes))
  return btoa(String.fromCharCode(...data)).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "")
}

export type TelegramLoginState = "idle" | "waiting" | "done" | "rejected" | "expired" | "suspended" | "error"

/**
 * "Sign in with Telegram", the way dentistry and mybudget do it: make a token
 * (it goes into the t.me link) and a secret (it stays in this tab), open the
 * bot inside the click so no popup blocker interferes, then poll until the
 * person confirms in Telegram. `onDone` gets the account and whether it is new.
 */
export function useTelegramLogin(onDone: (user: User, isNew: boolean) => void) {
  const [linkPrefix, setLinkPrefix] = useState<string | null | undefined>(undefined)
  const [state, setState] = useState<TelegramLoginState>("idle")
  const [link, setLink] = useState<string | null>(null)
  const [error, setError] = useState<string | null>(null)
  const timer = useRef<number | null>(null)
  const attempt = useRef(0)
  const onDoneRef = useRef(onDone)
  useEffect(() => {
    onDoneRef.current = onDone
  }, [onDone])

  useEffect(() => {
    getTelegramLogin()
      .then((info) => setLinkPrefix(info.enabled ? info.link_prefix : null))
      .catch(() => setLinkPrefix(null))
    return () => {
      if (timer.current) window.clearTimeout(timer.current)
    }
  }, [])

  const stop = useCallback(() => {
    attempt.current += 1
    if (timer.current) window.clearTimeout(timer.current)
    timer.current = null
  }, [])

  const cancel = useCallback(() => {
    stop()
    setState("idle")
  }, [stop])

  const begin = useCallback(async () => {
    if (!linkPrefix) return
    stop()
    const mine = attempt.current
    const token = randomString(24)
    const secret = randomString(32)
    const url = `${linkPrefix}${token}`
    setLink(url)
    setError(null)
    window.open(url, "_blank", "noopener")
    setState("waiting")

    try {
      await startTelegramLogin(token, secret)
    } catch (err) {
      setError(unwrapError(err).message)
      setState("error")
      return
    }

    const startedAt = Date.now()
    const tick = async () => {
      if (attempt.current !== mine) return
      if (Date.now() - startedAt > TIMEOUT_MS) return setState("expired")
      try {
        const result = await pollTelegramLogin(token, secret)
        if (attempt.current !== mine) return
        if (result.status === "confirmed" && result.user) {
          setState("done")
          onDoneRef.current(result.user, Boolean(result.new_user))
          return
        }
        if (result.status === "suspended") {
          setError(result.error ?? null)
          return setState("suspended")
        }
        if (result.status === "rejected" || result.status === "expired") return setState(result.status)
      } catch {
        // A dropped request (a phone coming back from Telegram): ask again.
      }
      timer.current = window.setTimeout(tick, POLL_MS)
    }
    timer.current = window.setTimeout(tick, POLL_MS)
  }, [linkPrefix, stop])

  return {
    /** undefined while asking the API, null when this deployment has no bot. */
    available: linkPrefix === undefined ? undefined : linkPrefix !== null,
    state,
    link,
    error,
    begin,
    cancel,
  }
}
