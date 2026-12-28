import { Controller } from '@hotwired/stimulus'
import { scrollToContext } from 'scroll_to_context'

export default class extends Controller {
  connect() {
    const form = this.element.closest('form')
    if (!form || form.querySelector('[data-controller~="validation-scroll"]') !== this.element) return
    // Wait for date pickers and other dynamic fields to finish connecting.
    this.frame = requestAnimationFrame(() => {
      this.frame = requestAnimationFrame(() => {
        const field = [...form.querySelectorAll('[aria-invalid="true"], .field_with_errors input, .field_with_errors select, .field_with_errors textarea')]
          .find(input => input.matches('input, select, textarea') && !input.disabled && input.type !== 'hidden' && !input.closest('[hidden]') && (input.getClientRects().length || input.closest('details:not([open])')))
        const target = field || form.querySelector('.form-errors')
        if (!target) return
        for (let parent = target.parentElement; parent && parent !== form; parent = parent.parentElement) {
          if (parent.matches('details')) parent.open = true
        }
        scrollToContext(target, { scrollTarget: field?.closest('.field, .field-feedback') || field?.labels?.[0] || target })
      })
    })
  }

  disconnect() { cancelAnimationFrame(this.frame) }
}
