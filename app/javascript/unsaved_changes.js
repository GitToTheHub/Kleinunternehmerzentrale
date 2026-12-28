const baselines = new WeakMap()
const edited = new WeakSet()
let nativeSubmission
const confirmDiscard = () => window.confirm("Ungespeicherte Änderungen verwerfen?")

function trackedForms() {
  return new Set([...document.querySelectorAll("[data-track-unsaved]")].map(marker => marker.closest("form")).filter(Boolean))
}

function snapshot(form) {
  const ignored = new Set(["authenticity_token", "_method", "utf8"])
  for (const field of form.querySelectorAll("[data-unsaved-form-ignore]")) ignored.add(field.name)

  const entries = []
  for (const [name, value] of new FormData(form)) {
    if (ignored.has(name)) continue
    if (value instanceof File) {
      if (value.name) entries.push([name, value.name, value.size, value.type, value.lastModified])
    } else {
      entries.push([name, value])
    }
  }
  for (const input of form.querySelectorAll("[data-unsaved-date-input]:invalid")) {
    if (input.value) entries.push([input.id, input.value])
  }
  return JSON.stringify(entries)
}

function remember(form) {
  if (!baselines.has(form) && form.querySelector("[data-unsaved-initial]")) form.dataset.unsavedInitial = "true"
  baselines.set(form, snapshot(form))
}

function formHasUnsavedChanges(form) {
  if (!baselines.has(form)) remember(form)
  return form.hasAttribute("data-unsaved-initial") || (edited.has(form) && snapshot(form) !== baselines.get(form))
}

function hasUnsavedChanges(except) {
  return [...trackedForms()].some(form => form !== except && formHasUnsavedChanges(form))
}

function popupHasChanges(root) {
  const hasChanges = [...trackedForms()].some(form => root.contains(form) && formHasUnsavedChanges(form))
  return hasChanges || [...root.querySelectorAll("iframe")].some(frame =>
    frame.contentDocument?.dispatchEvent(new Event("app-popup:check-unsaved", { cancelable: true })) === false)
}

function discardPopupChanges(root) {
  for (const form of trackedForms()) {
    if (root.contains(form)) discard(form)
  }
  for (const frame of root.querySelectorAll("iframe")) {
    frame.contentDocument?.dispatchEvent(new Event("app-popup:discard-unsaved"))
  }
}

export function confirmPopupDiscard(root = document) {
  if (popupHasChanges(root) && !confirmDiscard()) return false

  discardPopupChanges(root)
  return true
}

document.addEventListener("app-popup:check-unsaved", event => {
  if (popupHasChanges(document)) event.preventDefault()
})
document.addEventListener("app-popup:discard-unsaved", () => discardPopupChanges(document))

let escapeHeld = false
let afterEscape

window.addEventListener("keydown", event => {
  if (event.key === "Escape") escapeHeld = true
}, true)
window.addEventListener("keyup", event => {
  if (event.key !== "Escape") return
  escapeHeld = false
  if (afterEscape) setTimeout(afterEscape, 0)
  afterEscape = undefined
}, true)

export function afterPopupEscape(action) {
  if (escapeHeld) afterEscape ??= action
  else setTimeout(action, 0)
}

function guardPopupDismissal(event, dialog) {
  if (!event.defaultPrevented && dialog && !confirmPopupDiscard(dialog)) {
    event.preventDefault()
    event.stopImmediatePropagation()
  }
}

document.addEventListener("cancel", event => {
  const dialog = event.target
  if (event.defaultPrevented || !dialog.matches("dialog[open]") || !popupHasChanges(dialog)) return

  event.preventDefault()
  event.stopImmediatePropagation()
  afterPopupEscape(() => {
    if (dialog.open && confirmPopupDiscard(dialog)) dialog.close()
  })
}, true)
document.addEventListener("click", event => {
  if (event.button !== 0 || event.metaKey || event.ctrlKey || event.shiftKey || event.altKey) return
  const button = event.target.closest("[data-discard-popup]")
  guardPopupDismissal(event, button?.closest("dialog[open]"))
}, true)

