import { Controller } from "@hotwired/stimulus"

// "/" focuses this element (a search box), unless the user is already typing
// in a field (NUTRI-051). Stimulus has no key filter for "/", so the key is
// checked here. Put it on the input:
//   data-controller="hotkey" data-action="keydown@window->hotkey#focus"
export default class extends Controller {
  focus(event) {
    if (event.key !== "/" || event.metaKey || event.ctrlKey || event.altKey) return

    const target = event.target
    if (target instanceof HTMLElement && (target.isContentEditable || target.closest("input, textarea, select"))) return

    event.preventDefault()
    this.element.focus()
    if (typeof this.element.select === "function") this.element.select()
  }
}
