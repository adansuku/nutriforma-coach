import { Controller } from "@hotwired/stimulus"

// GET filter form of the clients list (NUTRI-073). The form targets a Turbo
// Frame, so only the list is replaced: status chips submit at once, the
// search box after a short pause while typing. The submit button stays for
// browsers without JavaScript and is hidden once this controller connects.
export default class extends Controller {
  static targets = ["button"]
  static values = { delay: { type: Number, default: 300 } }

  connect() {
    if (this.hasButtonTarget) this.buttonTarget.hidden = true
  }

  disconnect() {
    clearTimeout(this.timer)
  }

  submit() {
    clearTimeout(this.timer)
    this.element.requestSubmit()
  }

  debouncedSubmit() {
    clearTimeout(this.timer)
    this.timer = setTimeout(() => this.element.requestSubmit(), this.delayValue)
  }
}
