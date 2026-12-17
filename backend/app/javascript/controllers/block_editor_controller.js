import { Controller } from "@hotwired/stimulus"

// Block editor (NUTRI-051): sessions, weeks and programs. The DOM is the
// source of truth: every row carries its hidden inputs, the DOM order is the
// saved order and the whole form is saved in one request (Blocks::SaveBlock
// replaces the rows). This controller only moves DOM around:
//   - adds rows from the picker results (each result has a <template> with
//     the server-rendered row), several days at once in a week and N times
//     in a program;
//   - removes, duplicates and moves rows (buttons, Alt+↑/↓ on the row);
//   - shows each exercise's fields by the block's sport;
//   - recomputes a program's week offsets and labels;
//   - Cmd/Ctrl+S saves, "/" opens the picker search, Esc closes it;
//   - warns before leaving with unsaved changes.
export default class extends Controller {
  static targets = [
    "list", "day", "row", "empty", "count", "picker", "pickerToggle", "search", "frame", "announcer",
    "dayCheck", "repeat", "sport", "sessionType", "sportOnly", "sportOnlyLabel", "dirtyFlag"
  ]

  static values = {
    kind: String,
    dirty: Boolean,
    pickerUrl: String,
    excludeId: String,
    sportMetrics: Object,
    sessionTypes: Object,
    sportNames: Object,
    messages: Object
  }

  connect() {
    this.onBeforeUnload = (event) => {
      if (!this.dirtyValue) return
      event.preventDefault()
      event.returnValue = ""
    }
    this.onBeforeVisit = (event) => {
      if (this.dirtyValue && !window.confirm(this.messagesValue.leave)) event.preventDefault()
    }
    window.addEventListener("beforeunload", this.onBeforeUnload)
    document.addEventListener("turbo:before-visit", this.onBeforeVisit)
    this.refresh()
  }

  disconnect() {
    clearTimeout(this.searchTimer)
    window.removeEventListener("beforeunload", this.onBeforeUnload)
    document.removeEventListener("turbo:before-visit", this.onBeforeVisit)
  }

  // --- Dirty guard -------------------------------------------------------

  markDirty(event) {
    const name = event?.target?.getAttribute?.("name")
    if (event && !(name && name.startsWith("block["))) return
    this.dirtyValue = true
  }

  dirtyValueChanged() {
    if (this.hasDirtyFlagTarget) this.dirtyFlagTarget.hidden = !this.dirtyValue
  }

  submitting() {
    this.dirtyValue = false
  }

  // --- Keyboard shortcuts --------------------------------------------------

  shortcut(event) {
    if ((event.metaKey || event.ctrlKey) && !event.altKey && event.key.toLowerCase() === "s") {
      event.preventDefault()
      this.element.requestSubmit()
      return
    }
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

  openPicker() {
    if (!this.hasPickerTarget) return
    this.pickerTarget.hidden = false
    this.syncPickerToggle(true)
    this.searchTarget.focus()
    this.searchTarget.select()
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
    if (this.kindValue === "training_session") {
      const sport = this.currentSport()
      if (sport) url.searchParams.set("sport", sport)
      if (sport && this.sportOnlyInput()?.checked) url.searchParams.set("only_sport", "1")
    } else {
      url.searchParams.set("parent_kind", this.kindValue)
      if (this.excludeIdValue) url.searchParams.set("exclude_id", this.excludeIdValue)
    }
    this.frameTarget.src = url.pathname + url.search
  }

  // Enter in the search: add the first result (after any pending search),
  // keeping the focus in the search box.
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
    const name = result.dataset.name
    if (!template) return

    if (this.kindValue === "training_week") {
      const days = this.dayCheckTargets.filter((input) => input.checked).map((input) => Number(input.value))
      if (days.length === 0) {
        this.announce(this.messagesValue.noDay)
        this.dayCheckTargets[0]?.focus()
        return
      }
      days.forEach((day) => {
        const row = this.cloneRow(template)
        row.querySelector("[data-day-offset]").value = String(day)
        this.dayList(day).append(row)
        this.highlight(row)
      })
      this.dayCheckTargets.forEach((input) => { input.checked = false })
    } else {
      const times = this.kindValue === "training_program" ? this.repeatTimes() : 1
      for (let i = 0; i < times; i++) {
        const row = this.cloneRow(template)
        this.listTarget.append(row)
        this.highlight(row)
      }
      if (this.hasRepeatTarget) this.repeatTarget.value = "1"
    }
    this.changed()
    this.announce(this.format(this.messagesValue.added, { name }))
  }

  // The day column's «+»: tick only that day and go to the search.
  addToDay(event) {
    const day = event.currentTarget.dataset.day
    this.dayCheckTargets.forEach((input) => { input.checked = input.value === day })
    this.openPicker()
  }

  repeatTimes() {
    const value = Number.parseInt(this.hasRepeatTarget ? this.repeatTarget.value : "1", 10)
    return Number.isFinite(value) ? Math.min(Math.max(value, 1), 52) : 1
  }

  cloneRow(template) {
    const row = template.content.firstElementChild.cloneNode(true)
    if (this.kindValue === "training_session") this.applySportTo(row)
    return row
  }

  dayList(day) {
    return this.dayTargets.find((list) => list.dataset.day === String(day))
  }

  // --- Row actions --------------------------------------------------------

