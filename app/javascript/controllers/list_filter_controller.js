import { Controller } from "@hotwired/stimulus"
import { parsePrice } from "price_input"

// Nur im laufenden Tab. Suchbegriffe gelangen weder in URLs noch in den Browserspeicher.
let previous
const fields = ["query", "kind", "status", "from", "until", "amount"]

export default class extends Controller {
  static targets = ["panel", "row", "count", ...fields]
  static values = { scope: String }

  connect() {
    if (!this.hasPanelTarget) return
    this.panelTarget.hidden = false
    if (previous?.scope === this.scopeValue) {
      for (const key of fields) this[key + "Target"].value = previous.values[key]
      this.panelTarget.open = previous.open
      const top = previous.top
      if (!location.hash && top > 0) requestAnimationFrame(() => window.scrollTo({ top, behavior: "instant" }))
    }
    if (!document.documentElement.hasAttribute("data-turbo-preview")) previous = null
    this.apply()
    const target = this.element.querySelector(".invoice-list__item:target")
    if (target) target.scrollIntoView({ block: "nearest", behavior: "instant" })
  }

  remember() {
    if (!this.hasPanelTarget) return
    const values = Object.fromEntries(fields.map(key => [key, this[key + "Target"].value]))
    previous = { scope: this.scopeValue, values, open: this.panelTarget.open, top: window.scrollY }
  }

  reset() {
    for (const key of fields) this[key + "Target"].value = ""
    this.apply()
    this.queryTarget.focus()
  }

  apply() {
    const query = this.queryTarget.value.trim().toLocaleLowerCase("de")
    const kind = this.kindTarget.value
    const status = this.statusTarget.value
    const from = this.fromTarget.value
    const until = this.untilTarget.value
    const amount = this.amountTarget.value.trim()
    const value = parsePrice(amount)
    const error = amount && !Number.isFinite(value) ? "Gib einen Betrag wie 12,50 ein." :
      from && until && from > until ? "Das Bis-Datum liegt vor dem Von-Datum." : ""
    let matches = 0
    for (const row of this.rowTargets) {
      const data = row.dataset
      row.hidden = !error && !(
        data.search.toLocaleLowerCase("de").includes(query) &&
        (!kind || data.kind === kind) && (!status || data.status === status) &&
        (!from || data.date >= from) && (!until || data.date <= until) &&
        (!amount || Math.abs(Number(data.amount)) === value)
      )
      if (!row.hidden) matches++
    }
    for (const table of this.element.querySelectorAll(".bookkeeping-entries-table")) {
      table.hidden = !table.querySelector("tbody tr:not([hidden])")
    }
    this.countTarget.hidden = !(query || kind || status || from || until || amount)
    this.countTarget.textContent = error || `${matches} von ${this.rowTargets.length} Treffern angezeigt`
  }
}
