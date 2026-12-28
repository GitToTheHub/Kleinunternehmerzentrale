import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  connect() {
    this.printMedia = window.matchMedia("print")
    this.finish = () => this.finishPrint()
    this.printMedia.addEventListener("change", this.finish)
    window.addEventListener("afterprint", this.finish)
  }

  disconnect() {
    this.printMedia.removeEventListener("change", this.finish)
    window.removeEventListener("afterprint", this.finish)
    clearTimeout(this.printTimer)
    cancelAnimationFrame(this.restoreFrame)
    this.printPosition = null
  }

  async print() {
    const element = document.querySelector('[data-controller~="invoice-pagination"]')
    const pagination = element && this.application.getControllerForElementAndIdentifier(element, "invoice-pagination")
    if (pagination && !(await pagination.ready)) return

    // In Safari erst den Klick abschließen, bevor der Druckdialog den Tab blockiert.
    clearTimeout(this.printTimer)
    this.printTimer = setTimeout(() => {
      if (!this.element.isConnected) return
      cancelAnimationFrame(this.restoreFrame)
      this.printPosition = { left: window.scrollX, top: window.scrollY, behavior: "instant" }
      window.print()
    }, 0)
  }

  finishPrint() {
    if (this.printMedia.matches || !this.printPosition) return
    const position = this.printPosition
    this.printPosition = null
    const restoreIfMoved = () => {
      if (window.scrollX !== position.left || window.scrollY !== position.top) window.scrollTo(position)
    }
    restoreIfMoved()
    this.restoreFrame = requestAnimationFrame(restoreIfMoved)
  }
}
