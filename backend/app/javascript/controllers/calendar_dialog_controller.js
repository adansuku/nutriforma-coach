import { Controller } from "@hotwired/stimulus"

// The calendar's modal dialog (NUTRI-053): a native <dialog> around the
// Turbo Frame `calendar_dialog`. Links and forms anywhere on the page that
// target the frame load into it; the first load opens the dialog
// (showModal: focus trapped, Escape closes it natively). Focus goes to the
// loaded view's [autofocus] field or its heading, and back to what opened
// the dialog when it closes. Close button / «Cancelar» call close (their
// href back to the calendar is the fallback without JavaScript); a click
// on the backdrop closes too. Closing forgets the frame's content, so the
// next opening starts fresh.
//
// Other code opens it by URL, setting the frame's src:
//   document.getElementById("calendar_dialog").src = url
// (calendar_dnd_controller does so for a block dropped on a day).
// Focusable now: connected, rendered and not visibility-hidden (a closed
// drawer or menu).
const visible = (element) =>
  element.isConnected &&
  (element.checkVisibility ? element.checkVisibility({ visibilityProperty: true }) : element.offsetParent !== null)

export default class extends Controller {
  static targets = ["frame"]

  connect() {
    // Only the dialog's own frame: a nested frame (the meal dialog's recipe
    // search) loading must not move the focus.
    this.onLoad = (event) => { if (event.target === this.frameTarget) this.loaded() }
    this.onFetch = () => {
      if (!this.element.open) this.opener = document.activeElement
    }
    this.onCache = () => this.close()
    // A response without the dialog's frame (a form that ends on another
    // page, e.g. «Guardar día como bloque» → the block's editor): visit it.
    this.onMissing = (event) => {
      if (event.target !== this.frameTarget) return
      event.preventDefault()
      event.detail.visit(event.detail.response)
    }
    this.frameTarget.addEventListener("turbo:frame-load", this.onLoad)
    this.frameTarget.addEventListener("turbo:frame-missing", this.onMissing)
    this.frameTarget.addEventListener("turbo:before-fetch-request", this.onFetch)
    document.addEventListener("turbo:before-cache", this.onCache)
    this.placeholder = this.frameTarget.innerHTML
  }

  disconnect() {
    this.frameTarget.removeEventListener("turbo:frame-load", this.onLoad)
    this.frameTarget.removeEventListener("turbo:frame-missing", this.onMissing)
    this.frameTarget.removeEventListener("turbo:before-fetch-request", this.onFetch)
    document.removeEventListener("turbo:before-cache", this.onCache)
  }

  loaded() {
    if (!this.element.open) {
      this.closeMenus()
      this.element.showModal()
    }
    const field = this.frameTarget.querySelector("[autofocus]:not([disabled])")
    const heading = this.frameTarget.querySelector("#calendar-dialog-title")
    ;(field || heading)?.focus({ preventScroll: field ? false : true })
  }

  // A header menu item (the week menu) opened the dialog: fold the menu
  // through its own toggle button.
  closeMenus() {
    document.querySelectorAll("#calendar-actions [data-controller~='menu']").forEach((menu) => {
      const panel = menu.querySelector("[data-menu-target='panel']")
      if (panel && !panel.hidden) menu.querySelector("[data-menu-target='button']")?.click()
    })
  }

  close(event) {
    event?.preventDefault()
    if (this.element.open) this.element.close()
  }

  // A click on the ::backdrop targets the <dialog> itself.
  backdrop(event) {
    if (event.target === this.element) this.close()
  }

  closed() {
    this.frameTarget.removeAttribute("src")
    this.frameTarget.removeAttribute("complete")
    this.frameTarget.innerHTML = this.placeholder
    const opener = this.opener
    this.opener = null
    const fallback = [...document.querySelectorAll("#calendar-actions a, #calendar-actions button")].find(visible)
    ;(opener && visible(opener) ? opener : fallback)?.focus()
  }
}
