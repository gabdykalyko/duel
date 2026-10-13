import { useEffect, useState } from "react"
import type { ReactNode } from "react"
import { useNavigate } from "react-router-dom"
import { useTranslation } from "react-i18next"
import { getSupport, openSupportConversation, unwrapError } from "../api"

// "Write to the developer": straight into a conversation with the person who
// makes Duel. Renders nothing when nobody is set up to answer, or when the
// person looking is the developer.
export default function WriteToDeveloper({ className, children }: { className?: string; children?: ReactNode }) {
  const { t } = useTranslation()
  const navigate = useNavigate()
  const [available, setAvailable] = useState(false)
  const [busy, setBusy] = useState(false)

  useEffect(() => {
    getSupport().then((s) => setAvailable(s.available)).catch(() => setAvailable(false))
  }, [])

  if (!available) return null
  return (
    <button
      type="button"
      disabled={busy}
      className={className}
      onClick={async () => {
        setBusy(true)
        try {
          navigate(`/chat/${await openSupportConversation()}`)
        } catch (e) {
          alert(unwrapError(e).message)
        } finally {
          setBusy(false)
        }
      }}
    >
      {children ?? t("support.title")}
    </button>
  )
}
