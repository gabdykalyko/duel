import { useState } from "react"
import { useTranslation } from "react-i18next"
import { type MatchShareLink, telegramUrl, unwrapError, whatsappUrl } from "../api"
import { Button } from "./ui"
import { Share2 } from "lucide-react"

// "Share", then WhatsApp, Telegram and copy — for anything the API can make a
// share link for (a match, the year in numbers). The link unfurls into a card.
export default function ShareButtons({ load, onError }: { load: () => Promise<MatchShareLink>; onError: (e: string) => void }) {
  const { t } = useTranslation()
  const [link, setLink] = useState<MatchShareLink | null>(null)
  const [copied, setCopied] = useState(false)

  if (!link) {
    return (
      <div className="mt-2">
        <Button variant="ghost" onClick={async () => {
          try { setLink(await load()) } catch (e) { onError(unwrapError(e).message) }
        }}><Share2 className="size-4" aria-hidden="true" />{t("matches.share")}</Button>
      </div>
    )
  }
  const linkCls = "inline-flex items-center h-9 px-3 rounded-md text-sm font-medium text-white"
  return (
    <div className="flex flex-wrap gap-2 mt-2">
      <a href={whatsappUrl(link)} target="_blank" rel="noreferrer" className={`${linkCls} bg-[#25D366]`}>WhatsApp</a>
      <a href={telegramUrl(link)} target="_blank" rel="noreferrer" className={`${linkCls} bg-[#229ED9]`}>Telegram</a>
      <Button
        variant="ghost"
        onClick={async () => {
          await navigator.clipboard.writeText(`${link.message}\n${link.url}`)
          setCopied(true)
        }}
      >
        {copied ? t("matches.share_copied") : t("matches.share_copy")}
      </Button>
    </div>
  )
}
