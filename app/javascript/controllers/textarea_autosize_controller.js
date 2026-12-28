import { Controller } from "@hotwired/stimulus"

// Fit existing and edited text, including fields revealed by Turbo or dialogs.
export default class extends Controller {
  connect() {
    this.observer = new ResizeObserver(entries => {
      const width = entries[0].contentRect.width
      if (width > 0 && width !== this.width) {
        this.width = width
        this.resize()
      }
    })
    this.observer.observe(this.element)
    this.resize()
  }

  disconnect() {
    this.observer.disconnect()
  }

  resize() {
    if (!this.element.getClientRects().length) return
    const style = getComputedStyle(this.element)
    const borders = parseFloat(style.borderTopWidth) + parseFloat(style.borderBottomWidth)
    this.element.style.height = 'auto'
    this.element.style.height = `${this.element.scrollHeight + borders}px`
  }
}
