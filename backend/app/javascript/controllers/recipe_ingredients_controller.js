import { Controller } from "@hotwired/stimulus"

// Ingredients of the recipe form (NUTRI-052). The DOM is the source of
// truth: every row carries its hidden food_id and its inputs, the DOM order
// is the saved order, and the whole list is sent with the form
// (Library::SaveItem replaces the ingredients). This controller only moves
// DOM around, it never computes macros (the backend does, on save):
//   - opens/closes the food picker ("/" opens it, Esc closes it) and reloads
//     its results Turbo Frame while typing;
//   - adds rows from the picker results (each result has a <template> with
//     the server-rendered row); Enter in the search adds the first match;
//   - removes and moves rows (buttons, Alt+↑/↓ on the row);
//   - keeps the count, the empty state and the "macros will update" hint.
export default class extends Controller {
  static targets = ["list", "row", "empty", "count", "stale", "picker", "pickerToggle", "search", "frame", "announcer"]

  static values = {
    pickerUrl: String,
    messages: Object
  }

  connect() {
    this.refresh()
  }

  disconnect() {
    clearTimeout(this.searchTimer)
  }

  // --- Keyboard ------------------------------------------------------------

  // "/" (outside any field) opens the picker and focuses its search.
  shortcut(event) {
    if (event.key !== "/" || event.metaKey || event.ctrlKey || event.altKey) return

    const target = event.target
    if (target instanceof HTMLElement && (target.isContentEditable || target.closest("input, textarea, select"))) return
    event.preventDefault()
    this.openPicker()
  }

  // Alt+↑/↓ on any element of a row moves the row and keeps the focus.
  rowKeydown(event) {
    if (!event.altKey || (event.key !== "ArrowUp" && event.key !== "ArrowDown")) return
    const row = event.target.closest("[data-row]")
    if (!row) return
    event.preventDefault()
    this.move(row, event.key === "ArrowUp" ? -1 : 1, event.target)
  }

  // --- Picker ---------------------------------------------------------------

  togglePicker() {
    if (this.pickerTarget.hidden) this.openPicker()
    else this.closePicker()
  }

  openPicker() {
    if (!this.hasPickerTarget) return
    this.pickerTarget.hidden = false
    this.syncPickerToggle(true)
    // The results frame is lazy: load it now, even if it is below the fold.
    if (this.hasFrameTarget && this.frameTarget.getAttribute("loading") === "lazy") {
      this.frameTarget.setAttribute("loading", "eager")
    }
    this.searchTarget.focus({ preventScroll: true })
    this.searchTarget.select()
    const smooth = !window.matchMedia("(prefers-reduced-motion: reduce)").matches
    this.pickerTarget.scrollIntoView({ block: "nearest", behavior: smooth ? "smooth" : "auto" })
  }

  closePicker(event) {
    if (!this.hasPickerTarget || this.pickerTarget.hidden) return
    event?.preventDefault()
    this.pickerTarget.hidden = true
    this.syncPickerToggle(false)
    if (this.hasPickerToggleTarget) this.pickerToggleTarget.focus()
  }

  syncPickerToggle(open) {
    if (this.hasPickerToggleTarget) this.pickerToggleTarget.setAttribute("aria-expanded", String(open))
  }

  search() {
    clearTimeout(this.searchTimer)
    this.searchTimer = setTimeout(() => this.loadResults(), 250)
  }

  loadResults() {
    clearTimeout(this.searchTimer)
    this.searchTimer = null
    if (!this.hasFrameTarget) return
    const url = new URL(this.pickerUrlValue, window.location.origin)
    const query = this.searchTarget.value.trim()
    if (query) url.searchParams.set("q", query)
    this.frameTarget.src = url.pathname + url.search
  }

  // Enter in the search: never submits the recipe; adds the first result
  // (after any pending search), keeping the focus in the search box.
  async addFirst(event) {
    event.preventDefault()
    if (this.searchTimer) this.loadResults()
    try {
      await this.frameTarget.loaded
    } catch {
      return
    }
    const first = this.frameTarget.querySelector("[data-picker-result]")
    if (first) this.addResult(first)
  }

  add(event) {
    const result = event.currentTarget.closest("[data-picker-result]")
    if (result) this.addResult(result)
  }

  addResult(result) {
    const template = result.querySelector("template[data-picker-template]")
    if (!template) return

    const row = template.content.firstElementChild.cloneNode(true)
    this.listTarget.append(row)
    this.highlight(row)
    this.changed()
    this.announce(this.format(this.messagesValue.added, { name: result.dataset.name }))
  }

  // --- Row actions ------------------------------------------------------------

  remove(event) {
    const row = event.currentTarget.closest("[data-row]")
    if (!row) return
    const next = this.siblingRow(row, 1) || this.siblingRow(row, -1)
    const name = row.dataset.name
    row.remove()
    this.changed()
    this.announce(this.format(this.messagesValue.removed, { name }))
    const focusTarget = next?.querySelector("[data-action~='recipe-ingredients#remove']") ||
      (this.hasPickerToggleTarget ? this.pickerToggleTarget : null)
    focusTarget?.focus()
  }

  moveUp(event) {
    const row = event.currentTarget.closest("[data-row]")
    if (row) this.move(row, -1, event.currentTarget)
  }

  moveDown(event) {
    const row = event.currentTarget.closest("[data-row]")
    if (row) this.move(row, 1, event.currentTarget)
  }

  move(row, direction, focusAfter) {
    const sibling = this.siblingRow(row, direction)
    if (!sibling) return
    direction < 0 ? sibling.before(row) : sibling.after(row)
    this.highlight(row, "block-row-moved")
    this.changed()
    focusAfter?.focus()
  }

  siblingRow(row, direction) {
    let sibling = direction < 0 ? row.previousElementSibling : row.nextElementSibling
    while (sibling && !sibling.matches("[data-row]")) {
      sibling = direction < 0 ? sibling.previousElementSibling : sibling.nextElementSibling
    }
    return sibling
  }

  // --- Bookkeeping ------------------------------------------------------------

  changed() {
    if (this.hasStaleTarget) this.staleTarget.hidden = false
    this.refresh()
  }

  refresh() {
    const rows = this.rowTargets
    rows.forEach((row, index) => {
      const number = row.querySelector("[data-row-number]")
      if (number) number.textContent = String(index + 1)
    })
    if (this.hasCountTarget) {
      const message = rows.length === 1 ? this.messagesValue.countOne : this.messagesValue.countOther
      this.countTarget.textContent = this.format(message, { count: rows.length })
    }
    if (this.hasEmptyTarget) this.emptyTarget.hidden = rows.length > 0
  }

  highlight(row, className = "block-row-new") {
    row.classList.remove("block-row-new", "block-row-moved")
    // Restart the animation when the same row moves twice in a row.
    void row.offsetWidth
    row.classList.add(className)
    row.addEventListener("animationend", () => row.classList.remove(className), { once: true })
  }

  announce(message) {
    if (!this.hasAnnouncerTarget) return
    this.announcerTarget.textContent = ""
    window.requestAnimationFrame(() => { this.announcerTarget.textContent = message })
  }

  format(template, values) {
    return String(template || "").replace(/%\{(\w+)\}/g, (_, key) => String(values[key] ?? ""))
  }
}
