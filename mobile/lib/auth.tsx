import { createContext, useCallback, useContext, useEffect, useMemo, useRef, useState } from "react"
import type { ReactNode } from "react"
import { AppState, Linking, Platform } from "react-native"
import i18n from "i18next"
import { isAxiosError } from "axios"
import { deleteAccount as apiDeleteAccount, getMe, logout as apiLogout, pollTelegramLogin, startTelegramLogin } from "./api"
import { forgetSession, mayBeSignedIn } from "./session"
import { reserveTelegramWindow } from "./telegramWindow"
import { queryClient } from "./client"
import { registerThisDevice, unregisterThisDevice } from "./push"
import type { User } from "./api"

/** How a Telegram sign-in ended, for the login screen to say. */
export type TelegramOutcome = "signedIn" | "rejected" | "expired" | "suspended" | "cancelled" | "failed"

const POLL_MS = 2000
const TIMEOUT_MS = 10 * 60 * 1000

interface AuthState {
  user: User | null
  loading: boolean
  /** The only way in, as on the site and in the owner's other projects:
   *  opens the bot in Telegram and waits (polling) until the person confirms
   *  there. The root layout routes a new account into onboarding. */
  signInWithTelegram: () => Promise<{ outcome: TelegramOutcome; error?: string }>
  /** Stops a sign-in that is waiting. */
  cancelTelegram: () => void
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

  // The profile's language wins once somebody is signed in, on every device.
  useEffect(() => {
    if (user?.locale && user.locale !== i18n.resolvedLanguage) i18n.changeLanguage(user.locale)
  }, [user?.locale])

  // Signed in on a phone: register it for push (asks permission once; nothing
  // happens on the web build, in a simulator or without an EAS project yet).
  const userId = user?.id
  useEffect(() => {
    if (!userId) return
    registerThisDevice(i18n.t("notifications.title"), i18n.resolvedLanguage || "ru").catch(() => {})
  }, [userId])

  const refresh = useCallback(async () => {
    // The phone knows it is signed out when it holds no token; the web build
    // cannot read its httpOnly cookie, so it always asks and a 401 answers.
    if (!(await mayBeSignedIn())) {
      setUser(null)
      setLoading(false)
      return
    }
    try {
      setUser(await getMe())
      setUnreachable(false)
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

  useEffect(() => {
    const sub = AppState.addEventListener("change", (state) => {
      if (state === "active") wake.current?.()
    })
    return () => sub.remove()
  }, [])

  const cancelTelegram = useCallback(() => {
    attempt.current += 1
    wake.current?.()
  }, [])

  const signInWithTelegram = useCallback(async (): Promise<{ outcome: TelegramOutcome; error?: string }> => {
    const mine = ++attempt.current
    // Before any await: the web build may open a tab only inside the click.
    const tab = reserveTelegramWindow()
    const pause = () => new Promise<void>((resolve) => {
      const timer = setTimeout(done, POLL_MS)
      function done() { clearTimeout(timer); wake.current = null; resolve() }
      wake.current = done
    })
    try {
      const device = `Duel, ${Platform.OS === "ios" ? "iPhone" : Platform.OS === "android" ? "Android" : "web"}`
      const started = await startTelegramLogin(device)
      telegramUrl.current = started.url
      await tab.open(started.url)

      const startedAt = Date.now()
      while (Date.now() - startedAt < TIMEOUT_MS) {
        await pause()
        if (attempt.current !== mine) return { outcome: "cancelled" }
        // Coming back from Telegram can drop a request: ask again next time.
        const answer = await pollTelegramLogin(started.token, started.secret).catch(() => null)
        if (attempt.current !== mine) return { outcome: "cancelled" }
        if (answer?.status === "confirmed" && answer.user) {
          setUnreachable(false)
          setUser(answer.user)
          return { outcome: "signedIn" }
        }
        if (answer?.status === "rejected" || answer?.status === "expired") return { outcome: answer.status }
        if (answer?.status === "suspended") return { outcome: "suspended", error: answer.error }
      }
      return { outcome: "expired" }
    } catch (e) {
      tab.close()
      const message = isAxiosError(e) ? e.response?.data?.error : undefined
      return { outcome: "failed", error: message }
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
    () => ({ user, loading, signInWithTelegram, cancelTelegram, reopenTelegram, logout, deleteAccount, refresh, unreachable }),
    [user, loading, signInWithTelegram, cancelTelegram, reopenTelegram, logout, deleteAccount, refresh, unreachable],
  )
  return <AuthContext.Provider value={value}>{children}</AuthContext.Provider>
}

export function useAuth(): AuthState {
  const ctx = useContext(AuthContext)
  if (!ctx) throw new Error("useAuth must be used inside AuthProvider")
  return ctx
}
