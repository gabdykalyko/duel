import { createContext, useCallback, useContext, useEffect, useMemo, useState } from "react"
import type { ReactNode } from "react"
import { isAxiosError } from "axios"
import { deleteAccount as apiDeleteAccount, getMe, getToken, logout as apiLogout, requestOtp, setToken, verifyOtp } from "./api"
import type { OtpChannel, User } from "./api"
import { resetCable } from "./cable"

interface AuthState {
  user: User | null
  loading: boolean
  /** Step one of the only way in: ask for a code. */
  requestCode: (phone: string, channel?: OtpChannel) => Promise<void>
  /** Step two. Returns true when the number had no account yet. */
  verifyCode: (phone: string, code: string) => Promise<boolean>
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

  const refresh = useCallback(async () => {
    if (!getToken()) {
      setUser(null)
      setLoading(false)
      return
    }
    try {
      const u = await getMe()
      setUser(u)
      setUnreachable(false)
    } catch (e) {
      // Only the API saying the token is no good ends the session. Anything
      // else — no network on the metro, a 429, a deploy — used to wipe the
      // token too, and a player opening the app offline had to get a new code.
      if (isAxiosError(e) && e.response?.status === 401) {
        setToken(null)
        setUser(null)
        setUnreachable(false)
      } else {
        setUnreachable(true)
      }
    } finally {
      setLoading(false)
    }
  }, [])

  useEffect(() => {
    refresh()
  }, [refresh])

  const requestCode = useCallback(async (phone: string, channel?: OtpChannel) => {
    await requestOtp(phone, channel)
  }, [])

  const verifyCode = useCallback(async (phone: string, code: string) => {
    const { user, new_user } = await verifyOtp(phone, code)
    // The socket URL carries the token, so a new session needs a new socket.
    resetCable()
    setUser(user)
    return new_user
  }, [])

  const logout = useCallback(async () => {
    await apiLogout()
    resetCable()
    setUser(null)
  }, [])

  const deleteAccount = useCallback(async () => {
    await apiDeleteAccount()
    resetCable()
    setUser(null)
  }, [])

  const value = useMemo(
    () => ({ user, loading, requestCode, verifyCode, logout, deleteAccount, refresh, unreachable }),
    [user, loading, requestCode, verifyCode, logout, deleteAccount, refresh, unreachable],
  )

  return <AuthContext.Provider value={value}>{children}</AuthContext.Provider>
}

export function useAuth(): AuthState {
  const ctx = useContext(AuthContext)
  if (!ctx) throw new Error("useAuth must be used inside AuthProvider")
  return ctx
}
