import { Controller } from "@hotwired/stimulus"
import { readStripeReport } from "stripe_report"

export default class extends Controller {
  static targets = ["file", "rows", "status", "submit"]
  static values = { rules: Object }

  connect() { this.reset() }

  reset() {
    this.rowsTarget.value = ""
    this.statusTarget.textContent = ""
    this.submitTarget.disabled = true
  }

  async read() {
    this.reset()
    const file = this.fileTarget.files[0]
    if (!file) return
    try {
      if (file.size > 5 * 1024 * 1024) throw new Error("Maximal 5 MB. Bitte wähle einen kürzeren Zeitraum.")
      const bytes = await file.arrayBuffer()
      if (file !== this.fileTarget.files[0]) return
      const rows = readStripeReport(new TextDecoder("utf-8", { fatal: true }).decode(bytes), this.rulesValue)
      this.rowsTarget.value = JSON.stringify(rows)
      this.statusTarget.textContent = `Lokal gelesen: ${rows.length} Vorgänge. Noch nichts gebucht.`
      this.submitTarget.disabled = false
    } catch (error) {
      this.statusTarget.textContent = error instanceof TypeError ? "Bitte verwende eine UTF-8-CSV von Stripe." : error.message
    }
  }
}
