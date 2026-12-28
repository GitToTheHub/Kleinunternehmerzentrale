import { Controller } from '@hotwired/stimulus'

export default class extends Controller {
  connect() {
    this.observer = new MutationObserver(() => this.loading())
    this.observer.observe(this.element, { attributes: true, attributeFilter: ['src'] })
    this.loaded()
  }

  disconnect() { this.observer?.disconnect() }

  loading() {
    this.element.removeAttribute('data-frame-ready')
    this.element.setAttribute('aria-busy', 'true')
  }

  loaded() {
    const document = this.element.contentDocument
    if (!document || document.readyState !== 'complete' || document.URL === 'about:blank') {
      this.loading()
      return
    }
    // The load event waits for the document's stylesheets, preventing the
    // initial blank iframe from painting white inside a dark dialog.
    this.element.setAttribute('data-frame-ready', '')
    this.element.setAttribute('aria-busy', 'false')
  }
}
