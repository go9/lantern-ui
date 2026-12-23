// The clipboard refuses without HTTPS, in some frames, and when people said no. Copying a
// selection still works then. The textarea stays inside the button, for a dialog that traps focus.
export async function copyText(text, root) {
  try {
    await navigator.clipboard.writeText(text)
    return true
  } catch (_) {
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
