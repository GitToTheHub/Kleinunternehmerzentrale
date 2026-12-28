export function navigateSuggestions(event, results, input) {
  const buttons = [...results.querySelectorAll('.expense-search-result:not(:disabled)')]
  const index = buttons.indexOf(event.target)
  if (!buttons.length || (index < 0 && event.target !== input)) return
  if (event.key === 'ArrowUp' && index < 0) return

  const next = event.key === 'ArrowDown'
    ? buttons[Math.min(index + 1, buttons.length - 1)]
    : buttons[index - 1] || input
  if (!next) return
  event.preventDefault()
  next.focus({ preventScroll: true })
  if (next !== input) next.scrollIntoView({ block: 'nearest', inline: 'nearest' })
}
