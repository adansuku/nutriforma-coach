import { Controller } from "@hotwired/stimulus"

// Brings a form error into view and focuses it after the page reloads with it
// (NUTRI-104). `autofocus` alone covers no-JavaScript; with Turbo Drive the
// visit scrolls back to the top after autofocusing, so scroll a frame later.
export default class extends Controller {
  connect() {
    this.frame = requestAnimationFrame(() => {
      const reduce = window.matchMedia("(prefers-reduced-motion: reduce)").matches
      this.element.focus({ preventScroll: true })
      this.element.scrollIntoView({ block: "center", behavior: reduce ? "auto" : "smooth" })
    })
  }

  disconnect() {
    cancelAnimationFrame(this.frame)
  }
}
