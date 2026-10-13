import { createContext, useCallback, useContext, useEffect, useMemo, useState } from "react"
import type { ReactNode } from "react"
import { deleteAccount as apiDeleteAccount, getMe, loadToken, logout as apiLogout, requestOtp, setToken, verifyOtp } from "./api"
import type { OtpChannel, User } from "./api"

interface AuthState {
  user: User | null
  loading: boolean
  requestCode: (phone: string, channel?: OtpChannel) => Promise<void>
  /** Returns true when the number had no account yet. */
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
    const token = await loadToken()
    if (!token) {
      setUser(null)
      setLoading(false)
      return
    }
    try {
      setUser(await getMe())
    } catch {
      await setToken(null)
      setUser(null)
    } finally {
      setLoading(false)
    }
  }, [])

  // On launch: a promise chain rather than a call to refresh(), so no state is
  // set from the effect's own body (react-hooks/set-state-in-effect).
  useEffect(() => {
    Promise.resolve().then(refresh)
  }, [refresh])

  const requestCode = useCallback(async (phone: string, channel?: OtpChannel) => {
    await requestOtp(phone, channel)
  }, [])

  const verifyCode = useCallback(async (phone: string, code: string) => {
    const { user, new_user } = await verifyOtp(phone, code)
    setUser(user)
    return new_user
  }, [])

  const logout = useCallback(async () => {
    await apiLogout()
    setUser(null)
  }, [])

  const deleteAccount = useCallback(async () => {
    await apiDeleteAccount()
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
