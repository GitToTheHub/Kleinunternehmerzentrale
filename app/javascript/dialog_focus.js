// Native dialogs restore focus to the opener. Keep the input method available
// to CSS as Safari can also match :focus-visible after a pointer dismissal.
function rememberInput(event) {
  const pointer = event.type === "pointerdown"
  let page = document
  while (page) {
    page.documentElement.toggleAttribute("data-pointer-input", pointer)
    // Input inside an embedded dialog also determines focus when it closes.
    page = page.defaultView.frameElement?.closest("dialog[open]")?.ownerDocument
  }
}

document.addEventListener("pointerdown", rememberInput, true)
document.addEventListener("keydown", rememberInput, true)

export function showDecisionDialog(dialog) {
  const initial = document.documentElement.hasAttribute("data-pointer-input") ? dialog.querySelector('h2[tabindex="-1"]') || dialog : dialog.querySelector("[data-dialog-safe-action]")
  initial.autofocus = true
  try {
    dialog.showModal()
  } finally {
    initial.autofocus = false
  }
}
