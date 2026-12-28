import { Controller } from "@hotwired/stimulus"

// Erfolgsmeldungen bleiben in der Seite. Warnungen im Formular bleiben davon unabhängig.
export default class extends Controller {
  dismiss() {
    const keyboard = this.element.contains(document.activeElement)
    this.element.remove()
    if (!keyboard) return
    const heading = document.querySelector("main h1")
    if (!heading) return
    if (!heading.hasAttribute("tabindex")) heading.tabIndex = -1
    heading.focus({ preventScroll: true })
  }
}
