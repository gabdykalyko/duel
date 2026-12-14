import { Share } from "react-native"

// Handing a link on: the phone's share sheet here, the clipboard (or the
// browser's own share sheet) in the web build (share.web.ts).

/** The label for the extra share button next to WhatsApp and Telegram. */
export const SHARE_MORE_KEY = "matches.share_more"

/** "copied" when the link went to the clipboard, so the button can say so. */
export async function shareLink(message: string, url: string): Promise<"shared" | "copied"> {
  await Share.share({ message: `${message}\n${url}` })
  return "shared"
}
