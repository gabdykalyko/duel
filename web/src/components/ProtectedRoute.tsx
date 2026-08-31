import { Navigate, Outlet, useLocation } from "react-router-dom"
import { useAuth } from "../auth"
import { useTranslation } from "react-i18next"

export default function ProtectedRoute() {
  const { user, loading } = useAuth()
  const { t } = useTranslation()
  const location = useLocation()

  if (loading) return <p className="text-muted-foreground">{t("common.loading")}</p>
  if (!user) return <Navigate to="/login" replace />

  // A player who has neither answered nor skipped the questions has no starting
  // point at all; ask once, then never again.
  if (!user.onboarded_at && location.pathname !== "/welcome") {
    return <Navigate to="/welcome" replace />
  }

  return <Outlet />
}
