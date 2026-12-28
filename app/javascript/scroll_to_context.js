// Keep the next useful action visible after a dynamic form entry disappears.
export function scrollToContext(element, { onlyIfNeeded = false, scrollTarget = element, startTarget = scrollTarget, behavior, alignment = 'start', focus: setFocus = true, gap = 12 } = {}) {
  if (!element) return
  if (setFocus) {
    const focus = element.matches('button, input, select, textarea, a[href]')
      ? element : element.querySelector('input:not([type="hidden"]):not(:disabled), button:not(:disabled), h2, h3') || element
    if (!focus.matches('button, input, select, textarea, a[href]')) focus.setAttribute('tabindex', '-1')
    focus.focus({ preventScroll: true })
  }
  return requestAnimationFrame(() => {
    if (!element.isConnected) return
    const header = document.querySelector('.site-header')?.getBoundingClientRect().bottom || 0
    const message = document.querySelector('.flash-message-slot')?.getBoundingClientRect().bottom || 0
    const scrollPane = scrollTarget.closest('dialog[open], [popover]:popover-open')
    const pane = scrollPane?.getBoundingClientRect()
    const visibleTop = pane ? pane.top : Math.max(0, header, message)
    const actions = scrollPane?.querySelector('.invoice-actions, .popup-actions, .customer-update-dialog__actions') || scrollTarget.closest('form')?.querySelector('.invoice-form__actions')
    const footer = actions && getComputedStyle(actions).position === 'sticky' ? actions.getBoundingClientRect().top : window.innerHeight
    const visibleBottom = Math.min(pane?.bottom ?? window.innerHeight, footer, window.innerHeight)
    const bounds = scrollTarget.getBoundingClientRect()
    const top = Math.min(bounds.top, startTarget.getBoundingClientRect().top)
    const paddedTop = visibleTop + gap
    const bottom = visibleBottom - gap
    if (onlyIfNeeded && top >= paddedTop && bounds.bottom <= bottom) return
    const scrollBehavior = behavior || (matchMedia('(prefers-reduced-motion: reduce)').matches ? 'instant' : 'smooth')
    const oversized = bounds.bottom - top > bottom - paddedTop
    let offset = top - paddedTop
    if (alignment === 'center' && !oversized) {
      const centered = (top + bounds.bottom - (pane?.top || 0) - visibleBottom) / 2
      offset = Math.min(offset, Math.max(bounds.bottom - bottom, centered))
    } else if (alignment === 'nearest' && !oversized && top >= paddedTop) {
      offset = bounds.bottom - bottom
    }
    const scrollTop = scrollPane ? scrollPane.scrollTop : window.scrollY
    const scrollContainer = scrollPane || window
    scrollContainer.scrollTo({ top: Math.max(0, scrollTop + offset), behavior: scrollBehavior })
  })
}
