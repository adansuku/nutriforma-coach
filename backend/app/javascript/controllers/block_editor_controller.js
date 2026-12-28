import { Controller } from "@hotwired/stimulus"

// Block editor (NUTRI-051): sessions, weeks and programs; meals, nutrition
// days and nutrition weeks (NUTRI-052). The DOM is the source of truth:
// every row carries its hidden inputs, the DOM order is the saved order and
// the whole form is saved in one request (Blocks::SaveBlock replaces the
// rows). This controller only moves DOM around (the nutrition totals come
// from the backend: nutrition_preview_controller.js):
//   - adds rows from the picker results (each result has a <template> with
//     the server-rendered row), several days at once in a week and N times
//     in a program;
//   - removes, duplicates and moves rows (buttons, Alt+↑/↓ on the row);
//   - shows each exercise's fields by the block's sport;
//   - recomputes a program's week offsets and labels;
//   - nutrition: recipe rows get a fresh key (it labels their live kcal), a
//     day's rows take the franja (meal_type) and time of the section they
//     are in, a meal's rows the meal's franja; a saved meal's rows are
//     copied into a franja; a nutrition week holds one day per weekday
//     (adding to an occupied day replaces it); servings steppers;
//   - «Escalar» is disabled while there are unsaved changes;
//   - Cmd/Ctrl+S saves, "/" opens the picker search, Esc closes it;
//   - warns before leaving with unsaved changes.
export default class extends Controller {
  static targets = [
    "list", "day", "row", "empty", "count", "picker", "pickerToggle", "search", "frame", "announcer",
    "dayCheck", "repeat", "sport", "sessionType", "sportOnly", "sportOnlyLabel", "dirtyFlag",
    "franja", "franjaSelect", "source", "pickerTitle", "mealFranja"
  ]

  static values = {
    kind: String,
    dirty: Boolean,
    pickerUrl: String,
    recipesUrl: String,
    blocksUrl: String,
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
    this.keySequence = 0
    if (this.kindValue === "nutrition_day") this.franjaTargets.forEach((list) => this.syncFranja(list))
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
    this.syncScale()
  }

  // Scaling works on the saved block: not while the editor has changes.
  // Its controls sit outside this form's logic (form="block-scale").
  syncScale() {
    document.querySelectorAll("[data-block-scale-submit]").forEach((button) => { button.disabled = this.dirtyValue })
    document.querySelectorAll("[data-block-scale-dirty]").forEach((hint) => { hint.hidden = !this.dirtyValue })
    document.querySelectorAll("[data-block-scale-clean]").forEach((hint) => { hint.hidden = this.dirtyValue })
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
    // A lazy frame inside a hidden panel never loads by itself.
    if (this.hasFrameTarget && this.frameTarget.getAttribute("loading") === "lazy") {
      this.frameTarget.setAttribute("loading", "eager")
    }
    this.pickerTarget.scrollIntoView({ block: "nearest", behavior: this.reducedMotion() ? "auto" : "smooth" })
    this.searchTarget.focus({ preventScroll: true })
    this.searchTarget.select()
  }

  // A day franja's «Añadir receta» / «Añadir comida guardada»: the picker
  // with that source, adding into (and filtering by) that franja.
  openFranjaPicker(event) {
    const { mealType, source } = event.currentTarget.dataset
    if (this.hasFranjaSelectTarget) this.franjaSelectTarget.value = mealType
    this.setSource(source)
    this.loadResults()
    this.openPicker()
  }

  sourceChanged(event) {
    this.setSource(event.currentTarget.dataset.source)
    this.loadResults()
    this.searchTarget.focus()
  }

  setSource(source) {
    this.sourceTargets.forEach((button) => {
      const on = button.dataset.source === source
      button.classList.toggle("chip-on", on)
      button.setAttribute("aria-pressed", String(on))
    })
    if (this.hasPickerTitleTarget) {
      const titles = this.messagesValue.pickerTitles || {}
      this.pickerTitleTarget.textContent = titles[source] || this.pickerTitleTarget.textContent
    }
  }

  currentSource() {
    const pressed = this.sourceTargets.find((button) => button.getAttribute("aria-pressed") === "true")
    return pressed ? pressed.dataset.source : "recipes"
  }

  reducedMotion() {
    return window.matchMedia("(prefers-reduced-motion: reduce)").matches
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
    const url = new URL(this.pickerUrlFor(), window.location.origin)
    const query = this.searchTarget.value.trim()
    if (query) url.searchParams.set("q", query)
    if (this.isRecipeLeaf()) {
      const franja = this.hasFranjaSelectTarget ? this.franjaSelectTarget.value : ""
      if (franja) url.searchParams.set("meal_type", franja)
      if (this.currentSource() === "meals") url.searchParams.set("parent_kind", "nutrition_day")
    } else if (this.kindValue === "training_session") {
      const sport = this.currentSport()
      if (sport) url.searchParams.set("sport", sport)
      if (sport && this.sportOnlyInput()?.checked) url.searchParams.set("only_sport", "1")
    } else {
      url.searchParams.set("parent_kind", this.kindValue)
      if (this.excludeIdValue) url.searchParams.set("exclude_id", this.excludeIdValue)
    }
    this.frameTarget.src = url.pathname + url.search
  }

  pickerUrlFor() {
    if (this.kindValue === "nutrition_week") return this.blocksUrlValue
    if (this.isRecipeLeaf()) return this.currentSource() === "meals" ? this.blocksUrlValue : this.recipesUrlValue
    return this.pickerUrlValue
  }

