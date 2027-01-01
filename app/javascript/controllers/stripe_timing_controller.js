import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["status", "pending", "unclear", "date", "hint", "input", "year", "booking"]

  connect() { this.refresh() }

  refresh() {
    const status = this.statusTarget.value
    const ready = status === "succeeded" || status === "verified"
    this.pendingTarget.hidden = status !== "pending"
    this.unclearTarget.hidden = status !== "unclear"
    for (const section of [this.dateTarget, this.bookingTarget]) {
      section.hidden = section.disabled = !ready
    }
    this.hintTarget.textContent = status === "verified"
      ? "Trage den bestätigten Tag ein, an dem Stripe das Geld für dich erhalten hat."
      : "Übernimm den Tag von „Zahlung erfolgreich“, wenn Stripe das Geld an diesem Tag für dich erhalten hat."
    const date = this.inputTarget.value
    this.yearTarget.hidden = !ready || !date
    if (this.yearTarget.hidden) return
    if (date > this.yearTarget.dataset.today) {
      this.yearTarget.textContent = "Das Datum liegt in der Zukunft. Hast du „Geldmittel verfügbar“ statt des Zahlungseingangs übernommen?"
      return
    }
    const year = date.slice(0, 4)
    this.yearTarget.textContent = `Einnahme für die EÜR ${year} – vorausgesetzt, Stripe hat das Geld an diesem Tag für dich erhalten. Eine spätere Freigabe ändert das Jahr dann nicht. Prüfe die Gebühren nach ihrem eigenen Abzugsdatum.`
  }
}
