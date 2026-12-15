import { Controller } from "@hotwired/stimulus"

// The chat's message box. It is data-turbo-permanent, so a refresh never
// wipes what is being typed; it empties itself once a message is sent, and
// takes nothing more while one is on its way (Enter and a click at once sent
// it twice). Enter sends at a computer, Shift+Enter starts a new line.
export default class extends Controller {
  static targets = ["input", "button"]

  connect() {
    this.inputTarget.focus({ preventScroll: true })
  }

  start(event) {
    if (this.sending) {
      event.detail.formSubmission.stop()
      return
    }
    this.sending = true
    this.buttonTarget.disabled = true
  }

  sent(event) {
    this.sending = false
    this.buttonTarget.disabled = false
    if (event.detail.success) {
      this.element.reset()
      this.inputTarget.focus({ preventScroll: true })
    }
  }

  key(event) {
    if (event.key !== "Enter" || event.shiftKey || event.isComposing || matchMedia("(pointer: coarse)").matches) return
    event.preventDefault()
    if (!this.sending && this.inputTarget.value.trim()) this.element.requestSubmit()
  }
}
