import { Controller } from "@hotwired/stimulus"

// Submits its form as soon as a field changes (the organization switcher,
// NUTRI-073). The submit button stays for browsers without JavaScript and is
// hidden once this controller connects.
export default class extends Controller {
  static targets = ["button"]

  connect() {
    if (this.hasButtonTarget) this.buttonTarget.hidden = true
  }

  submit() {
    this.element.requestSubmit()
  }
}
