import { Controller } from "@hotwired/stimulus"

// «Рядом со мной» on the feed: asks the browser where the player is and opens
// the feed with ?near=lat,lng — for that answer only; the site keeps nothing
// (OpenGameFeed). Refused or unavailable: the message, and the feed as it was.
export default class extends Controller {
  static targets = ["label", "denied"]
  static values = { url: String, locating: String }

  locate(event) {
    event.preventDefault()
    if (!navigator.geolocation) return this.refused()
    this.labelTarget.textContent = this.locatingValue
    navigator.geolocation.getCurrentPosition(
      (position) => {
        const url = new URL(this.urlValue, window.location.href)
        url.searchParams.set("near", `${position.coords.latitude.toFixed(4)},${position.coords.longitude.toFixed(4)}`)
        window.Turbo.visit(url.toString())
      },
      () => this.refused(),
      { maximumAge: 5 * 60 * 1000, timeout: 15000 },
    )
  }

  refused() {
    this.deniedTarget.hidden = false
    this.labelTarget.textContent = this.labelTarget.dataset.label
  }
}
