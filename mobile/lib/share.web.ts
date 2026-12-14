// The web build: the browser's share sheet where there is one (phones), the
// clipboard everywhere else. The phone app's version is share.ts.

export const SHARE_MORE_KEY = "matches.share_copy"

export async function shareLink(message: string, url: string): Promise<"shared" | "copied"> {
  const nav = window.navigator as Navigator & { share?: (data: ShareData) => Promise<void> }
  if (typeof nav.share === "function" && window.matchMedia("(pointer: coarse)").matches) {
    try {
      await nav.share({ text: message, url })
      return "shared"
    } catch {
      // Dismissed, or not allowed here: fall back to the clipboard.
    }
  }
  await nav.clipboard.writeText(url)
  return "copied"
}
