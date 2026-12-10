// An explicit zero includes native controls in Safari's regular Tab navigation.
// The browser still handles order, radio groups, disabled fields and modal dialogs.
// Rich-text editors manage their own editable DOM and keyboard behavior.
const controls = ":is(a[href], button, input:not([type=hidden]), select, textarea, details > summary:first-of-type):not([tabindex], [contenteditable] *)"
const managedLinks = new WeakSet()

function includeControl(element) {
  element.tabIndex = 0
  if (element instanceof HTMLAnchorElement) managedLinks.add(element)
}

function includeControls(root) {
  if (root.matches(controls)) includeControl(root)
  root.querySelectorAll(controls).forEach(includeControl)
}

// Turbo, inline forms and pickers can add controls after the page has loaded.
new MutationObserver(records => {
  for (const record of records) {
    if (record.type === "attributes") {
      const link = record.target
      if (link.matches(controls)) includeControl(link)
      else if (!link.hasAttribute("href") && managedLinks.delete(link) && link.tabIndex === 0) {
        link.removeAttribute("tabindex")
      }
    } else {
      for (const node of record.addedNodes) {
        if (node instanceof HTMLElement && node.isConnected) includeControls(node)
      }
    }
  }
}).observe(document.documentElement, { childList: true, subtree: true, attributes: true, attributeFilter: ["href"] })

includeControls(document.documentElement)
