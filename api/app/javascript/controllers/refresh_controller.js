import { Controller } from "@hotwired/stimulus"
import { Turbo } from "@hotwired/turbo-rails"

// Asks for the same page every so often and morphs it in place: an arena's
// courts change hands every few minutes (the app polls every 10 s), and a
// chat falls back to this when the socket is not connected (tunnels and
// proxies eat WebSockets; the app's poll is every 3 s).
//   data-refresh-every-value      ms between refreshes
//   data-refresh-unless-live-value skip while a <turbo-cable-stream-source> inside is connected
//   data-refresh-hold-value       wait while someone is typing or has a form open (default)
export default class extends Controller {
  static values = { every: { type: Number, default: 10000 }, unlessLive: Boolean, hold: { type: Boolean, default: true } }

  connect() {
    this.timer = setInterval(() => this.refresh(), this.everyValue)
  }

  disconnect() {
    clearInterval(this.timer)
  }

  refresh() {
    if (document.hidden) return
    if (this.unlessLiveValue && this.element.querySelector("turbo-cable-stream-source[connected]")) return
    if (this.holdValue) {
      const active = document.activeElement
      if (active && active.matches("input, textarea, select") && active.value) return
      if (this.element.querySelector("details[open]")) return
    }
    Turbo.visit(window.location.href, { action: "replace" })
  }
}
