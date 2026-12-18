import { Controller } from "@hotwired/stimulus"

// Keeps a message thread fresh by polling (NUTRI-060): every `interval` ms,
// while the tab is visible, fetches the thread's HTML fragment and swaps it
// when it changed. The server marks the thread as read on each fetch. The
// list scrolls to the newest message on load, and after a swap only when the
// reader was already at the bottom (never yanks them out of older messages).
// A draft in the composer is never touched. Ctrl/Cmd+Enter sends the form.
export default class extends Controller {
  static targets = ["list", "form", "body"]
  static values = { url: String, interval: { type: Number, default: 15000 } }

  connect() {
    this.snapshot = this.listTarget.innerHTML
    this.scrollToEnd(false)
    this.timer = setInterval(() => this.poll(), this.intervalValue)
    this.onVisible = () => { if (!document.hidden) this.poll() }
    document.addEventListener("visibilitychange", this.onVisible)
  }

  disconnect() {
    clearInterval(this.timer)
    document.removeEventListener("visibilitychange", this.onVisible)
  }

  async poll() {
    if (document.hidden || this.busy) return
    this.busy = true
    try {
      const response = await fetch(this.urlValue, { headers: { Accept: "text/html" }, credentials: "same-origin" })
      if (!response.ok) return
      const html = await response.text()
      if (html === this.snapshot) return
      const atEnd = this.nearEnd()
      this.listTarget.innerHTML = html
      this.snapshot = html
      if (atEnd) this.scrollToEnd()
    } catch (_error) {
      // Offline or a transient error: the next tick tries again.
    } finally {
      this.busy = false
    }
  }

  submitOnShortcut(event) {
    if (event.key === "Enter" && (event.ctrlKey || event.metaKey) && this.hasFormTarget) {
      event.preventDefault()
      this.formTarget.requestSubmit()
    }
  }

  nearEnd() {
    const list = this.listTarget
    return list.scrollHeight - list.scrollTop - list.clientHeight < 80
  }

  scrollToEnd(animate = true) {
    const reduced = !animate || window.matchMedia("(prefers-reduced-motion: reduce)").matches
    this.listTarget.scrollTo({ top: this.listTarget.scrollHeight, behavior: reduced ? "auto" : "smooth" })
  }
}