function discard(form) {
  if (!form) return
  if (!baselines.has(form) && trackedForms().has(form)) remember(form)
  edited.delete(form)
  form.removeAttribute("data-unsaved-initial")
}

function rememberForms() {
  for (const form of trackedForms()) {
    if (!edited.has(form)) remember(form)
  }
}

function containingForm(element) {
  return element.form || element.closest("form")
}

function rememberBeforeEditing(event) {
  const form = containingForm(event.target)
  // The calendar can return focus to its trigger after changing the date.
  if (event.type === "focusin" && baselines.has(form)) return
  if (form && !edited.has(form) && trackedForms().has(form)) remember(form)
}

function recordEdit(event) {
  const form = containingForm(event.target)
  if (form && baselines.has(form)) edited.add(form)
}

for (const event of ["turbo:load", "turbo:frame-load", "DOMContentLoaded"]) {
  document.addEventListener(event, rememberForms)
}
document.addEventListener("turbo:before-stream-render", event => {
  const render = event.detail.render
  event.detail.render = async stream => {
    await render(stream)
    rememberForms()
  }
})
for (const event of ["pointerdown", "focusin", "keydown"]) {
  document.addEventListener(event, rememberBeforeEditing, true)
}
for (const event of ["input", "change", "trix-change"]) {
  document.addEventListener(event, recordEdit)
}
document.addEventListener("reset", event => {
  const form = event.target
  if (baselines.has(form)) setTimeout(() => discard(form), 0)
}, true)

function confirmLeaving(event) {
  if (!event.defaultPrevented && hasUnsavedChanges() && !confirmDiscard()) {
    event.preventDefault()
  }
}

document.addEventListener("turbo:before-visit", event => {
  const url = new URL(event.detail.url, location.href)
  if (url.origin === location.origin && url.pathname === location.pathname && url.search === location.search && url.hash) return
  confirmLeaving(event)
})

document.addEventListener("app-navigation:before-back", confirmLeaving)
window.navigation?.addEventListener("navigate", event => {
  if (event.navigationType === "traverse" && event.destination.sameDocument && event.cancelable) confirmLeaving(event)
})

document.addEventListener("submit", event => {
  const form = event.target
  if (form.method === "dialog") return
  const frame = event.submitter?.dataset.turboFrame || form.dataset.turboFrame || form.closest("turbo-frame")?.id
  const replacesPage = (!frame || frame === "_top") && !form.hasAttribute("data-turbo-stream")
  const otherChanges = replacesPage && hasUnsavedChanges(form)
  if (otherChanges && !confirmDiscard()) {
    event.preventDefault()
    event.stopImmediatePropagation()
    return
  }

  // A native submission leaves the document. Turbo cancels the submit event
  // and reports its result separately, including unsuccessful responses.
  queueMicrotask(() => {
    if (event.defaultPrevented) return
    const submission = { form, otherChanges }
    nativeSubmission = submission
    setTimeout(() => {
      if (nativeSubmission === submission) nativeSubmission = null
    }, 1000)
  })
}, true)

document.addEventListener("turbo:before-fetch-response", event => {
  const form = event.target
  const response = event.detail.fetchResponse
  // Turbo can start a visit for the redirect before it reports submit-end.
  if (form instanceof HTMLFormElement && form.method !== "get" &&
      response.succeeded && response.redirected && trackedForms().has(form)) {
    discard(form)
    remember(form)
  }
})

document.addEventListener("turbo:submit-end", event => {
  if (!event.detail.success) return
  discard(event.target)
  if (event.target.isConnected && trackedForms().has(event.target)) remember(event.target)
})

window.addEventListener("beforeunload", event => {
  if (nativeSubmission?.otherChanges || !hasUnsavedChanges(nativeSubmission?.form)) return
  event.preventDefault()
  event.returnValue = ""
})
