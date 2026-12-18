import { Controller } from "@hotwired/stimulus"

// The AI brief form (NUTRI-055): shows only the fields of the chosen kind —
// exercises (sport, level, material) or recipes (meal, diet, allergens). The
// other group is hidden and disabled, so it isn't submitted. Without
// JavaScript every field stays visible and the server uses the ones that
// apply to the kind.
export default class extends Controller {
  static targets = ["kind", "group"]

  connect() {
    this.update()
  }

  update() {
    const kind = this.kindTargets.find((input) => input.checked)?.value
    this.groupTargets.forEach((group) => {
      const visible = !kind || group.dataset.kind === kind
      group.hidden = !visible
      group.disabled = !visible
    })
  }
}
