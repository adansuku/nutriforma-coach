import { Controller } from "@hotwired/stimulus"

// Native HTML5 drag and drop on a client's calendar (NUTRI-053), delegated
// from the page wrapper (no per-card wiring):
//   - a session / meal card (li[draggable][data-item-id], not completed)
//     dropped on another day cell ([data-calendar-date]) submits the hidden
//     move form (type, id, to_date; appended at the end of that day) → 303
//     back to the same calendar view;
//   - a saved block row of the side panel (li[draggable][data-block-id])
//     dropped on a day opens the apply dialog with that block and date
//     (`applyUrl` + block_id & starts_on, loaded into the dialog's frame).
// The day under the pointer gets .calendar-drop-target. Every gesture has
// a button alternative («Mover a…», ↑/↓, «Aplicar»).
export default class extends Controller {
  static targets = ["moveForm"]
  static values = { applyUrl: String }

  connect() {
    this.handlers = {
      dragstart: (event) => this.start(event),
      dragend: () => this.end(),
      dragover: (event) => this.over(event),
      dragleave: (event) => this.leave(event),
      drop: (event) => this.drop(event)
    }
    Object.entries(this.handlers).forEach(([name, handler]) => this.element.addEventListener(name, handler))
  }

  disconnect() {
    Object.entries(this.handlers).forEach(([name, handler]) => this.element.removeEventListener(name, handler))
    this.end()
  }

  start(event) {
    const source = event.target.closest?.("[draggable=true][data-item-id], [draggable=true][data-block-id]")
    if (!source || source.dataset.itemCompleted === "true") return
    // Dragging from a field (the «Mover a…» date) is text selection, not a move.
    if (event.target.closest("input, select, textarea, button, summary")) return

    this.dragging = source.dataset.blockId
      ? { kind: "block", id: source.dataset.blockId }
      : { kind: "item", type: source.dataset.itemType, id: source.dataset.itemId, date: source.dataset.itemDate }
    this.source = source
    source.classList.add(this.dragging.kind === "block" ? "calendar-block-dragging" : "calendar-item-dragging")
    event.dataTransfer.effectAllowed = this.dragging.kind === "block" ? "copy" : "move"
    event.dataTransfer.setData("text/plain", this.dragging.id)
  }

  over(event) {
    const day = this.dayAt(event)
    if (!day) return
    event.preventDefault()
    event.dataTransfer.dropEffect = this.dragging.kind === "block" ? "copy" : "move"
    if (this.target !== day) {
      this.target?.classList.remove("calendar-drop-target")
      this.target = day
      day.classList.add("calendar-drop-target")
    }
  }

  // dragleave also fires when the pointer moves onto a child of the day:
  // only a pointer outside the day's box clears the highlight.
  leave(event) {
    const day = this.target
    if (!day || !this.dragging) return
    const box = day.getBoundingClientRect()
    const inside = event.clientX > box.left && event.clientX < box.right && event.clientY > box.top && event.clientY < box.bottom
    if (inside) return
    day.classList.remove("calendar-drop-target")
    this.target = null
  }

  drop(event) {
    const day = this.dayAt(event)
    if (!day) return
    event.preventDefault()
    const dragging = this.dragging
    const date = day.dataset.calendarDate
    this.end()

    if (dragging.kind === "block") return this.openApply(dragging.id, date)
    if (dragging.date === date || !this.hasMoveFormTarget) return
    this.field("type").value = dragging.type
    this.field("id").value = dragging.id
    this.field("to_date").value = date
    this.moveFormTarget.requestSubmit()
  }

  end() {
    this.source?.classList.remove("calendar-item-dragging", "calendar-block-dragging")
    this.target?.classList.remove("calendar-drop-target")
    this.source = null
    this.target = null
    this.dragging = null
  }

  openApply(blockId, date) {
    const frame = document.getElementById("calendar_dialog")
    if (!frame || !this.hasApplyUrlValue) return
    const url = new URL(this.applyUrlValue, window.location.origin)
    url.searchParams.set("block_id", blockId)
    url.searchParams.set("starts_on", date)
    frame.src = url.pathname + url.search
  }

  // The day cell under the pointer while something of ours is dragged.
  dayAt(event) {
    if (!this.dragging) return null
    return event.target.closest?.("[data-calendar-date]") || null
  }

  field(name) {
    return this.moveFormTarget.querySelector(`[data-field="${name}"]`)
  }
}
