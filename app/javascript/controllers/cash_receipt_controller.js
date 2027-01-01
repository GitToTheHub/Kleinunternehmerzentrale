import { Controller } from "@hotwired/stimulus"
import { formatPrice, parsePrice } from "price_input"

export default class extends Controller {
  static targets = ["invoice", "details", "amount", "toggle", "tip", "extra", "total"]

  connect() {
    this.invoiceChanged()
  }

  invoiceChanged() {
    const invoice = this.hasInvoiceTarget && this.invoiceTarget.selectedOptions[0]
    const linked = Boolean(invoice?.value)
    if (linked) {
      if (!this.amountTarget.readOnly) this.previousAmount = this.amountTarget.value
      this.amountTarget.value = formatPrice(invoice.dataset.amount)
    } else if (this.amountTarget.readOnly) {
      this.amountTarget.value = this.previousAmount || ""
    }
    this.amountTarget.readOnly = linked
    this.detailsTarget.hidden = this.detailsTarget.disabled = linked
    this.amountTarget.dispatchEvent(new Event("input", { bubbles: true }))
  }

  update() {
    if (!this.hasToggleTarget) return
    const include = this.toggleTarget.checked
    this.tipTarget.hidden = this.tipTarget.disabled = !include
    const payment = parsePrice(this.amountTarget.value)
    const tip = parsePrice(this.extraTarget.value)
    this.totalTarget.hidden = !(include && payment > 0 && tip > 0)
    if (this.totalTarget.hidden) return

    const cents = Math.round(payment * 100) + Math.round(tip * 100)
    this.totalTarget.textContent = `Insgesamt bar erhalten: ${formatPrice(cents / 100)} €`
  }
}