  remove(event) {
    const row = event.currentTarget.closest("[data-row]")
    if (!row) return
    const next = this.siblingRow(row, 1) || this.siblingRow(row, -1)
    row.remove()
    this.changed()
    const focusTarget = next?.querySelector("[data-action~='block-editor#remove']") ||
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

  duplicateRow(event) {
    const row = event.currentTarget.closest("[data-row]")
    if (!row) return
    const copy = row.cloneNode(true)
    // cloneNode copies attributes, not what the user typed.
    const sources = row.querySelectorAll("input, textarea, select")
    copy.querySelectorAll("input, textarea, select").forEach((field, index) => {
      const source = sources[index]
      if (source.type === "checkbox" || source.type === "radio") field.checked = source.checked
      else field.value = source.value
    })
    copy.querySelectorAll("details").forEach((details, index) => {
      details.open = row.querySelectorAll("details")[index].open
    })
    row.after(copy)
    this.highlight(copy)
    this.changed()
    copy.querySelector("[data-action~='block-editor#duplicateRow']")?.focus()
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

  // --- Sport (sessions) ----------------------------------------------------

  sportChanged() {
    this.rowTargets.forEach((row) => this.applySportTo(row))
    this.syncSessionTypes()
    this.syncSportOnly()
    this.loadResults()
  }

  currentSport() {
    return this.hasSportTarget ? this.sportTarget.value : ""
  }

  // Sport metrics, or null without a sport (every base column).
  currentMetrics() {
    const sport = this.currentSport()
    return sport ? (this.sportMetricsValue[sport] || null) : null
  }

  durationUnit(metrics) {
    if (!metrics || metrics.includes("duration_minutes")) return "minutes"
    return metrics.includes("work_seconds") ? "seconds" : "minutes"
  }

  // Same rule as Backoffice::Panel::BlocksHelper.field_visible?: allowed
  // by the sport, or already holding a value.
  applySportTo(row) {
    const metrics = this.currentMetrics()
    this.convertDuration(row, this.durationUnit(metrics))
    row.querySelectorAll("[data-field]").forEach((field) => {
      const input = field.querySelector("input")
      const hasValue = input && input.value.trim() !== ""
      const allowed = metrics === null
        ? "fieldBase" in field.dataset
        : field.dataset.fieldMetrics.split(" ").some((metric) => metrics.includes(metric))
      field.hidden = !(allowed || hasValue)
    })
  }

  convertDuration(row, unit) {
    const unitInput = row.querySelector("[data-duration-unit]")
    if (!unitInput || unitInput.value === unit) return
    const input = row.querySelector("[data-duration-input]")
    const value = Number.parseFloat(input?.value)
    if (input && Number.isFinite(value)) {
      input.value = unit === "seconds" ? String(Math.round(value * 60)) : String(Math.round((value / 60) * 100) / 100)
    }
    unitInput.value = unit
    const label = row.querySelector("[data-duration-label]")
    if (label) label.textContent = unit === "seconds" ? label.dataset.labelSeconds : label.dataset.labelMinutes
  }

  syncSessionTypes() {
    if (!this.hasSessionTypeTarget) return
    const allowed = this.sessionTypesValue[this.currentSport()] || this.sessionTypesValue[""] || []
    const select = this.sessionTypeTarget
    Array.from(select.options).forEach((option) => {
      if (!option.value) return
      const ok = allowed.includes(option.value)
      option.hidden = !ok
      option.disabled = !ok
    })
    if (select.value && !allowed.includes(select.value)) select.value = ""
  }

  sportOnlyInput() {
    return this.hasSportOnlyTarget ? this.sportOnlyTarget.querySelector("input") : null
  }

  syncSportOnly() {
    if (!this.hasSportOnlyTarget) return
    const sport = this.currentSport()
    this.sportOnlyTarget.hidden = !sport
    if (sport && this.hasSportOnlyLabelTarget) {
      this.sportOnlyLabelTarget.textContent = this.format(this.messagesValue.sportOnly, { sport: this.sportNamesValue[sport] || sport })
    }
  }

  // --- Bookkeeping ------------------------------------------------------------

  changed() {
    this.dirtyValue = true
    this.refresh()
  }

  refresh() {
    const rows = this.rowTargets
    rows.forEach((row, index) => {
      const number = row.querySelector("[data-row-number]")
      if (number) number.textContent = String(index + 1)
    })
    if (this.kindValue === "training_program") this.recomputeOffsets(rows)
    if (this.hasCountTarget) {
      const message = rows.length === 1 ? this.messagesValue.countOne : this.messagesValue.countOther
      this.countTarget.textContent = this.format(message, { count: rows.length })
    }
    if (this.hasEmptyTarget) this.emptyTarget.hidden = rows.length > 0
  }

  // Each item starts where the previous ones end, in whole weeks.
  recomputeOffsets(rows) {
    let week = 0
    rows.forEach((row) => {
      const weeks = Math.max(1, Math.ceil((Number.parseInt(row.dataset.lengthDays, 10) || 0) / 7))
      row.querySelector("[data-day-offset]").value = String(week * 7)
      const label = row.querySelector("[data-week-label]")
      if (label) {
        label.textContent = weeks === 1
          ? this.format(this.messagesValue.week, { number: week + 1 })
          : this.format(this.messagesValue.weeks, { from: week + 1, to: week + weeks })
      }
      week += weeks
    })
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
