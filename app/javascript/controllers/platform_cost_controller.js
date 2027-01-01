import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["choice", "fields"]

  connect() { this.refresh() }

  refresh() {
    this.fieldsTarget.hidden = this.fieldsTarget.disabled = !this.choiceTarget.checked
  }
}
