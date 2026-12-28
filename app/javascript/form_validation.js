// Wie im Vereinsmanagement bleibt bei Validierungsfehlern die umgebende Seite erhalten.
// Nur eigenständige Formulare mit vollständiger Fehlerrückgabe austauschen.
document.addEventListener("turbo:before-render", event => {
  const replacements = event.detail.newBody.querySelectorAll("form[data-local-validation]:has([data-unsaved-initial])")
  if (replacements.length !== 1) return
  const replacement = replacements[0]
  const current = [...document.querySelectorAll("form[data-local-validation]")].filter(form =>
    form.method === replacement.method &&
    form.getAttribute("action") === replacement.getAttribute("action") &&
    form.querySelector('input[name="_method"]')?.value === replacement.querySelector('input[name="_method"]')?.value)
  if (current.length !== 1) return

  event.detail.render = () => current[0].replaceWith(document.importNode(replacement, true))
})
