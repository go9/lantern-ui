// For what opens in the page and goes away again: call `focusBack(el)` when it opens, and what it
// returns when it is gone. The focus goes back to what opened it, or to the first control near it,
// but only when it fell to the page.
export function focusBack(el) {
  const at = document.activeElement
  const from = at !== document.body && !el.contains(at) ? at : null
  const around = []
  for (let box = el.parentElement; box; box = box.parentElement) around.push(box)
  return () => {
    // A browser takes it out of what is hidden only a frame later.
    if (el.contains(document.activeElement)) document.activeElement.blur()
    if (document.activeElement && document.activeElement !== document.body) return
    from?.isConnected && from.focus()
    if (document.activeElement !== document.body) return
    const near = around.find((box) => box.isConnected && box !== document.body)
    near?.querySelector("a[href], button:not([disabled]), input:not([type=hidden], [disabled]), [tabindex='0']")?.focus()
  }
}

// An address that opens it takes no focus: then nobody has pressed anything yet.
export function focusIn(target) {
  if (globalThis.navigator?.userActivation?.hasBeenActive !== false) target?.focus()
}
