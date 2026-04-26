import { Navigate, Outlet } from "react-router-dom"
import { useAuth } from "../auth"
import { useTranslation } from "react-i18next"

export default function ProtectedRoute() {
  const { user, loading } = useAuth()
  const { t } = useTranslation()
  if (loading) return <p className="text-zinc-500">{t("common.loading")}</p>
  if (!user) return <Navigate to="/login" replace />
  return <Outlet />
}
