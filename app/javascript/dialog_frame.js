// Remove the old browsing context so discarding a draft does not trigger beforeunload.
export function replaceDialogFrame(frame, source = null) {
  const replacement = frame.cloneNode(false)
  replacement.removeAttribute('src')
  replacement.removeAttribute('data-frame-ready')
  if (source) replacement.src = source
  frame.replaceWith(replacement)
}
