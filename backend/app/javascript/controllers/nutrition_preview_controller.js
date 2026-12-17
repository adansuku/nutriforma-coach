import { Controller } from "@hotwired/stimulus"
import { Turbo } from "@hotwired/turbo-rails"

// Live totals of a nutrition block editor (NUTRI-052). After any change
// (debounced) it posts the editor form, exactly as it would be saved, to
// BlocksController#nutrition_preview and renders the Turbo Stream it answers
// with: the totals panel, each row's kcal, each franja and each weekday. All
// the numbers come from the backend (Blocks::DraftNutrition); this
// controller never computes macros. Only the latest request is rendered, and
// figures whose text changed get a brief highlight (none under
// prefers-reduced-motion, see application.css).
export default class extends Controller {
  static values = { url: String, kind: String, delay: { type: Number, default: 300 } }

  connect() {
    this.sequence = 0
    this.onBeforeStreamRender = (event) => this.wrapRender(event)
    document.addEventListener("turbo:before-stream-render", this.onBeforeStreamRender)
  }

  disconnect() {
    clearTimeout(this.timer)
    this.controller?.abort()
    document.removeEventListener("turbo:before-stream-render", this.onBeforeStreamRender)
  }

  schedule(event) {
    // The picker's own controls (no name) don't change the block.
    const target = event?.target
    if (event?.type !== "block-editor:changed" && target instanceof HTMLElement) {
      if (target.closest("#block-picker")) return
      // Controls of another form (form="block-scale") aren't the block's.
      if ("form" in target && target.form && target.form !== this.element) return
    }
    clearTimeout(this.timer)
    this.timer = setTimeout(() => this.preview(), this.delayValue)
  }

  async preview() {
    const body = new FormData(this.element)
    body.delete("_method")
    body.delete("block[version]")
    body.set("block[kind]", this.kindValue)
    const sequence = ++this.sequence
    this.controller?.abort()
    this.controller = new AbortController()
    let response
    try {
      response = await fetch(this.urlValue, {
        method: "POST",
        body,
        signal: this.controller.signal,
        credentials: "same-origin",
        headers: { Accept: "text/vnd.turbo-stream.html", "X-CSRF-Token": this.csrfToken() }
      })
    } catch {
      return
    }
    if (!response.ok || sequence !== this.sequence) return
    const html = await response.text()
    if (sequence !== this.sequence) return
    Turbo.renderStreamMessage(html)
  }

  // Highlight the figures (data-figure) of a stream target whose text changed.
  wrapRender(event) {
    const stream = event.target
    const id = stream.getAttribute?.("target")
    const before = id ? document.getElementById(id) : null
    if (!before || !this.element.contains(before)) return
    const previous = this.figures(before)
    const render = event.detail.render
    event.detail.render = async (streamElement) => {
      await render(streamElement)
      const after = document.getElementById(id)
      if (!after) return
      after.querySelectorAll("[data-figure]").forEach((figure) => {
        const old = previous.get(figure.dataset.figure)
        if (old !== undefined && old !== figure.textContent.trim()) this.flash(figure)
      })
    }
  }

  figures(element) {
    const map = new Map()
    element.querySelectorAll("[data-figure]").forEach((figure) => map.set(figure.dataset.figure, figure.textContent.trim()))
    return map
  }

  flash(figure) {
    figure.classList.remove("nutrition-figure-changed")
    void figure.offsetWidth
    figure.classList.add("nutrition-figure-changed")
    figure.addEventListener("animationend", () => figure.classList.remove("nutrition-figure-changed"), { once: true })
  }

  csrfToken() {
    return document.querySelector("meta[name='csrf-token']")?.content || ""
  }
}
