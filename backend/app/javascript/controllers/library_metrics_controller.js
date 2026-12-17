import { Controller } from "@hotwired/stimulus"

// Metric chips of the library exercise form (NUTRI-051): only the metrics the
// chosen sport allows are shown. Hidden chips are disabled (not submitted)
// but keep their checked state, so switching back to a sport restores them.
// The model validates the metrics anyway; this only keeps the form honest.
export default class extends Controller {
  static targets = ["sport", "chip"]
  static values = { map: Object, all: Array }

  connect() {
    this.update()
  }

  update() {
    const sport = this.hasSportTarget ? this.sportTarget.value : ""
    const allowed = (sport && this.mapValue[sport]) || this.allValue

    this.chipTargets.forEach((chip) => {
      const visible = allowed.includes(chip.dataset.metric)
      chip.hidden = !visible
      const input = chip.querySelector("input")
      if (input) input.disabled = !visible
    })
  }
}
