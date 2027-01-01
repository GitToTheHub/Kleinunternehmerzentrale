import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["account", "panel", "usage", "split", "amount", "privateHint", "service"]
  static values = { income: Boolean, reversal: Boolean }

  connect() { this.refresh() }

  refresh() {
    if (!this.hasAccountTarget) return this.refreshAllocation(true)

    const cash = this.accountTarget.value === "cash"
    this.panelTarget.hidden = !cash
    this.serviceTarget.hidden = cash
    const form = this.element.closest("form")
    const kind = form.querySelector('[name="bookkeeping_entry[kind]"]:checked')?.value
    const income = kind ? kind === "income" : this.incomeValue
    this.privateHintTarget.hidden = !income || this.reversalValue || this.accountTarget.value !== "private"
    this.refreshAllocation(cash)
  }

  refreshAllocation(cash) {
    const split = cash && this.usageTargets.some(input => input.checked && input.value === "split")
    this.usageTargets.forEach(input => {
      input.disabled = !cash
      input.required = cash
    })
    this.splitTarget.hidden = !split
    this.amountTarget.disabled = !split
    this.amountTarget.required = split
  }
}
