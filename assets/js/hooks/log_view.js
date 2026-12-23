// log_view/1 with `follow` or `copy`. Loaded when a page has one.

import { copyText } from "../clipboard.js"

const SAY_FOR = 2000

export const LogView = {
  mounted() {
    // The first size, a dialog that opens and a window that changes all come through here.
    this.height = 0
    this.sizes = new ResizeObserver(() => {
      if (!this.height || this.atEnd(this.height)) this.toEnd()
      this.height = this.el.clientHeight
    })
    this.sizes.observe(this.el)
    this.onClick = (event) => event.target.closest?.('[data-part="copy"]') && this.copy()
    this.el.addEventListener("click", this.onClick)
  },

  atEnd(height = this.el.clientHeight) {
    return this.el.scrollHeight - this.el.scrollTop - height < 8
  },

  toEnd() {
    if (this.el.hasAttribute("data-follow")) this.el.scrollTop = this.el.scrollHeight
  },

  beforeUpdate() {
    // Turning `follow` on goes to the end.
    this.wasAtEnd = this.atEnd() || !this.el.hasAttribute("data-follow")
  },

  updated() {
    if (this.wasAtEnd) this.toEnd()
  },

  async copy() {
    const lines = this.el.querySelector('[data-part="lines"]')
    if (await copyText([...lines.children].map(lineText).join("\n"), this.el)) return this.say("copied")
    // Selected lines copy with the keyboard.
    getSelection().selectAllChildren(lines)
    this.say("refused")
  },

  say(word) {
    const label = this.el.querySelector('[data-part="copy"] [role="status"]')
    if (!label) return
    this.word ??= label.textContent
    label.textContent = label.dataset[word]
    clearTimeout(this.timer)
    this.timer = setTimeout(() => { label.textContent = this.word }, SAY_FOR)
  },

  destroyed() {
    this.sizes?.disconnect()
    clearTimeout(this.timer)
    this.el.removeEventListener("click", this.onClick)
  },
}

function lineText(line) {
  const cells = [...line.querySelector(".lui-log-line-row").children].map((cell) =>
    cell.matches("[data-markup]") ? cell.textContent.trim().replace(/\s+/g, " ") : cell.textContent
  )
  const detail = line.querySelector(".lui-log-line-detail")?.textContent.trim()
  return cells.join(" ") + (detail ? `\n${detail}` : "")
}
