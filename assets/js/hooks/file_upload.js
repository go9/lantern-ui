// file_upload/1: takes pasted files, and keeps the files so that one can be tried again.
import { isReachable } from "../layer.js"

// In the list below the area, or in a row of `upload_rows/1`.
const FILE_BUTTON = ":is(li, .lui-tr-upload) button"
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
    this.el.addEventListener("click", (e) => (this.leaving = e.target.closest(FILE_BUTTON)))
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

  beforeUpdate() {
    this.focused = document.activeElement.closest(FILE_BUTTON)
  },

  // A row went away, because its button was pressed or its file is there, and the focus with it.
  updated() {
    const gone = [this.leaving, this.focused].some((button) => button && !button.isConnected)
    if (gone && document.activeElement === document.body) (this.input.hidden ? this.el.querySelector(FILE_BUTTON) || this.el : this.input)?.focus()
    // Only now is a second try a new file.
    if (!this.leaving || this.leaving.isConnected) return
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

// LiveView's uploader for `meta: {uploader: "LanternPut", url, headers}`: the file goes to `url`, not to your server.
export const put = (entries, onViewError) => {
  for (const entry of entries) {
    const { url, headers } = entry.meta
    const request = new XMLHttpRequest()
    onViewError(() => request.abort())
    entry.onCancel?.(() => request.abort()) // LiveView before 1.2.18 has none
    request.upload.onprogress = ({ loaded, total }) => {
      if (entry.isCancelled()) return request.abort()
      // 100 says that the storage has it.
      entry.progress(Math.min(99, Math.floor((loaded / total) * 100)))
    }
    request.onload = () => {
      if (request.status < 300) return entry.progress(100)
      console.error(`LanternPut: the storage refused ${entry.file.name} with status ${request.status}`)
      entry.error("refused")
    }
    request.onerror = () => {
      const { origin } = new URL(url, location.href)
      console.error(`LanternPut: no answer from ${origin}. Is it online, and does it allow PUT from ${location.origin} (CORS)?`)
      entry.error("blocked")
    }
    request.open("PUT", url)
    for (const [name, value] of Object.entries(headers ?? {})) request.setRequestHeader(name, value)
    request.send(entry.file)
  }
}
