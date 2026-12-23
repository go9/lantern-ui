// The clipboard refuses without HTTPS, in some frames, and when people said no. Copying a
// selection still works then. The textarea stays inside the button, for a dialog that traps focus.
// `text` can be a promise. Safari allows a copy only within the press itself, so it gets the promise.
export async function copyText(text, root) {
  try {
    if (text?.then && globalThis.ClipboardItem) {
      const blob = text.then((value) => new Blob([value ?? Promise.reject()], { type: "text/plain" }))
      await navigator.clipboard.write([new ClipboardItem({ "text/plain": blob })])
    } else await navigator.clipboard.writeText(await text)
    return true
  } catch (_) {
    text = await text
    if (text == null) return false
    const focused = document.activeElement
    const area = document.createElement("textarea")
    area.value = text
    area.className = "lui-sr-only"
    area.readOnly = true
    root.append(area)
    area.focus()
    area.select()
    const copied = document.execCommand?.("copy") === true
    area.remove()
    focused?.focus({ preventScroll: true })
    return copied
  }
}
