import { Controller } from "@hotwired/stimulus"

// Live character count of a text field against its maximum (NUTRI-057 image
// style prompts): "120 / 2000". Near the limit (90 %) the counter turns to
// the warning tone ([data-near-limit]). The field's own maxlength enforces
// the limit; the counter is decorative (aria-hidden).
export default class extends Controller {
  static targets = ["input", "output"]
  static values = { max: Number }

  connect() {
    this.update()
  }

  update() {
    if (!this.hasInputTarget || !this.hasOutputTarget) return

    const length = this.inputTarget.value.length
    this.outputTarget.textContent = `${length} / ${this.maxValue}`
    this.outputTarget.toggleAttribute("data-near-limit", length >= this.maxValue * 0.9)
  }
}
