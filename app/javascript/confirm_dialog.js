import { Turbo } from "@hotwired/turbo-rails"
import { showDecisionDialog } from "dialog_focus"

// Wie im Vereinsmanagement, mit den lokalen Rails-Buttons und ohne Vereinsaktionen.
let activeDialog

export function confirmAction(message, deleting = false) {
  if (activeDialog) return Promise.resolve(false)
  const dialog = document.querySelector("dialog.confirm-dialog")
  const opener = document.activeElement
  dialog.querySelector("h2").textContent = deleting ? "Löschen bestätigen" : "Aktion bestätigen"
  dialog.querySelector("p").textContent = message
  dialog.querySelector('[value="delete"]').hidden = !deleting
  dialog.querySelector('[value="confirm"]').hidden = deleting
  dialog.returnValue = "cancel"
  activeDialog = dialog
  return new Promise(resolve => {
    const dismiss = () => dialog.close("cancel")
    dialog.addEventListener("close", () => {
      document.removeEventListener("turbo:before-cache", dismiss)
      document.removeEventListener("turbo:before-render", dismiss)
      activeDialog = null
      if (opener?.isConnected) opener.focus({ preventScroll: true })
      resolve(dialog.isConnected && dialog.returnValue === (deleting ? "delete" : "confirm"))
    }, { once: true })
    document.addEventListener("turbo:before-cache", dismiss)
    document.addEventListener("turbo:before-render", dismiss)
    showDecisionDialog(dialog)
  })
}

Turbo.config.forms.confirm = (message, form) => {
  const method = form.querySelector('input[name="_method"]')?.value || form.method
  return confirmAction(message, method?.toLowerCase() === "delete")
}
