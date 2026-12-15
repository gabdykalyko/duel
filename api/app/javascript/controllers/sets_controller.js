import { Controller } from "@hotwired/stimulus"

// "+ сет" on the score form: shows the next set row; the form starts with three.
export default class extends Controller {
  static targets = ["row", "more"]

  more() {
    const next = this.rowTargets.find((row) => row.hidden)
    if (next) next.hidden = false
    if (!this.rowTargets.some((row) => row.hidden)) this.moreTarget.hidden = true
  }
}
