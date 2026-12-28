import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = ["dialog", "content", "title"]

  async open(event) {
    if (event.defaultPrevented || event.button !== 0 || event.metaKey || event.ctrlKey || event.shiftKey || event.altKey) return
    event.preventDefault()
    const link = event.currentTarget
    this.opener = link
    const url = new URL(link.href)
    url.searchParams.set("payment_popup", "1")
    this.request?.abort()
    const request = this.request = new AbortController()
    const loading = setTimeout(() => {
      if (request.signal.aborted) return
      this.titleTarget.textContent = "Zahlung wird geladen …"
      this.contentTarget.setAttribute("aria-busy", "true")
      this.dialogTarget.showModal()
    }, 200)
    try {
      const response = await fetch(url, { signal: request.signal, headers: { Accept: "text/html" } })
      if (!response.ok || response.redirected) throw new Error()
      const html = await response.text()
      if (request.signal.aborted) return
      this.contentTarget.innerHTML = html
      this.titleTarget.textContent = this.contentTarget.querySelector("[data-payment-title]").dataset.paymentTitle
      if (!this.dialogTarget.open) this.dialogTarget.showModal()
    } catch {
      if (!request.signal.aborted) window.location.assign(link.href)
    } finally {
      clearTimeout(loading)
      if (!request.signal.aborted) this.contentTarget.removeAttribute("aria-busy")
    }
  }

  closed() {
    if (this.dialogTarget.open) return
    this.request?.abort()
    this.contentTarget.replaceChildren()
    this.contentTarget.removeAttribute("aria-busy")
    this.opener?.focus({ preventScroll: true })
  }

  close() {
    this.request?.abort()
    if (this.hasDialogTarget) this.dialogTarget.close()
  }

  disconnect() {
    this.request?.abort()
  }

  async submit(event) {
    event.preventDefault()
    const form = event.target
    const button = event.submitter
    if (button?.disabled) return
    if (button) button.disabled = true
    try {
      const headers = { Accept: "application/json" }
      const token = document.querySelector('meta[name="csrf-token"]')?.content
      if (token) headers["X-CSRF-Token"] = token
      const response = await fetch(form.action, {
        method: "POST",
        body: new FormData(form),
        headers
      })
      if (response.ok) {
        this.contentTarget.replaceChildren()
        const destination = new URL((await response.json()).location, window.location.href)
        if (destination.pathname === window.location.pathname && destination.search === window.location.search) {
          window.history.replaceState(null, "", destination)
          window.location.reload()
        } else {
          window.location.assign(destination)
        }
      } else if (response.status === 422) {
        this.contentTarget.innerHTML = await response.text()
        this.contentTarget.querySelector("[role=alert]")?.setAttribute("tabindex", "-1")
        this.contentTarget.querySelector("[role=alert]")?.focus()
      } else {
        this.showError()
      }
    } catch {
      this.showError()
    } finally {
      if (button) button.disabled = false
    }
  }

  showError() {
    let error = this.contentTarget.querySelector("[role=alert]")
    if (!error) {
      error = document.createElement("p")
      error.className = "flash-message flash-message--alert"
      error.setAttribute("role", "alert")
      this.contentTarget.prepend(error)
    }
    error.textContent = "Die Zahlung konnte nicht bestätigt werden. Bitte versuche es erneut."
  }
}
