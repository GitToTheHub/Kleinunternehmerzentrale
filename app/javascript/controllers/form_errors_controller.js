import { Controller } from '@hotwired/stimulus'
import { scrollToContext } from 'scroll_to_context'

export default class extends Controller {
  static values = { messages: Object }

  connect() {
    this.form = this.element.closest('form')
    if (!this.form) return
    if (this.form.querySelector('[data-controller~="form-errors"]') !== this.element) return
    this.fields = new Map()
    this.frame = requestAnimationFrame(() => {
      for (const [attribute, message] of Object.entries(this.messagesValue)) {
        if (attribute === 'base' || attribute.includes('.')) continue
        const input = [...this.form.elements]
          .filter(field => field.name === attribute || this.attribute(field) === attribute)
          .map(field => this.inputControl(field))
          .find(field => !field.disabled && field.type !== 'hidden' && !field.closest('[hidden]') &&
            (field.getClientRects().length || field.closest('details:not([open])')))
        if (!input || !this.show(input, message)) continue
        for (const item of this.form.querySelectorAll('[data-form-error-attribute]')) {
          if (item.dataset.formErrorAttribute === attribute) item.remove()
        }
      }
      const summary = this.form.querySelector('[data-form-error-summary]')
      if (summary && !summary.querySelector('li')) summary.remove()
    })
    this.onInvalid = event => this.invalid(event)
    this.onChange = event => this.changed(event)
    this.form.addEventListener('invalid', this.onInvalid, true)
    this.form.addEventListener('input', this.onChange)
    this.form.addEventListener('change', this.onChange)
  }

  attribute(input) {
    return input.name?.match(/\[([^\]]+)\](?:\[\])?$/)?.[1]?.replace(/\(\d+i\)$/, '')
  }

  group(input) {
    return input.closest('.field, .checkbox-field, fieldset, .field-feedback') || input.parentElement
  }

  inputControl(input) {
    return input.closest('.date-picker')?.querySelector('input[id$="_display"]') || input
  }

  show(input, message) {
    if (!input.matches('input, select, textarea') || input.type === 'hidden') return
    const group = this.group(input)
    const hint = this.fields.get(input)?.hint || document.createElement('p')
    hint.className = 'field-error'
    hint.id ||= `${input.id || crypto.randomUUID()}-error`
    hint.setAttribute('role', 'alert')
    if (hint.textContent !== message) hint.textContent = message
    if (!group.contains(hint)) group.append(hint)
    group.classList.add('field-feedback', 'field-invalid')
    input.setAttribute('aria-invalid', 'true')
    const descriptions = new Set((input.getAttribute('aria-describedby') || '').split(' ').filter(Boolean))
    descriptions.add(hint.id)
    input.setAttribute('aria-describedby', [...descriptions].join(' '))
    this.fields.set(input, { group, hint })
    return true
  }

  invalid(event) {
    const input = event.target
    if (!input.matches('input, select, textarea') || input.closest('.rich-text, .invoice-number-editor')) return
    event.preventDefault()
    const label = (input.type === 'radio' || input.type === 'checkbox' ? input.closest('fieldset')?.querySelector('legend') : input.labels?.[0])?.textContent.replace(/Pflichtfeld/g, '').trim()
    const message = this.message(input, label)
    this.show(input, message)
    if (this.invalidFrame) return
    input.focus({ preventScroll: true })
    this.invalidFrame = requestAnimationFrame(() => {
      this.invalidFrame = null
      if (!input.isConnected || input.validity.valid) return
      for (let parent = input.parentElement; parent && parent !== this.form; parent = parent.parentElement) {
        if (parent.matches('details')) parent.open = true
      }
      scrollToContext(input, { scrollTarget: this.group(input), alignment: 'center', behavior: 'instant' })
    })
  }

  message(input, label) {
    if (input.validity.valueMissing) return input.dataset.requiredMessage || (label ? `${label} muss ausgefüllt werden.` : 'Bitte dieses Feld ausfüllen.')
    if (input.validity.customError) return input.validationMessage
    if (input.type === 'email') return 'Bitte eine gültige E-Mail-Adresse eingeben (z. B. name@beispiel.de).'
    if (input.validity.rangeUnderflow) return `${label || 'Der Wert'} muss mindestens ${input.min} betragen.`
    if (input.validity.rangeOverflow) return `${label || 'Der Wert'} darf höchstens ${input.max} betragen.`
    if (input.validity.tooShort) return `${label || 'Die Eingabe'} muss mindestens ${input.minLength} Zeichen enthalten.`
    if (input.validity.tooLong) return `${label || 'Die Eingabe'} darf höchstens ${input.maxLength} Zeichen enthalten.`
    return `${label || 'Dieses Feld'} enthält einen ungültigen Wert.`
  }

  changed(event) {
    const input = this.inputControl(event.target)
    if (!input.validity) return
    const candidates = input.type === 'radio' ? [...this.fields.keys()].filter(field => field.name === input.name) : [input]
    for (const field of candidates) {
      const state = this.fields.get(field)
      if (!state || !field.validity.valid) continue
      field.removeAttribute('aria-invalid')
      const ids = (field.getAttribute('aria-describedby') || '').split(' ').filter(id => id && id !== state.hint.id)
      if (ids.length) field.setAttribute('aria-describedby', ids.join(' '))
      else field.removeAttribute('aria-describedby')
      state.hint.remove()
      this.fields.delete(field)
      if (![...this.fields.values()].some(other => other.group === state.group)) {
        state.group.classList.remove('field-invalid')
      }
    }
  }

  disconnect() {
    cancelAnimationFrame(this.frame)
    cancelAnimationFrame(this.invalidFrame)
    this.form?.removeEventListener('invalid', this.onInvalid, true)
    this.form?.removeEventListener('input', this.onChange)
    this.form?.removeEventListener('change', this.onChange)
  }
}
