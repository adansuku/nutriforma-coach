import { Controller } from "@hotwired/stimulus"

// Live preview of a library exercise's image URL (NUTRI-051): a valid https
// URL shows the photo; no URL, an invalid one or a photo that fails to load
// shows the brand monogram, whose initials follow the name being typed.
const HTTPS_URL = /^https:\/\/[^\s/]+(\/\S*)?$/

export default class extends Controller {
  static targets = ["input", "image", "fallback", "name"]
  static values = { delay: { type: Number, default: 350 } }

  disconnect() {
    clearTimeout(this.timer)
  }

  preview() {
    clearTimeout(this.timer)
    this.timer = setTimeout(() => this.render(), this.delayValue)
  }

  render() {
    if (!this.hasInputTarget || !this.hasImageTarget) return

    const url = this.inputTarget.value.trim()
    if (HTTPS_URL.test(url)) {
      if (this.imageTarget.getAttribute("src") !== url) this.imageTarget.src = url
      this.show(true)
    } else {
      this.imageTarget.removeAttribute("src")
      this.show(false)
    }
  }

  broken() {
    this.show(false)
  }

  updateInitials() {
    if (!this.hasFallbackTarget || !this.hasNameTarget) return

    const initials = this.nameTarget.value.trim().split(/\s+/).slice(0, 2)
      .map((word) => word.charAt(0)).join("").toUpperCase()
    this.fallbackTarget.textContent = initials || "·"
  }

  show(photo) {
    this.imageTarget.hidden = !photo
    if (this.hasFallbackTarget) this.fallbackTarget.hidden = photo
  }
}
