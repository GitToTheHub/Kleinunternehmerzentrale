// Native modal dialogs make the page inert, but browsers can still scroll its
// document or chain scrolling out of an iframe. Keep the document in place.
function activeModal() { return [...document.querySelectorAll('dialog:modal')].at(-1) }
function update() { document.documentElement.classList.toggle('modal-open', Boolean(activeModal())) }

new MutationObserver(update).observe(document.documentElement, { subtree: true, childList: true, attributes: true, attributeFilter: ['open'] })
document.addEventListener('turbo:load', update)
document.addEventListener('turbo:before-cache', () => {
  document.querySelectorAll('dialog:modal').forEach(dialog => dialog.close())
  update()
})
for (const type of ['wheel', 'touchmove']) {
  document.addEventListener(type, event => {
    const modal = activeModal()
    if (modal && !modal.contains(event.target)) event.preventDefault()
  }, { capture: true, passive: false })
}
update()
