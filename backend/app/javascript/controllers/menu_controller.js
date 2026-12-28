import { Controller } from "@hotwired/stimulus"

// Disclosure menu (NUTRI-073): the mobile nav of the backoffice and the
// organization popover of the narrow rail. Toggles the panel's `hidden` and
// the button's aria-expanded (and its aria-label, when the button carries
// data-label-open/data-label-close). Escape, a click outside and a Turbo
// navigation close it.
export default class extends Controller {
  static targets = ["button", "panel"]

  connect() {
    this.onKeydown = (event) => {
      if (event.key !== "Escape" || !this.isOpen) return
      this.close()
      this.buttonTarget.focus()
    }
    this.onClick = (event) => {
      if (this.isOpen && !this.element.contains(event.target)) this.close()
    }
    this.onNavigate = () => this.close()

    document.addEventListener("keydown", this.onKeydown)
    document.addEventListener("click", this.onClick)
    document.addEventListener("turbo:visit", this.onNavigate)
    document.addEventListener("turbo:before-cache", this.onNavigate)
  }

  disconnect() {
    document.removeEventListener("keydown", this.onKeydown)
    document.removeEventListener("click", this.onClick)
    document.removeEventListener("turbo:visit", this.onNavigate)
    document.removeEventListener("turbo:before-cache", this.onNavigate)
  }

  toggle() {
    this.isOpen ? this.close() : this.open()
  }

  open() {
    this.panelTarget.hidden = false
    this.sync(true)
  }

  close() {
    if (!this.hasPanelTarget || !this.isOpen) return
    this.panelTarget.hidden = true
    this.sync(false)
  }

  get isOpen() {
    return !this.panelTarget.hidden
  }

  sync(open) {
    this.buttonTarget.setAttribute("aria-expanded", String(open))
    const label = open ? this.buttonTarget.dataset.labelClose : this.buttonTarget.dataset.labelOpen
    if (label) this.buttonTarget.setAttribute("aria-label", label)
  }
}
