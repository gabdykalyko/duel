import { Controller } from "@hotwired/stimulus"
import { Turbo } from "@hotwired/turbo-rails"

// While an arena is on, courts change hands every few minutes; nobody should
// have to reload to learn they are on court 3 (the app polls every 10 s).
// A refresh morphs the page in place, and waits while someone is typing a
// score or has a form open.
export default class extends Controller {
  static values = { every: { type: Number, default: 10000 } }

  connect() {
    this.timer = setInterval(() => this.refresh(), this.everyValue)
  }

  disconnect() {
    clearInterval(this.timer)
  }

  refresh() {
    if (document.hidden) return
    const active = document.activeElement
    if (active && active.matches("input, textarea, select") && active.value) return
    if (this.element.querySelector("details[open]")) return
    Turbo.visit(window.location.href, { action: "replace" })
  }
}
