import { Controller } from "@hotwired/stimulus"

// The saved blocks side panel as a drawer below 1280 px (NUTRI-053): the
// header's «Bloques» button opens it from the right over a backdrop;
// Escape, the backdrop, its close button or picking «Aplicar» close it and
// focus returns to the button. From 1280 px the panel is a static column
// (CSS) and this does nothing visible.
export default class extends Controller {
  static targets = ["panel", "backdrop", "button"]

  connect() {
    this.onKeydown = (event) => {
      if (event.key === "Escape" && this.isOpen) this.close()
    }
    this.onCache = () => this.hide()
    document.addEventListener("keydown", this.onKeydown)
    document.addEventListener("turbo:before-cache", this.onCache)
  }

  disconnect() {
    document.removeEventListener("keydown", this.onKeydown)
    document.removeEventListener("turbo:before-cache", this.onCache)
  }

  get isOpen() {
    return this.hasPanelTarget && this.panelTarget.hasAttribute("data-open")
  }

  open() {
    if (!this.hasPanelTarget) return
    this.panelTarget.setAttribute("data-open", "")
    if (this.hasBackdropTarget) this.backdropTarget.hidden = false
    if (this.hasButtonTarget) this.buttonTarget.setAttribute("aria-expanded", "true")
    this.panelTarget.querySelector("input[type=search]")?.focus({ preventScroll: true })
  }

  // Picking «Aplicar» (a link) leaves the focus to the dialog it opens.
  close(event) {
    if (!this.hide()) return
    if (this.hasButtonTarget && !event?.target?.closest?.("a")) this.buttonTarget.focus({ preventScroll: true })
  }

  hide() {
    if (!this.isOpen) return false
    this.panelTarget.removeAttribute("data-open")
    if (this.hasBackdropTarget) this.backdropTarget.hidden = true
    if (this.hasButtonTarget) this.buttonTarget.setAttribute("aria-expanded", "false")
    return true
  }
}
