import { showDecisionDialog } from "dialog_focus"
import { Controller } from "@hotwired/stimulus"

const key = "photon-address-suggestions"

export default class extends Controller {
  static targets = ["dialog", "checkbox", "field", "warning"]

  connect() {
    this.restore()
  }

  restore(event) {
    if (event && event.key !== key && event.key !== null) return

    let choice
    try {
      choice = localStorage.getItem(key)
    } catch {
      this.warningTarget.hidden = false
    }
    this.apply(choice === "on")
    if (choice === "on" || choice === "off") {
      this.dialogTarget.close()
    } else if (!document.documentElement.hasAttribute("data-turbo-preview")) {
      showDecisionDialog(this.dialogTarget)
    }
  }

  // Die Browsereinstellung soll keine Entwurfsspeicherung auslösen.
  ignoreFormEvent(event) {
    event.stopPropagation()
  }

  choose({ params }) {
    const enabled = params.enabled ?? this.checkboxTarget.checked
    try {
      localStorage.setItem(key, enabled ? "on" : "off")
      this.warningTarget.hidden = true
    } catch {
      this.warningTarget.hidden = false
    }
    this.apply(enabled)
    this.dialogTarget.close()
  }

  apply(enabled) {
    this.checkboxTarget.checked = enabled
    for (const field of this.fieldTargets) {
      field.dataset.addressAutocompleteEnabledValue = enabled
    }
  }

  beforeCache() {
    this.dialogTarget.close()
    this.apply(false)
  }
}
