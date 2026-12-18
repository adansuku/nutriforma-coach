import { Controller } from "@hotwired/stimulus"

// The AI brief form (NUTRI-055, block kinds NUTRI-056): shows only the field
// groups of the chosen kind. Each group lists the kinds it applies to in
// `data-kinds` (space separated, e.g. "training_week training_program"), so
// a group can be shared (the sport of exercises and training blocks) or nested
// (the weeks of a program inside the training fields). Hidden groups are
// disabled too, so they aren't submitted. Without JavaScript every field stays
// visible and the server keeps only the ones that apply to the kind.
export default class extends Controller {
  static targets = ["kind", "group"]

  connect() {
    this.update()
  }

  update() {
    const kind = this.kindTargets.find((input) => input.checked)?.value
    this.groupTargets.forEach((group) => {
      const kinds = (group.dataset.kinds || "").split(/\s+/).filter(Boolean)
      const visible = !kind || kinds.includes(kind)
      group.hidden = !visible
      group.disabled = !visible
    })
  }
}
