import { Controller } from "@hotwired/stimulus"

// A switch or a file picker that acts at once, as in the app: the form goes
// as soon as its value changes (privacy, my courts, a new photo).
export default class extends Controller {
  submit() {
    this.element.requestSubmit()
  }
}
