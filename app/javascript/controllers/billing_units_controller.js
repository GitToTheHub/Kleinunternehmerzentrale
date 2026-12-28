import { Controller } from "@hotwired/stimulus"
import { navigateSuggestions } from "suggestion_navigation"

export default class extends Controller {
  static targets = ["menu", "list", "unit", "error", "status", "popover", "name", "plural", "results", "custom"]
  static values = { url: String, custom: Object }

  connect() {
    this.prototypeRow = this.listTarget.firstElementChild.cloneNode(true)
    this.queue = Promise.resolve()
    this.reposition = () => this.position()
    window.visualViewport?.addEventListener("resize", this.reposition)
    window.visualViewport?.addEventListener("scroll", this.reposition)

    if (window.location.hash === "#billing-units") this.popoverTarget.showPopover()
  }

  disconnect() {
    window.visualViewport?.removeEventListener("resize", this.reposition)
    window.visualViewport?.removeEventListener("scroll", this.reposition)
  }

  reset(event) {
    if (event.newState !== "closed") return
    this.nameTarget.value = ""
    this.search()
  }

  load() {
    if (this.catalog) return
    this.loading ||= this.fetchCatalog()
    return this.loading
  }

  async fetchCatalog() {
    try {
      const response = await fetch(this.urlValue, { headers: { Accept: "application/json" } })
      if (!response.ok) throw new Error()
      this.catalog = Object.entries(await response.json()).map(([code, { label, title, terms }]) => ({
        code, label, title, terms: terms.map(term => term.toLowerCase())
      }))
      this.search()
    } catch {
      this.errorTarget.textContent = "Die Vorschläge konnten nicht geladen werden. Versuche es erneut."
    } finally {
      this.loading = false
    }
  }

  search() {
    this.errorTarget.textContent = ""
    this.resultsTarget.replaceChildren()
    const query = this.nameTarget.value.trim().toLowerCase()
    const matches = []
    if (query && this.catalog) {
      const own = Object.entries(this.customValue).map(([code, { name, plural }]) => ({
        code, label: name, title: name, terms: [name.toLowerCase(), plural.toLowerCase()]
      }))
      for (const unit of [...own, ...this.catalog]) {
        const rank = unit.terms.includes(query) ? 0 :
          unit.terms.some(term => term.startsWith(query)) ? 1 :
          unit.terms.some(term => term.includes(query)) ? 2 : 3
        if (rank < 3) matches.push({ ...unit, rank })
      }
    }
    matches.sort((a, b) => a.rank - b.rank || a.title.localeCompare(b.title, "de"))
    const exact = matches[0]?.rank === 0
    this.customTarget.hidden = !query || !this.catalog || exact
    if (this.customTarget.hidden) this.pluralTarget.value = ""
    this.exact = exact
    for (const { code, title, rank } of matches.slice(0, 5)) {
      if (exact && rank > 0) break
      const button = document.createElement("button")
      button.type = "button"
      button.className = "expense-search-result"
      button.textContent = title
      if (this.unitTargets.some(unit => unit.value === code)) {
        button.disabled = true
        button.textContent += " (bereits hinzugefügt)"
      }
      button.addEventListener("click", () => this.change({ operation: "add", code }))
      this.resultsTarget.append(button)
    }
    this.menuTarget.scrollTop = 0
    if (document.activeElement === this.nameTarget && query && this.catalog) this.reopen()
    else this.closeMenu()
  }

  position() {
    if (!this.menuTarget.matches(":popover-open")) return
    const input = this.nameTarget.getBoundingClientRect()
    const viewport = window.visualViewport
    const bottom = (viewport?.offsetTop || 0) + (viewport?.height || window.innerHeight)
    const top = input.bottom + 4
    Object.assign(this.menuTarget.style, {
      left: input.left + "px",
      top: top + "px",
      width: input.width + "px",
      maxHeight: Math.max(0, Math.min(300, bottom - top - 8)) + "px"
    })
  }

  escape(event) {
    if (!this.menuTarget.matches(":popover-open")) return
    event.preventDefault()
    event.stopPropagation()
    this.closeMenu()
    this.nameTarget.focus({ preventScroll: true })
  }

  closeMenu() {
    if (this.menuTarget.matches(":popover-open")) this.menuTarget.hidePopover()
    this.nameTarget.setAttribute("aria-expanded", "false")
  }

  reopen() {
    if (!this.resultsTarget.childElementCount && this.customTarget.hidden) return
    if (!this.menuTarget.matches(":popover-open")) this.menuTarget.showPopover()
    this.nameTarget.setAttribute("aria-expanded", "true")
    this.position()
  }

  keepFocus(event) {
    // Safari gibt dem angeklickten Button keinen Fokus und würde die Liste vor dem Klick schließen.
    if (event.target.closest("button")) event.preventDefault()
  }

  leave(event) {
    const field = event.currentTarget
    if (field.contains(event.relatedTarget)) return
    requestAnimationFrame(() => {
      if (field.isConnected && !field.contains(document.activeElement)) this.closeMenu()
    })
  }

