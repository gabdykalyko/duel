import { Navigate, Outlet, useLocation } from "react-router-dom"
import { useAuth } from "../auth"
import { useTranslation } from "react-i18next"

export default function ProtectedRoute() {
  const { user, loading, unreachable, refresh } = useAuth()
  const { t } = useTranslation()
  const location = useLocation()

  if (loading) return <p className="text-muted-foreground">{t("common.loading")}</p>
  // Signed in, but the API cannot be reached: a retry, not the sign-in form —
  // the token is still there.
  if (!user && unreachable) {
    return (
      <div className="max-w-md mx-auto text-center py-16">
        <p className="text-lg font-semibold">{t("common.unreachable")}</p>
        <p className="text-sm text-muted-foreground mt-1">{t("common.unreachable_hint")}</p>
        <button className="mt-4 h-9 px-4 rounded-lg bg-primary text-primary-foreground text-sm font-medium" onClick={() => refresh()}>
          {t("common.retry")}
        </button>
      </div>
    )
  }
  if (!user) return <Navigate to="/login" replace />

  // A player who has neither answered nor skipped the questions has no starting
  // point at all; ask once, then never again.
  if (!user.onboarded_at && location.pathname !== "/welcome") {
    return <Navigate to="/welcome" replace />
  }

  return <Outlet />
}
