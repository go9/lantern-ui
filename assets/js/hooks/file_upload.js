// file_upload/1: takes pasted files, and keeps the files so that one can be tried again.
import { isReachable } from "../layer.js"

const keyOf = (file) => `${file.name}:${file.size}:${file.lastModified}`

// The area that has the focus, else the one in the same form, else the first that takes files.
const pasteTarget = (at) => {
  const areas = [...document.querySelectorAll('[phx-hook="LanternFileUpload"]')].filter(
    (el) => isReachable(el) && el.querySelector('input[type="file"]:enabled')
  )
  return areas.find((el) => el.contains(at)) || areas.find((el) => el.closest("form")?.contains(at)) || areas[0]
}

export const LanternFileUpload = {
  mounted() {
    this.files = new Map()
    const keep = (files) => {
      for (const file of files || []) this.files.set(keyOf(file), file)
    }
    this.el.addEventListener("input", (e) => keep(e.target.files))
    this.el.addEventListener("click", (e) => (this.leaving = e.target.closest("li button")))
    this.onDrop = (e) => {
      if (e.target.closest?.("[phx-drop-target]")?.getAttribute("phx-drop-target") === this.input.id) keep(e.dataTransfer?.files)
    }
    this.onPaste = (e) => {
      const files = [...(e.clipboardData?.files || [])]
      const field = e.target.closest?.("input, textarea, [contenteditable]")
      // A copied table is text and a picture at once: in a text field people want the text.
      const kept = field && (e.clipboardData.types.includes("text/plain") || !this.el.closest("form")?.contains(field))
      if (!files.length || kept || e.defaultPrevented || pasteTarget(e.target) !== this.el) return
      e.preventDefault()
      this.add(files)
    }
    document.addEventListener("drop", this.onDrop, true)
    document.addEventListener("paste", this.onPaste)
  },

  destroyed() {
    document.removeEventListener("drop", this.onDrop, true)
    document.removeEventListener("paste", this.onPaste)
  },

  // The row whose button was pressed went away, and its focus too. Only now is a second try a new file.
  updated() {
    if (!this.leaving || this.leaving.isConnected) return
    if (document.activeElement === document.body) this.input.focus()
    const file = this.files.get(this.leaving.dataset.retry)
    this.leaving = null
    // A copy, because LiveView remembers the file that failed.
    if (file) this.add([new File([file], file.name, { type: file.type, lastModified: file.lastModified })])
  },

  get input() {
    return this.el.querySelector('input[type="file"]')
  },

  // The same as choosing them in the browser's own dialog.
  add(files) {
    const data = new DataTransfer()
    for (const file of files) data.items.add(file)
    this.input.files = data.files
    this.input.dispatchEvent(new Event("input", { bubbles: true }))
  },
}
