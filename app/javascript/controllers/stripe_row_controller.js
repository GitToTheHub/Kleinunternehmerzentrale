import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["purpose", "details", "recognition", "date", "year"]

  connect() { this.refresh() }

  refresh() {
    const field = this.purposeTarget
    const skip = field.type === "checkbox" ? field.checked : field.value === "skip"
    this.recognitionTarget.hidden = skip
    this.detailsTarget.hidden = this.detailsTarget.disabled = skip
    this.updateYear()
  }

  updateYear() {
    if (!this.hasYearTarget) return
    const { value, dataset } = this.dateTarget
    const label = value === dataset.original ? "Vorschlag" : "Deine Auswahl"
    this.yearTarget.textContent = value ? `${label}: EÜR ${value.split("-")[0]}` : "Datum auswählen"
  }
}
