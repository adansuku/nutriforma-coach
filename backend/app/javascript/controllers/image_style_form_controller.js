import { Controller } from "@hotwired/stimulus"

// Image style form (NUTRI-057): the model select lists one <optgroup> per
// provider (data-provider); only the chosen provider's models stay enabled
// and visible, and when the selected model belongs to another provider the
// new provider's default (option[data-default="true"]) is picked. The hint
// of the chosen provider (test provider, missing key…) is the one shown.
// Without JavaScript every model is listed and the server validates the pair.
// The reference images picker says how many files were chosen (texts from the
// label's data-none / data-one / data-other, "{count}" replaced).
export default class extends Controller {
  static targets = ["provider", "model", "hint", "files", "filesLabel"]

  connect() {
    this.sync(false)
  }

  providerChanged() {
    this.sync(true)
  }

  sync(pickDefault) {
    if (!this.hasProviderTarget || !this.hasModelTarget) return

    const provider = this.providerTarget.value
    for (const group of this.modelTarget.querySelectorAll("optgroup")) {
      const own = group.dataset.provider === provider
      group.hidden = !own
      group.disabled = !own
    }
    const group = this.modelTarget.querySelector(`optgroup[data-provider="${CSS.escape(provider)}"]`)
    const selected = this.modelTarget.selectedOptions[0]
    if (group && (pickDefault || selected?.parentElement !== group)) {
      const option = group.querySelector("option[data-default='true']") || group.querySelector("option")
      if (option) option.selected = true
    }
    this.hintTargets.forEach((hint) => { hint.hidden = hint.dataset.provider !== provider })
  }

  filesChanged() {
    if (!this.hasFilesTarget || !this.hasFilesLabelTarget) return

    const count = this.filesTarget.files.length
    const label = this.filesLabelTarget.dataset
    const text = count === 0 ? label.none : count === 1 ? label.one : label.other.replace("{count}", count)
    this.filesLabelTarget.textContent = text
  }
}