  addCustom() {
    this.change({ operation: "add", name: this.nameTarget.value.trim(), plural: this.pluralTarget.value.trim() })
  }

  navigate(event) {
    if (event.target === this.pluralTarget) return
    if (event.key === "ArrowDown" && event.target === this.nameTarget) this.reopen()
    if (!this.menuTarget.matches(":popover-open")) return
    if (!this.customTarget.hidden && !this.resultsTarget.childElementCount) {
      if (event.key === "ArrowDown") {
        event.preventDefault()
        this.pluralTarget.focus()
      }
      return
    }
    navigateSuggestions(event, this.resultsTarget, this.nameTarget)
  }

  enable(code, name) {
    if (this.unitTargets.some(unit => unit.value === code)) return
    const row = this.prototypeRow.cloneNode(true)
    const button = row.querySelector("button")
    button.value = code
    button.title = name + " entfernen"
    button.setAttribute("aria-label", button.title)
    row.querySelector("span").textContent = name
    this.listTarget.append(row)
  }

  remove(event) {
    this.change({ operation: "remove", code: event.currentTarget.value })
  }

  isolate(event) {
    event.stopPropagation()
  }

  async enter(event) {
    if (event.isComposing || ![this.nameTarget, this.pluralTarget].includes(event.target)) return
    event.preventDefault()
    if (!this.nameTarget.value.trim()) return
    if (!this.catalog) await this.load()
    if (!this.catalog || !this.popoverTarget.matches(":popover-open")) return
    if (event.target === this.pluralTarget || !this.resultsTarget.childElementCount) return this.addCustom()
    if (this.exact && this.resultsTarget.childElementCount === 1) {
      this.resultsTarget.firstElementChild.click()
      return
    }
    this.reopen()
    this.errorTarget.textContent = "Wähle einen Vorschlag oder verwende die Eingabe als eigene Einheit."
  }

  change(change) {
    const adding = change.operation === "add"
    if (adding && this.nameTarget.readOnly) return
    if (adding) {
      this.nameTarget.readOnly = true
      this.closeMenu()
    }
    const button = this.unitTargets.find(unit => unit.value === change.code)
    if (button) button.disabled = true
    // Schnell aufeinanderfolgende Änderungen in derselben Reihenfolge übernehmen.
    this.queue = this.queue.then(() => this.persist(change)).finally(() => {
      if (button) button.disabled = false
      if (adding) this.nameTarget.readOnly = false
    })
  }

  async persist(change) {
    this.errorTarget.textContent = ""
    this.statusTarget.classList.add("visually-hidden")
    this.listTarget.setAttribute("aria-busy", "true")
    try {
      const response = await fetch(this.urlValue, {
        method: "PATCH",
        headers: { "Content-Type": "application/json", Accept: "application/json", "X-CSRF-Token": document.querySelector('meta[name="csrf-token"]')?.content || "" },
        body: JSON.stringify({ workflow: change })
      })
      const result = await response.json()
      if (!response.ok) {
        if (response.status !== 422) throw new Error()
        return this.failure(result.error)
      }
      const adding = change.operation === "add"
      const index = this.unitTargets.findIndex(unit => unit.value === change.code)
      this.customValue = result.custom_units || {}
      for (const button of this.unitTargets) {
        if (!result.units.includes(button.value)) button.closest("li").remove()
      }
      for (const code of result.units) this.enable(code, result.labels[code])
      this.updatePositions(result.units, result.labels)
      this.statusTarget.textContent = adding ? "Einheit hinzugefügt." : "Einheit entfernt."
      if (adding) this.nameTarget.value = ""
      this.search()
      if (!this.popoverTarget.matches(":popover-open")) return
      const next = adding ? this.nameTarget : this.unitTargets[index] || this.unitTargets[index - 1]
      if (adding || document.activeElement === document.body) next?.focus({ preventScroll: true })
    } catch {
      this.failure("Die Einheit konnte nicht gespeichert werden. Bitte versuche es erneut.")
    } finally {
      this.listTarget.removeAttribute("aria-busy")
    }
  }

  failure(message) {
    if (this.popoverTarget.matches(":popover-open")) this.errorTarget.textContent = message
    else {
      this.statusTarget.classList.remove("visually-hidden")
      this.statusTarget.textContent = message
    }
  }

  updatePositions(units, labels) {
    const panel = this.element.closest('[data-controller="invoice-lines"]')
    const update = (select, template = false) => {
      const previous = select.value
      select.replaceChildren(...units.map(code => new Option(labels[code], code)))
      select.value = !template && units.includes(previous) ? previous : units[0]
      if (!template && select.value !== previous) select.dispatchEvent(new Event("change", { bubbles: true }))
    }
    const selector = 'select[data-line-quantity-target="unit"]'
    panel.querySelectorAll(selector).forEach(select => update(select))
    panel.querySelectorAll("template").forEach(template => template.content.querySelectorAll(selector).forEach(select => update(select, true)))
  }
}
