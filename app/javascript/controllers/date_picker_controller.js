import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["input", "trigger", "calendar", "month", "days", "todayButton", "endField", "endInput", "applyDay", "rangeHint"]
  static values = { minDateField: String, minError: String, minExclusive: Boolean, describedBy: String }

  connect() {
    this.inDialog = Boolean(this.element.closest("dialog"))
    this.touchPointer = window.matchMedia("(pointer: coarse)")
    if (this.inDialog) this.calendarTarget.setAttribute("popover", "manual")
    // Keep pointer clicks from blurring the field before the calendar button's
    // click runs (some browsers report no relatedTarget for button focus).
    this.keepCalendarFocus = event => {
      if (event.button === 0 && event.target.closest("button")) event.preventDefault()
    }
    this.calendarTarget.addEventListener("pointerdown", this.keepCalendarFocus)
    this.textInput = document.createElement("input")
    this.textInput.type = "text"
    this.textInput.dataset.unsavedDateInput = ""
    this.textInput.id = `${this.inputTarget.id}_display`
    this.textInput.placeholder = this.hasEndInputTarget ? "TT.MM.JJJJ – TT.MM.JJJJ" : "TT.MM.JJJJ"
    this.textInput.autocomplete = "off"
    if (this.inputTarget.dataset.action) this.textInput.dataset.action = this.inputTarget.dataset.action
    this.textInput.setAttribute("aria-haspopup", "dialog")
    this.textInput.setAttribute("aria-controls", this.calendarTarget.id)
    this.textInput.setAttribute("aria-expanded", "false")
    if (this.describedByValue) this.textInput.setAttribute("aria-describedby", this.describedByValue)
    this.textInput.addEventListener("click", () => {
      if (this.touchPointer.matches) this.close(false)
      else this.open()
    })
    this.textInput.addEventListener("blur", () => {
      if (this.inputTarget.value && this.textInput.validity.valid) this.syncDisplay()
    })
    this.inputTarget.after(this.textInput)
    this.label = document.querySelector(`label[for="${this.inputTarget.id}"]`)
    if (this.label) {
      this.label.htmlFor = this.textInput.id
      this.label.id ||= `${this.inputTarget.id}_label`
      this.triggerTarget.id = `${this.inputTarget.id}_calendar_button`
      this.triggerTarget.setAttribute("aria-labelledby", `${this.triggerTarget.id} ${this.label.id}`)
    }
    this.inputTarget.type = "hidden"
    this.triggerTarget.hidden = false
    if (this.hasEndFieldTarget) this.endFieldTarget.hidden = true
    this.syncDisplay()
    this.syncConstraints()
    this.syncMinimum()
    this.observer = new MutationObserver(() => this.syncConstraints())
    this.observer.observe(this.inputTarget, { attributes: true, attributeFilter: ["required", "disabled", "readonly", "min", "max"] })
    this.element.classList.add("date-picker--enhanced")
    this.reposition = () => this.position()
    window.visualViewport?.addEventListener("resize", this.reposition)
    window.visualViewport?.addEventListener("scroll", this.reposition)
  }

  disconnect() {
    window.visualViewport?.removeEventListener("resize", this.reposition)
    window.visualViewport?.removeEventListener("scroll", this.reposition)
    this.observer?.disconnect()
    this.calendarTarget.removeEventListener("pointerdown", this.keepCalendarFocus)
    this.close(false)
    this.textInput?.remove()
    this.triggerTarget.hidden = true
    this.inputTarget.type = "date"
    if (this.hasEndFieldTarget) this.endFieldTarget.hidden = false
    if (this.label) this.label.htmlFor = this.inputTarget.id
    this.element.classList.remove("date-picker--enhanced")
  }

  syncConstraints() {
    this.textInput.required = this.inputTarget.required
    this.textInput.disabled = this.inputTarget.disabled
    this.textInput.readOnly = this.inputTarget.readOnly
    this.triggerTarget.disabled = this.inputTarget.disabled || this.inputTarget.readOnly
    if (this.triggerTarget.disabled) this.close(false)
    this.validateText()
  }

  syncDisplay() {
    const from = this.inputTarget.value
    const to = this.hasEndInputTarget ? this.endInputTarget.value : ""
    this.textInput.value = [from, to].filter(Boolean).map(date => date.split("-").reverse().join(".")).join(" – ")
    this.validateText()
  }

  parsedRange() {
    const parts = this.textInput.value.trim().split(/\s*(?:[–—-]|\bbis\b)\s*/i)
    const dates = parts.map(part => this.parse(part))
    if (dates.length > 2 || dates.some(date => !date) || (dates.length === 2 && dates[1] <= dates[0])) return null
    return dates
  }

  parse(value, today = new Date()) {
    const match = value.trim().match(/^(\d{1,2})\.(\d{1,2})(?:\.(\d{4})|\.?)$/)
    if (!match) return ""
    const day = Number(match[1])
    const month = Number(match[2])
    let year = match[3] ? Number(match[3]) : today.getFullYear()
    if (!match[3]) {
      if (today.getMonth() === 11 && month === 1) year += 1
      else if (today.getMonth() === 0 && month === 12) year -= 1
    }
    const date = new Date(year, month - 1, day)
    if (date.getFullYear() !== year || date.getMonth() !== month - 1 || date.getDate() !== day) return ""
    return this.iso(date)
  }

  syncMinimum() {
    if (!this.minDateFieldValue) return
    const source = document.getElementById(this.minDateFieldValue)
    if (!source) return
    let minimum = source.value
    if (minimum && this.minExclusiveValue) {
      const date = new Date(`${minimum}T12:00:00`)
      date.setDate(date.getDate() + 1)
      minimum = this.iso(date)
    }
    const changed = this.inputTarget.min !== minimum
    this.inputTarget.min = minimum
    this.validateText()
    if (changed && !this.calendarTarget.hidden) this.render()
  }

  validateText() {
    if (this.hasEndInputTarget) {
      const message = this.textInput.value.trim() && !this.parsedRange()
        ? "Gib ein gültiges Datum oder einen Zeitraum ein. Das Ende muss nach dem Beginn liegen."
        : ""
      this.textInput.setCustomValidity(message)
      return
    }
    const value = this.parse(this.textInput.value)
    let message = ""
    if (this.textInput.value.trim()) {
      if (!value || (this.inputTarget.max && value > this.inputTarget.max)) message = "Bitte gib ein gültiges Datum als TT.MM.JJJJ ein."
      else if (this.inputTarget.min && value < this.inputTarget.min) message = this.minErrorValue || "Bitte gib ein gültiges Datum als TT.MM.JJJJ ein."
    }
    this.textInput.setCustomValidity(message)
  }

  update(event) {
    if (event.target === this.textInput) {
      if (this.hasEndInputTarget) {
        this.pendingDay = null
        const dates = this.textInput.value.trim() ? this.parsedRange() : []
        if (dates) this.setBounds(...dates)
        this.validateText()
        if (event.type === "input") this.previewInput()
        return
      }
      this.inputTarget.value = this.parse(this.textInput.value)
      this.validateText()
      if (event.type === "input") {
        if (this.touchPointer.matches || this.calendarTarget.hidden || this.inputTarget.value) this.previewInput()
        else this.render()
      }
    } else if (event.target === this.inputTarget || (this.hasEndInputTarget && event.target === this.endInputTarget)) this.syncDisplay()
  }

  previewInput() {
    if (this.touchPointer.matches) this.close(false)
    else this.open()
  }

  keepTriggerFocus(event) {
    if (event.button === 0) event.preventDefault()
  }

  toggleCalendar() {
    if (!this.calendarTarget.hidden && this.openedFromTrigger) {
      this.close()
      return
    }
    this.triggerTarget.focus({ preventScroll: true })
    this.open(true)
  }

  get rangeEnd() {
    if (!this.hasEndInputTarget || this.pendingDay || !this.textInput.validity.valid) return ""
    return this.endInputTarget.value
  }

  open(fromTrigger = false) {
    if (this.inputTarget.disabled || this.inputTarget.readOnly) return
    this.openedFromTrigger = fromTrigger
    this.dispatch("opening", { prefix: "date-picker" })
    this.syncMinimum()
    const initialDate = this.rangeEnd || this.inputTarget.value
    let date = initialDate ? new Date(`${initialDate}T12:00:00`) : new Date()
    if (!initialDate && this.minExclusiveValue && this.inputTarget.min) date = new Date(`${this.inputTarget.min}T12:00:00`)
    if (this.inputTarget.min && this.iso(date) < this.inputTarget.min) date = new Date(`${this.inputTarget.min}T12:00:00`)
    if (this.inputTarget.max && this.iso(date) > this.inputTarget.max) date = new Date(`${this.inputTarget.max}T12:00:00`)
    this.focusDate = this.iso(date)
    this.visibleMonth = new Date(date.getFullYear(), date.getMonth(), 1)
    this.calendarTarget.hidden = false
    if (this.inDialog) this.calendarTarget.showPopover()
    this.textInput.setAttribute("aria-expanded", "true")
    this.triggerTarget.setAttribute("aria-expanded", "true")
    this.render()
    this.position(true)
  }

  position(ensureVisible = false) {
    if (this.calendarTarget.hidden) return
    const margin = 8
    const viewport = window.visualViewport
    const viewportTop = viewport?.offsetTop || 0
    const viewportLeft = viewport?.offsetLeft || 0
    const viewportRight = viewportLeft + (viewport?.width || window.innerWidth)
    const viewportBottom = viewportTop + (viewport?.height || window.innerHeight)
    let field = this.textInput.getBoundingClientRect()
    const actions = this.inDialog
      ? this.element.closest("dialog").querySelector(".invoice-actions")
      : document.querySelector(".invoice-form__actions")
    const footer = actions?.getBoundingClientRect()
    const bottom = footer && footer.bottom > viewportTop && footer.top < viewportBottom
      ? Math.min(viewportBottom, footer.top) - margin : viewportBottom - margin
    const top = viewportTop + margin
    const calendar = this.calendarTarget.getBoundingClientRect()
    if (this.inDialog) {
      this.calendarTarget.style.left = `${Math.max(viewportLeft + margin, Math.min(field.left, viewportRight - calendar.width - margin))}px`
      this.calendarTarget.style.top = `${Math.max(top, Math.min(field.bottom + margin, bottom - calendar.height))}px`
      return
    }
    if (ensureVisible === true) {
      const missing = field.bottom + margin + calendar.height - bottom
      const scroll = Math.min(Math.max(0, missing), Math.max(0, field.top - top))
      if (scroll > 0) {
        const instant = this.touchPointer.matches || window.matchMedia("(prefers-reduced-motion: reduce)").matches
        window.scrollTo({ top: window.scrollY + scroll, behavior: instant ? "instant" : "smooth" })
        field = this.textInput.getBoundingClientRect()
      }
    }
    this.calendarTarget.style.left = `${Math.max(viewportLeft + margin, Math.min(field.left, viewportRight - calendar.width - margin)) - field.left}px`
  }

  close(commit = true) {
    if (this.calendarTarget.hidden) return
    if (this.pendingDay && commit !== false) this.commitDates(this.pendingDay)
    this.pendingDay = null
    const focused = this.calendarTarget.contains(document.activeElement)
    if (focused) this.focusAnchor()
    if (this.inDialog) this.calendarTarget.hidePopover()
    this.calendarTarget.hidden = true
    this.textInput.setAttribute("aria-expanded", "false")
    this.triggerTarget.setAttribute("aria-expanded", "false")
    this.openedFromTrigger = false
  }

  focusAnchor() {
    const anchor = this.openedFromTrigger ? this.triggerTarget : this.textInput
    anchor.focus({ preventScroll: true })
  }

  focusout(event) {
    if (this.element.contains(event.relatedTarget)) return
    // Safari can omit relatedTarget when moving focus between picker controls.
    if (event.relatedTarget) this.close()
    else queueMicrotask(() => {
      if (this.element.isConnected && !this.element.contains(document.activeElement)) this.close()
    })
  }

  outside(event) {
    if (!this.element.contains(event.target)) this.close()
  }

  previous() { this.moveMonth(-1) }
  next() { this.moveMonth(1) }

  moveMonth(offset) {
    this.visibleMonth.setMonth(this.visibleMonth.getMonth() + offset)
    this.render()
    this.position(true)
  }

  iso(date) {
    return `${date.getFullYear()}-${String(date.getMonth() + 1).padStart(2, "0")}-${String(date.getDate()).padStart(2, "0")}`
  }

  today() {
    const today = this.iso(new Date())
    if (this.hasEndInputTarget) this.finishRange(today)
    else this.select(today)
  }

  setBounds(from = "", to = "") {
    this.inputTarget.value = from
    this.endInputTarget.value = to
  }

  commitDates(from, to) {
    this.setBounds(from, to)
    this.syncDisplay()
    this.inputTarget.dispatchEvent(new Event("input", { bubbles: true }))
    this.inputTarget.dispatchEvent(new Event("change", { bubbles: true }))
  }

  finishRange(from, to) {
    this.pendingDay = null
    this.commitDates(from, to)
    this.close()
  }

  applyDay() {
    if (this.pendingDay) this.finishRange(this.pendingDay)
  }

  previewRange(event) {
    if (event.pointerType === "touch") return
    const candidate = event.target.closest("button[data-date]:not(:disabled)")
    this.markRangePreview(candidate?.dataset.date)
  }

  clearRangePreview(event) {
    if (event.type === "pointerleave") {
      const focused = this.daysTarget.contains(document.activeElement) ? document.activeElement : null
      this.markRangePreview(focused?.dataset.date)
    } else if (!this.daysTarget.contains(event.relatedTarget)) this.markRangePreview()
  }

  markRangePreview(candidate) {
    if (!this.pendingDay) return
    const [from, to] = [this.pendingDay, candidate || this.pendingDay].sort()
    this.daysTarget.querySelectorAll("button[data-date]").forEach(button => {
      const date = button.dataset.date
      button.classList.toggle("date-picker__in-range", date > from && date < to)
      button.classList.toggle("date-picker__range-end-preview", date === candidate && candidate !== this.pendingDay)
    })
  }

  selectable(value) {
    return !((this.inputTarget.min && value < this.inputTarget.min) || (this.inputTarget.max && value > this.inputTarget.max))
  }

  select(value) {
    if (!this.selectable(value)) return
    if (this.hasEndInputTarget) {
      if (this.pendingDay) {
        const [from, to] = [this.pendingDay, value].sort()
        this.finishRange(from, from === to ? "" : to)
      } else {
        const focusedDay = this.daysTarget.contains(document.activeElement)
        if (focusedDay) this.focusAnchor()
        this.pendingDay = value
        this.render()
        this.position(true)
        if (focusedDay) this.daysTarget.querySelector(`button[data-date="${value}"]`)?.focus({ preventScroll: true })
      }
      return
    }
    this.inputTarget.value = value
    this.syncDisplay()
    this.inputTarget.dispatchEvent(new Event("input", { bubbles: true }))
    this.inputTarget.dispatchEvent(new Event("change", { bubbles: true }))
    this.close()
  }

  keydown(event) {
    if (event.key === "Enter" && event.target === this.textInput && !event.isComposing) {
      event.preventDefault()
      this.close()
      if (this.textInput.reportValidity()) this.syncDisplay()
    } else if (event.key === "Tab" && event.target === this.textInput) {
      this.close()
    } else if (event.key === "Escape" && !this.calendarTarget.hidden) {
      event.preventDefault()
      event.stopPropagation()
      this.close(false)
    } else if (event.key === "ArrowDown" && (event.target === this.textInput || event.target === this.triggerTarget)) {
      event.preventDefault()
      this.open(event.target === this.triggerTarget)
      const day = this.daysTarget.querySelector(`button[data-date="${this.focusDate}"]:not(:disabled)`) || this.daysTarget.querySelector("button:not(:disabled)")
      day?.focus({ preventScroll: true })
    }
  }

  render() {
    const year = this.visibleMonth.getFullYear()
    const month = this.visibleMonth.getMonth()
    this.monthTarget.textContent = this.visibleMonth.toLocaleDateString("de-DE", { month: "long", year: "numeric" })
    const offset = (this.visibleMonth.getDay() + 6) % 7
    const count = new Date(year, month + 1, 0).getDate()
    const today = this.iso(new Date())
    const partialDay = this.textInput.value.trim().match(/^(\d{1,2})\.?$/)
    const suggestedDay = partialDay ? Number(partialDay[1]) : 0
    const suggestion = suggestedDay >= 1 && suggestedDay <= count
      ? this.iso(new Date(year, month, suggestedDay)) : ""
    const invalidRange = this.hasEndInputTarget && !this.textInput.validity.valid
    const selected = this.pendingDay || (!invalidRange && this.inputTarget.value) || (this.selectable(suggestion) ? suggestion : "")
    const rangeEnd = this.rangeEnd
    if (selected) this.focusDate = rangeEnd || selected
    if (this.hasApplyDayTarget) {
      this.rangeHintTarget.hidden = Boolean(rangeEnd)
      this.applyDayTarget.hidden = !this.pendingDay
      this.rangeHintTarget.textContent = this.pendingDay ? "Wähle den zweiten Tag für einen Zeitraum." : "Wähle den ersten Tag."
    }
    this.todayButtonTarget.disabled = !this.selectable(today)
    const cells = []
    for (let index = 0; index < offset; index++) cells.push(document.createElement("span"))
    for (let day = 1; day <= count; day++) {
      const date = new Date(year, month, day)
      const value = this.iso(date)
      const button = document.createElement("button")
      button.type = "button"
      button.textContent = day
      button.setAttribute("data-date", value)
      button.setAttribute("aria-label", date.toLocaleDateString("de-DE", { dateStyle: "full" }))
      button.setAttribute("aria-pressed", String(value === selected || value === rangeEnd))
      if (rangeEnd && value > selected && value < rangeEnd) button.classList.add("date-picker__in-range")
      if (value === today) button.setAttribute("aria-current", "date")
      button.disabled = !this.selectable(value)
      button.addEventListener("click", () => this.select(value))
      cells.push(button)
    }
    this.daysTarget.replaceChildren(...cells)
  }
}
