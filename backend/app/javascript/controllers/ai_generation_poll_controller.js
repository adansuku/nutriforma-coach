import { Controller } from "@hotwired/stimulus"

// Keeps a running AI generation's card fresh (NUTRI-055). The card is a Turbo
// Frame; every `interval` ms, while the tab is visible and no load is in
// flight, it reloads the frame from `url` (the generation's show page).
// Polling stops once the card reports it finished
// ([data-ai-generation-finished="true"]). Each status change is read out
// through the page's polite live region (#ai-generation-announcer), so the
// card itself doesn't need to be live (it is re-rendered on every tick).
// Image style previews (NUTRI-057) reuse it with the same data-ai-generation-*
// hooks on their cards.
export default class extends Controller {
  static values = { url: String, interval: { type: Number, default: 3000 } }

  connect() {
    this.lastStatus = this.status()
    this.timer = setInterval(() => this.refresh(), this.intervalValue)
  }

  disconnect() {
    this.stop()
  }

  refresh() {
    if (document.hidden || this.element.hasAttribute("busy")) return
    if (this.element.getAttribute("src")) {
      this.element.reload()
    } else {
      this.element.src = this.urlValue
    }
  }

  // turbo:frame-load
  loaded() {
    const status = this.status()
    if (status && status !== this.lastStatus) this.announce(status)
    this.lastStatus = status
    if (this.element.querySelector("[data-ai-generation-finished='true']")) this.finish()
  }

  // turbo:frame-missing (signed out, generation gone): keep the last card
  // instead of letting Turbo replace it with an error.
  missing(event) {
    event.preventDefault()
    this.finish()
  }

  finish() {
    this.stop()
    this.element.removeAttribute("src")
  }

  stop() {
    clearInterval(this.timer)
    this.timer = null
  }

  status() {
    return this.element.querySelector("[data-ai-generation-status]")?.textContent.trim()
  }

  announce(status) {
    const region = document.getElementById("ai-generation-announcer")
    if (!region) return
    const title = this.element.querySelector("[data-ai-generation-title]")?.textContent.trim()
    region.textContent = title ? `${title}: ${status}` : status
  }
}
