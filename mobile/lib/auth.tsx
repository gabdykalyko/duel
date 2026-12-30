import { createContext, useCallback, useContext, useEffect, useMemo, useRef, useState } from "react"
import type { ReactNode } from "react"
import { AppState, Linking, Platform } from "react-native"
import i18n from "i18next"
import { isAxiosError } from "axios"
import { deleteAccount as apiDeleteAccount, getMe, logout as apiLogout, pollTelegramLogin, startTelegramLogin } from "./api"
import { forgetSession, mayBeSignedIn } from "./session"
import { reserveTelegramWindow } from "./telegramWindow"
import { queryClient } from "./client"
import { cacheEpoch, readCache, writeCache } from "./offline"
import { registerThisDevice, unregisterThisDevice } from "./push"
import type { User } from "./api"

/** How a Telegram sign-in ended, for the login screen to say. */
export type TelegramOutcome = "signedIn" | "rejected" | "expired" | "suspended" | "cancelled" | "failed" | "lost" | "offline"

const POLL_MS = 2000
const TIMEOUT_MS = 10 * 60 * 1000

interface AuthState {
  user: User | null
  loading: boolean
  /** The only way in, as on the site and in the owner's other projects:
   *  shows the code (`signInCode`) for the person to open the bot with, and
   *  waits (polling) until they confirm there. The root layout routes a new account into onboarding. */
  signInWithTelegram: () => Promise<{ outcome: TelegramOutcome; error?: string }>
  /** Stops a sign-in that is waiting. */
  cancelTelegram: () => void
  /** The two digits to press in the bot, while a sign-in waits for them.
   *  Telegram is then opened by the person, under the code: opening it at once
   *  would cover the code before it is read. */
  signInCode: string | null
  /** Opens the bot again for the sign-in that is waiting (a closed tab, a
   *  blocked popup). */
  reopenTelegram: () => void
  logout: () => Promise<void>
  deleteAccount: () => Promise<void>
  refresh: () => Promise<void>
  /** Signed in, but the API could not be reached (offline, rate-limited, down):
   *  show "no connection" and a retry, never the sign-in screen. */
  unreachable: boolean
}

const AuthContext = createContext<AuthState | null>(null)

