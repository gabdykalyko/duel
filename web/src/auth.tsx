import { createContext, useCallback, useContext, useEffect, useMemo, useState } from "react"
import type { ReactNode } from "react"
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
}

const AuthContext = createContext<AuthState | null>(null)

export function AuthProvider({ children }: { children: ReactNode }) {
  const [user, setUser] = useState<User | null>(null)
  const [loading, setLoading] = useState(true)

  const refresh = useCallback(async () => {
    if (!getToken()) {
      setUser(null)
      setLoading(false)
      return
    }
    try {
      const u = await getMe()
      setUser(u)
    } catch {
      setToken(null)
      setUser(null)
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
    () => ({ user, loading, requestCode, verifyCode, logout, deleteAccount, refresh }),
    [user, loading, requestCode, verifyCode, logout, deleteAccount, refresh],
  )

  return <AuthContext.Provider value={value}>{children}</AuthContext.Provider>
}

export function useAuth(): AuthState {
  const ctx = useContext(AuthContext)
  if (!ctx) throw new Error("useAuth must be used inside AuthProvider")
  return ctx
}
