import { glideWidth, onEscape } from "./parts.js"

// The passage stays marked while the focus is in the bar. Without this API it just loses the mark.
const marks = globalThis.CSS?.highlights && new Highlight()
if (marks) CSS.highlights.set("lui-agent-selection", marks)

const SETTLE_MS = 200 // the handles of a phone tell nothing but that the selection changed
const lengthBefore = (root, node, offset) => {
  const range = document.createRange()
  range.setStart(root, 0)
  range.setEnd(node, offset)
  return range.toString().length
}

export const LanternAgentSelection = {
  mounted() {
    this.text = this.el.querySelector(".lui-agent-selection-text")
    this.bar = this.el.querySelector(".lui-agent-selection-bar")
    this.state = this.el.dataset.state
    this.stop = new AbortController()
    const on = (target, type, fn) => target.addEventListener(type, fn, { signal: this.stop.signal })

    on(document, "pointerdown", ({ target }) => {
      this.down = true
      if (!this.bar.contains(target)) this.choose(null)
    })
    on(document, "pointerup", () => {
      this.down = false
      setTimeout(() => this.settle()) // the browser clears an old selection after this event
    })
    on(document, "pointercancel", () => (this.down = false))
    on(document, "selectionchange", () => {
      clearTimeout(this.timer)
      if (!this.down) this.timer = setTimeout(() => this.settle(), SETTLE_MS)
    })
    on(this.text, "keydown", (event) => event.target === this.text && this.key(event))
    on(this.bar, "click", ({ target }) => {
      const action = target.closest("[data-action]")
      const arrow = target.closest(".lui-agent-selection-arrow")
      if (action) this.send(action.dataset.action)
      if (arrow) arrow.setAttribute("aria-expanded", String(this.bar.toggleAttribute("data-more")))
    })
    on(this.bar, "submit", (event) => {
      event.preventDefault()
      const prompt = event.target.elements.prompt.value.trim()
      if (prompt) this.send("prompt", prompt)
    })
    on(this.bar, "input", ({ target }) => {
      const typing = target.value.trim() !== ""
      if (typing === this.bar.hasAttribute("data-typing")) return
      this.bar.style.setProperty("--typing", `${this.bar.offsetWidth}px`) // it keeps its width
      this.bar.toggleAttribute("data-typing", typing)
    })

    const place = () => {
      cancelAnimationFrame(this.frame)
      this.frame = requestAnimationFrame(() => this.place())
    }
    this.sizes = new ResizeObserver(place)
    this.sizes.observe(this.el)
    this.sizes.observe(this.bar)
    this.changes = new MutationObserver(place)
    this.changes.observe(this.text, { childList: true, characterData: true, subtree: true })
    this.show()
  },
  beforeUpdate() {
    this.width = this.bar.offsetWidth
    this.focused = this.bar.contains(document.activeElement)
  },
  updated() {
    const { state } = this.el.dataset
    const changed = state !== this.state
    this.state = state
    if (changed) {
      for (const name of ["data-more", "data-typing"]) this.bar.removeAttribute(name)
      if (state === "idle") this.chosen = null
    }
    this.show()
    if (!changed) return
    glideWidth(this.bar, this.width, 320)
    // The button that was pressed is gone. Stay in the bar, or go back to the text.
    if (this.focused) (this.bar.hasAttribute("data-open") ? (this.bar.querySelector("button") ?? this.bar) : this.text).focus()
  },
  destroyed() {
    this.stop.abort()
    this.release?.()
    clearTimeout(this.timer)
    cancelAnimationFrame(this.frame)
    this.sizes.disconnect()
    this.changes.disconnect()
    this.mark(null)
  },

  // Arrows select a word, and with Shift more words. A screen reader user hears each one.
  key(event) {
    const side = { ArrowRight: "forward", ArrowLeft: "backward" }[event.key]
    if (!side || event.altKey || event.ctrlKey || event.metaKey || this.state !== "idle") return
    event.preventDefault()
    const selection = getSelection()
    if (!this.text.contains(selection.anchorNode)) selection.collapse(this.text, 0)
    if (!event.shiftKey) {
      if (side === "forward" && !selection.isCollapsed) selection.collapseToEnd()
      if (side === "backward") {
        if (!selection.isCollapsed) selection.collapseToStart()
        selection.modify("move", "backward", "word")
      }
    }
    const extend = () => selection.modify("extend", event.shiftKey ? side : "forward", "word")
    extend()
    // Firefox counts the space between two blocks as a word.
    if (!selection.isCollapsed && !selection.toString().trim()) extend()
    this.settle()
  },
  settle() {
    const selection = getSelection()
    if (this.state !== "idle" || !selection.rangeCount || !this.text.contains(selection.focusNode)) return
    const range = selection.getRangeAt(0)
    if (this.text.contains(range.commonAncestorContainer) && range.toString().trim()) this.choose(range)
  },
  // Remembers the passage as words in an element: a patch can replace the nodes of a range.
  choose(range) {
    if (!range) {
      this.chosen = null
      return this.show()
    }
    const node = range.commonAncestorContainer
    const near = (node.nodeType === 1 ? node : node.parentElement).closest("[id]")
    const home = this.text.contains(near) ? near : this.text
    const words = range.toString()
    const start = lengthBefore(home, range.startContainer, range.startOffset) + words.search(/\S/)
    const text = words.trim()
    if (this.chosen?.text === text && this.chosen.start === start && this.chosen.home === home) return
    this.chosen = { home, start, text }
    this.show()
  },
  // The range of the chosen passage in the page as it is now.
  find({ home, start, text }) {
    const all = home.textContent
    if (all.slice(start, start + text.length) !== text) start = all.indexOf(text)
    if (start < 0 || !home.isConnected) return null
    const range = document.createRange()
    const texts = document.createTreeWalker(home, 4)
    let begun = false
    for (let at = 0; texts.nextNode(); at += texts.currentNode.data.length) {
      const node = texts.currentNode
      if (!begun && start < at + node.data.length) {
        range.setStart(node, start - at)
        begun = true
      }
      if (start + text.length <= at + node.data.length) {
        range.setEnd(node, start + text.length - at)
        return range
      }
    }
    return null
  },
  mark(range) {
    if (this.marked) marks?.delete(this.marked)
    if (range) marks?.add(range)
    this.marked = range
  },
  show() {
    const mark = this.text.querySelector(".lui-agent-selected")
    // A mark from the server is the passage, unless the person has just chosen another one.
    const own = this.chosen && !(mark && this.state !== "idle")
    const range = own ? this.find(this.chosen) : null
    this.mark(range)
    this.passage = own ? range : mark
    const open = !!(own || mark)
    this.place()
    if (open && !this.bar.hasAttribute("data-open")) this.bar.offsetWidth // no glide from where it was
    this.bar.toggleAttribute("data-open", open)
    if (!open) this.bar.querySelector("form")?.reset()
    if (!open) this.bar.removeAttribute("data-typing")
    if (!this.chosen || this.state !== "idle") {
      this.release?.()
      this.release = null
    } else
      this.release ||= onEscape(this.bar, () => {
        this.choose(null)
        getSelection().removeAllRanges()
        this.text.focus()
      })
  },
  // Below the last line, in the middle of the passage, and never past the text. The CSS lets the
  // bar be 1rem wider. In a very narrow text it is wider still, and never past the window.
  place() {
    const lines = this.passage?.getClientRects()
    if (!lines?.length) return // the passage is gone, so the bar stays where it is
    const host = this.el.getBoundingClientRect()
    const all = this.passage.getBoundingClientRect()
    const half = this.bar.offsetWidth / 2
    const more = Math.max(half - host.width / 2, 0)
    const [left, right] = more <= 8 ? [host.left - more, host.right + more] : [8, document.documentElement.clientWidth - 8]
    const x = Math.max(Math.min(all.left + all.width / 2, right - half), left + half) - host.left
    const y = lines[lines.length - 1].bottom - host.top + 8
    this.bar.style.transform = `translate3d(${Math.round(x)}px, ${Math.round(y)}px, 0) translateX(-50%)`
  },
  send(action, prompt) {
    const mark = this.passage?.nodeType === 1 && this.passage
    let { home, start, text } = this.chosen ?? {}
    if (mark) {
      const near = mark.parentElement.closest("[id]")
      home = this.text.contains(near) ? near : this.text
      start = lengthBefore(home, mark, 0)
      text = mark.dataset.text
    } else if (this.marked) {
      start = lengthBefore(home, this.marked.startContainer, this.marked.startOffset)
    }
    const payload = { action, text, in: home.id || null, before: home.textContent.slice(0, start), prompt }
    const done = () => {
      if (this.state !== "idle") return
      const focused = this.bar.contains(document.activeElement)
      this.choose(null)
      if (focused) this.text.focus()
    }
    const { event, target } = this.el.dataset
    if (target) this.pushEventTo(target, event, payload, done)
    else this.pushEvent(event, payload, done)
  },
}
