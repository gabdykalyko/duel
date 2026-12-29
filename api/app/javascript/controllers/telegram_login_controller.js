import { Controller } from "@hotwired/stimulus"

// "Войти через Telegram" on the site: the same flow as the app and the same
// endpoints (TelegramLoginsController, STANDARDS §2), with the session cookie
// as the credential.
//
// The answer also carries two digits: shown while waiting, pressed in the bot.
//
// 1. The token and the secret are made here, and POST /auth/telegram answers
//    with the t.me link. It is a link under the code, never opened by itself:
//    on a phone Telegram would cover the code before anyone had read it.
// 2. Every 2 s, POST /auth/telegram/session with the secret and this page's
//    CSRF token; the first poll after "✅ Подтвердить" in the bot gets the
//    session cookie, once. The secret never leaves this page.
// 3. Signed in: on to where the visitor was going.
export default class extends Controller {
  static targets = ["consent", "start", "waiting", "error", "codeBox", "code", "open"]
  static values = { api: String, next: String, messages: Object }

  disconnect() {
    this.stop()
  }

  async begin(event) {
    event.preventDefault()
    this.say(null)
    if (!this.consentTarget.checked) return this.say(this.messagesValue.consent)

    this.token = randomString(32)
    this.secret = randomString(43)
    try {
      const res = await fetch(`${this.apiValue}/auth/telegram`, {
        method: "POST",
        credentials: "same-origin",
        headers: { "Content-Type": "application/json", Accept: "application/json" },
        body: JSON.stringify({ token: this.token, secret: this.secret, accept_terms: true, match_code: true }),
      })
      const body = await res.json().catch(() => ({}))
      if (!res.ok) {
        return this.say(body.error || this.messagesValue.failed)
      }
      this.openTarget.href = body.url
      this.codeTarget.textContent = body.code || ""
      this.codeBoxTarget.hidden = !body.code
    } catch {
      return this.say(this.messagesValue.failed)
    }

    this.startTarget.hidden = true
    this.waitingTarget.hidden = false
    this.openTarget.focus()
    this.timer = setInterval(() => this.poll(), 2000)
  }

  cancel(event) {
    event?.preventDefault()
    this.stop()
    this.waitingTarget.hidden = true
    this.startTarget.hidden = false
  }

  async poll() {
    if (this.polling) return
    this.polling = true
    try {
      const res = await fetch(`${this.apiValue}/auth/telegram/session`, {
        method: "POST",
        credentials: "same-origin",
        headers: { "Content-Type": "application/json", Accept: "application/json", "X-CSRF-Token": csrfToken() },
        body: JSON.stringify({ token: this.token, secret: this.secret }),
      })
      const body = await res.json().catch(() => ({}))
      if (res.ok && body.status === "confirmed") {
        this.stop()
        // A full load: signing in replaced the session and its CSRF token.
        window.location.assign(this.nextValue)
      } else if (res.status === 410) {
        this.cancel()
        this.say(body.status === "rejected" ? this.messagesValue.rejected : this.messagesValue.expired)
      } else if (res.status === 403 || res.status === 422) {
        this.cancel()
        this.say(body.error || this.messagesValue.failed)
      }
      // Pending, or the network hiccuped: ask again in two seconds.
    } catch {
      // Offline for a moment: keep waiting.
    } finally {
      this.polling = false
    }
  }

  stop() {
    if (this.timer) clearInterval(this.timer)
    this.timer = null
  }

  say(message) {
    this.errorTarget.textContent = message || ""
    this.errorTarget.hidden = !message
  }
}

const ALPHABET = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789"

// Uniform over the alphabet: a byte from 248 up is thrown away, not folded in.
function randomString(length) {
  let out = ""
  while (out.length < length) {
    for (const b of crypto.getRandomValues(new Uint8Array(length))) {
      if (b < 248 && out.length < length) out += ALPHABET[b % ALPHABET.length]
    }
  }
  return out
}

function csrfToken() {
  return document.querySelector('meta[name="csrf-token"]')?.content || ""
}
