import { Controller } from "@hotwired/stimulus"

// «Copiar» button of an invitation code or link (NUTRI-073). The button is
// hidden in the markup and only shown when the Clipboard API is available;
// otherwise the value stays selectable (select-all). After copying, the
// button reads «Copiado» for a moment and a live region announces it.
export default class extends Controller {
  static targets = ["source", "button", "label", "status"]
  static values = { copied: String }

  connect() {
    if (navigator.clipboard?.writeText) this.buttonTarget.hidden = false
  }

  disconnect() {
    clearTimeout(this.timer)
  }

  async copy() {
    try {
      await navigator.clipboard.writeText(this.sourceTarget.textContent.trim())
    } catch {
      this.selectSource()
      return
    }
    this.idleLabel ??= this.labelTarget.textContent
    this.labelTarget.textContent = this.copiedValue
    this.statusTarget.textContent = this.copiedValue
    this.buttonTarget.dataset.copied = "true"
    clearTimeout(this.timer)
    this.timer = setTimeout(() => this.reset(), 2000)
  }

  reset() {
    this.labelTarget.textContent = this.idleLabel
    this.statusTarget.textContent = ""
    delete this.buttonTarget.dataset.copied
  }

  // Fallback when the browser refuses the write: select the text so the
  // user can copy it by hand.
  selectSource() {
    const range = document.createRange()
    range.selectNodeContents(this.sourceTarget)
    const selection = window.getSelection()
    selection.removeAllRanges()
    selection.addRange(range)
  }
}
