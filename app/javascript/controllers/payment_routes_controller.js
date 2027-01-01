import { Controller } from "@hotwired/stimulus"
import { confirmPopupDiscard } from "unsaved_changes"

export default class extends Controller {
  static targets = ["group", "entry"]

  choose(event) {
    const card = event.target.closest("a[aria-controls]")
    if (!card || event.metaKey || event.ctrlKey || event.shiftKey || event.altKey) return
    const panel = document.getElementById(card.getAttribute("aria-controls"))
    if (!panel) return
    event.preventDefault()
    if (card.getAttribute("aria-expanded") === "true") {
      this.reveal(panel)
      return
    }
    if (!confirmPopupDiscard(this.entryTarget)) return

    // Reset only the current choice and its descendants, never the parent cards.
    const groups = this.groupTargets
    for (const group of groups.slice(groups.indexOf(event.currentTarget))) {
      for (const active of group.querySelectorAll('[aria-expanded="true"]')) {
        active.setAttribute("aria-expanded", "false")
        document.getElementById(active.getAttribute("aria-controls")).hidden = true
      }
    }
    card.setAttribute("aria-expanded", "true")
    panel.hidden = false
    if (panel === this.entryTarget) {
      this.load(card.href)
    } else {
      this.entryTarget.replaceChildren()
      this.reveal(panel)
    }
  }

  load(url) {
    // A new frame isolates late responses when the user changes cards quickly.
    const frame = document.createElement("turbo-frame")
    frame.id = "payment-form"
    frame.setAttribute("target", "_top")
    const fallback = document.createElement("a")
    fallback.href = url
    fallback.textContent = "Formular separat öffnen"
    frame.append("Formular wird geladen … ", fallback)
    frame.src = url
    frame.addEventListener("turbo:frame-load", () => {
      if (frame.isConnected && !frame.contains(document.activeElement)) this.reveal(this.entryTarget)
    })
    frame.addEventListener("turbo:frame-missing", event => {
      event.preventDefault()
      frame.replaceChildren("Das Formular konnte nicht geladen werden. ", fallback)
    })
    this.entryTarget.replaceChildren(frame)
  }

  switchCash(event) {
    if (event.metaKey || event.ctrlKey || event.shiftKey || event.altKey) return
    if (!confirmPopupDiscard(this.entryTarget)) event.preventDefault()
  }

  reveal(panel) {
    panel.focus({ preventScroll: true })
    const { top, bottom } = panel.getBoundingClientRect()
    const providersClipped = panel.id === "payment-providers" && (top < 0 || bottom > window.innerHeight)
    if (providersClipped || top > window.innerHeight - 160) {
      panel.scrollIntoView({ block: "start" })
    }
  }
}