  isRecipeLeaf() {
    return this.kindValue === "meal" || this.kindValue === "nutrition_day"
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

    if (this.isRecipeLeaf()) {
      this.addRecipeRows(template, name)
      return
    }

    if (this.kindValue === "training_week" || this.kindValue === "nutrition_week") {
      const days = this.dayCheckTargets.filter((input) => input.checked).map((input) => Number(input.value))
      if (days.length === 0) {
        this.announce(this.messagesValue.noDay)
        this.dayCheckTargets[0]?.focus()
        return
      }
      const replaced = []
      days.forEach((day) => {
        const row = this.cloneRow(template)
        row.querySelector("[data-day-offset]").value = String(day)
        const list = this.dayList(day)
        // A nutrition week holds one day per weekday: the new one replaces it.
        if (this.kindValue === "nutrition_week" && list.querySelector("[data-row]")) {
          list.querySelectorAll("[data-row]").forEach((old) => old.remove())
          replaced.push(day)
        }
        list.append(row)
        this.highlight(row, replaced.includes(day) ? "block-row-replaced" : "block-row-new")
      })
      this.dayCheckTargets.forEach((input) => { input.checked = false })
      if (replaced.length > 0) {
        const dayNames = this.messagesValue.dayNames || []
        this.changed()
        this.announce(this.format(this.messagesValue.replaced, { name, day: replaced.map((day) => dayNames[day]).join(", ") }))
        return
      }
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

  // Meal / day: every row of the template (a recipe, or a saved meal's
  // rows) with a fresh key, into the meal list or the picker's franja.
  addRecipeRows(template, name) {
    const day = this.kindValue === "nutrition_day"
    const franja = this.hasFranjaSelectTarget ? this.franjaSelectTarget.value : ""
    const list = day ? this.franjaList(franja) : this.listTarget
    if (!list) return
    const rows = Array.from(template.content.children).map((element) => element.cloneNode(true))
    rows.forEach((row) => {
      this.assignKey(row)
      list.append(row)
      this.highlight(row)
    })
    if (day) this.syncFranja(list)
    else this.applyMealFranja(rows)
    this.changed()
    const meal = day ? (this.messagesValue.mealNames || {})[franja] : null
    this.announce(meal ? this.format(this.messagesValue.addedTo, { name, meal }) : this.format(this.messagesValue.added, { name }))
  }

  // A row's key labels its live kcal (nutrition-row-<key>) and its servings input.
  assignKey(row) {
    this.keySequence += 1
    const key = `n${Date.now().toString(36)}${this.keySequence}`
    const keyInput = row.querySelector("[data-row-key]")
    if (keyInput) keyInput.value = key
    const figure = row.querySelector("[data-row-figure]")
    if (figure) figure.id = `nutrition-row-${key}`
    const servings = row.querySelector("[data-servings-input]")
    if (servings) {
      const label = row.querySelector(`label[for="${servings.id}"]`)
      servings.id = `servings-${key}`
      if (label) label.htmlFor = servings.id
    }
  }

  franjaList(mealType) {
    return this.franjaTargets.find((list) => list.dataset.mealType === mealType) || this.franjaTargets[0]
  }

  // A day franja's rows take its meal_type and its time.
  syncFranja(list) {
    const mealType = list.dataset.mealType
    const timeInput = this.element.querySelector(`[data-franja-time="${mealType}"]`)
    list.querySelectorAll("[data-row]").forEach((row) => {
      const mealInput = row.querySelector("[data-row-meal-type]")
      if (mealInput) mealInput.value = mealType
      const timeField = row.querySelector("[data-row-time]")
      if (timeField && timeInput) timeField.value = timeInput.value
    })
  }

  franjaTimeChanged(event) {
    const list = this.franjaList(event.currentTarget.dataset.franjaTime)
    if (list) this.syncFranja(list)
    this.changed()
  }

  // Meal: the meal's franja goes to every row (blank: none).
  mealFranjaChanged() {
    this.applyMealFranja(this.rowTargets)
    if (this.hasFranjaSelectTarget) {
      this.franjaSelectTarget.value = this.mealFranjaTarget.value
      this.loadResults()
    }
    this.changed()
  }

  applyMealFranja(rows) {
    if (!this.hasMealFranjaTarget) return
    rows.forEach((row) => {
      const input = row.querySelector("[data-row-meal-type]")
      if (input) input.value = this.mealFranjaTarget.value
    })
  }

  // The − / + of a recipe row: ±0.25 within the input's bounds.
  stepServings(event) {
    const row = event.currentTarget.closest("[data-row]")
    const input = row?.querySelector("[data-servings-input]")
    if (!input) return
    const step = Number.parseFloat(input.step) || 0.25
    const min = Number.parseFloat(input.min) || step
    const max = Number.parseFloat(input.max) || Infinity
    const current = Number.parseFloat(input.value)
    const base = Number.isFinite(current) ? current : 1
    const next = Math.min(Math.max(Math.round((base + step * Number(event.currentTarget.dataset.step)) / step) * step, min), max)
    input.value = String(next)
    input.dispatchEvent(new Event("input", { bubbles: true }))
  }

  dayList(day) {
    return this.dayTargets.find((list) => list.dataset.day === String(day))
  }

  // --- Row actions --------------------------------------------------------

  remove(event) {
    const row = event.currentTarget.closest("[data-row]")
    if (!row) return
    const next = this.siblingRow(row, 1) || this.siblingRow(row, -1)
    const list = row.parentElement
    row.remove()
    if (this.kindValue === "nutrition_day" && list) this.syncFranja(list)
    this.changed()
    const focusTarget = next?.querySelector("[data-action~='block-editor#remove']") ||
      list?.closest("[data-franja]")?.querySelector("[data-action~='block-editor#openFranjaPicker']") ||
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
    this.dispatch("changed")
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
    row.classList.remove("block-row-new", "block-row-moved", "block-row-replaced")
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
