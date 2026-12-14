// A browser lets a page open a tab only inside the click that asked for it,
// and the t.me link is known only after the start request comes back. So the
// tab is opened empty during the click and pointed at Telegram once the link
// arrives; if the browser refused even that, the waiting screen's "Open
// Telegram again" is a fresh click that will not be blocked.
export function reserveTelegramWindow() {
  const win = window.open("", "_blank")
  return {
    open: async (url: string) => {
      if (win && !win.closed) win.location.href = url
      else window.open(url, "_blank")
    },
    close: () => { if (win && !win.closed) win.close() },
  }
}