export function AuthProvider({ children }: { children: ReactNode }) {
  const [user, setUser] = useState<User | null>(null)
  const [loading, setLoading] = useState(true)
  const [unreachable, setUnreachable] = useState(false)
  const telegramUrl = useRef<string | null>(null)
  const [signInCode, setSignInCode] = useState<string | null>(null)

  // The profile's language wins once somebody is signed in, on every device.
  useEffect(() => {
    if (user?.locale && user.locale !== i18n.resolvedLanguage) i18n.changeLanguage(user.locale)
  }, [user?.locale])

  // Signed in: register this phone for push (asks permission once; nothing
  // happens in a simulator or without an EAS project yet).
  const userId = user?.id
  useEffect(() => {
    if (!userId) return
    registerThisDevice(i18n.t("notifications.title"), i18n.resolvedLanguage || "ru").catch(() => {})
  }, [userId])

  const refresh = useCallback(async () => {
    // Signed out is holding no token: nothing to ask the API.
    if (!(await mayBeSignedIn())) {
      setUser(null)
      setLoading(false)
      return
    }
    const asked = cacheEpoch()
    try {
      const me = await getMe()
      setUser(me)
      setUnreachable(false)
      writeCache("me", me, asked)
    } catch (e) {
      // Only the API saying the token is no good ends the session. Anything
      // else — no network on the metro, a 429, a deploy — used to wipe the
      // token too, and a player opening the app offline had to sign in again.
      if (isAxiosError(e) && e.response?.status === 401) {
        await forgetSession()
        queryClient.clear()
        setUser(null)
        setUnreachable(false)
      } else {
        // Offline with a profile from last time: in, with what was loaded
        // before (each screen says there is no connection).
        const kept = readCache<User>("me")
        if (kept) setUser((current) => current ?? kept)
        setUnreachable(true)
      }
    } finally {
      setLoading(false)
    }
  }, [])

  // On launch: a promise chain rather than a call to refresh(), so no state is
  // set from the effect's own body (react-hooks/set-state-in-effect).
  useEffect(() => {
    Promise.resolve().then(refresh)
  }, [refresh])

  // Bumped to stop a waiting sign-in (cancel, or a new one); `wake` asks
  // again at once when the player comes back from Telegram, instead of
  // leaving them looking at "waiting" for up to two seconds.
  const attempt = useRef(0)
  const wake = useRef<(() => void) | null>(null)

  // Back to the app after being offline: ask who we are again.
  const stale = useRef(false)
  useEffect(() => { stale.current = unreachable }, [unreachable])

  useEffect(() => {
    const sub = AppState.addEventListener("change", (state) => {
      if (state === "active" && stale.current) refresh()
      if (state === "active") wake.current?.()
    })
    return () => sub.remove()
  }, [refresh])

  const cancelTelegram = useCallback(() => {
    attempt.current += 1
    setSignInCode(null)
    wake.current?.()
  }, [])

  const signInWithTelegram = useCallback(async (): Promise<{ outcome: TelegramOutcome; error?: string }> => {
    const mine = ++attempt.current
    const tab = reserveTelegramWindow()
    const pause = () => new Promise<void>((resolve) => {
      const timer = setTimeout(done, POLL_MS)
      function done() { clearTimeout(timer); wake.current = null; resolve() }
      wake.current = done
    })
    try {
      const device = `Duel, ${Platform.OS === "ios" ? "iPhone" : "Android"}`
      const started = await startTelegramLogin(device)
      telegramUrl.current = started.url
      setSignInCode(started.code ?? null)
      // No code to read first (an API that does not send one): straight on.
      if (!started.code) await tab.open(started.url)

      // Whether a poll went unanswered: "expired" after that may be a
      // confirmed sign-in whose answer never arrived, not a slow player.
      let lost = false
      const startedAt = Date.now()
      while (Date.now() - startedAt < TIMEOUT_MS) {
        await pause()
        if (attempt.current !== mine) return { outcome: "cancelled" }
        // Coming back from Telegram can drop a request: ask again next time.
        const answer = await pollTelegramLogin(started.token, started.secret).catch(() => null)
        if (!answer) lost = true
        if (attempt.current !== mine) return { outcome: "cancelled" }
        if (answer?.status === "confirmed" && answer.user) {
          setUnreachable(false)
          setUser(answer.user)
          writeCache("me", answer.user)
          return { outcome: "signedIn" }
        }
        if (answer?.status === "rejected") return { outcome: "rejected" }
        if (answer?.status === "expired") return { outcome: lost ? "lost" : "expired" }
        if (answer?.status === "suspended") return { outcome: "suspended", error: answer.error }
      }
      return { outcome: lost ? "lost" : "expired" }
    } catch (e) {
      tab.close()
      // No answer at all is the connection, not a refusal.
      if (isAxiosError(e) && !e.response) return { outcome: "offline" }
      const message = isAxiosError(e) ? e.response?.data?.error : undefined
      return { outcome: "failed", error: message }
    } finally {
      if (attempt.current === mine) setSignInCode(null)
    }
  }, [])

  const reopenTelegram = useCallback(() => {
    if (telegramUrl.current) Linking.openURL(telegramUrl.current)
  }, [])

  const logout = useCallback(async () => {
    await unregisterThisDevice()
    await apiLogout()
    // Nothing one player saw stays cached for the next one on this device.
    queryClient.clear()
    setUser(null)
  }, [])

  const deleteAccount = useCallback(async () => {
    await apiDeleteAccount()
    queryClient.clear()
    setUser(null)
  }, [])

  const value = useMemo(
    () => ({ user, loading, signInWithTelegram, cancelTelegram, signInCode, reopenTelegram, logout, deleteAccount, refresh, unreachable }),
    [user, loading, signInWithTelegram, cancelTelegram, signInCode, reopenTelegram, logout, deleteAccount, refresh, unreachable],
  )
  return <AuthContext.Provider value={value}>{children}</AuthContext.Provider>
}

export function useAuth(): AuthState {
  const ctx = useContext(AuthContext)
  if (!ctx) throw new Error("useAuth must be used inside AuthProvider")
  return ctx
}
