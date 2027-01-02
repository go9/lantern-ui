import { calm, every, onEscape, write } from "./parts.js"

const WORD_MS = 55
const WORD = /\s*\S{1,24}/uy // a text without spaces comes in pieces
const WHOLE = "[phx-hook]"

// What the server says in a text node of which the page may show only the first part.
const full = new WeakMap()

// Shows the text up to `this.shown` and holds back the rest. The elements stay the server's own, and
// what is on the page stays there, so a selection or an opened part survives while the answer grows.
export const LanternAgentAnswer = {
  mounted() {
    this.body = this.el.firstElementChild
    this.caret = Object.assign(document.createElement("span"), { className: "lui-agent-answer-caret" })
    this.seen = new WeakMap() // elements, and text nodes with how much of them
    // LiveView has taken the focus away before it calls `beforeUpdate`.
    this.el.addEventListener("focusin", ({ target }) => (this.asked = target.closest(".lui-agent-answer-next")))
    this.read()
    this.shown = this.text.length
    this.paint()
  },
  beforeUpdate() {
    this.caret.remove()
  },
  updated() {
    // A follow-up that was used is often taken away, and the focus with it. Then the transcript gets it.
    if (this.asked && !this.asked.isConnected) {
      this.asked = null
      if (document.activeElement === document.body) this.el.closest('[tabindex="0"]')?.focus({ preventScroll: true })
    }
    const before = this.text
    const active = this.streaming || this.stop
    this.read()
    if (this.streaming && !active) this.back = this.el.contains(document.activeElement) && document.activeElement
    if (!active && !this.streaming) this.shown = this.text.length
    let same = 0
    while (same < this.shown && before[same] === this.text[same]) same++
    // A word that changed on the way is not typed again. Another answer is.
    if (Math.max(same, this.kept) < this.shown / 2) {
      this.shown = 0
      this.seen = new WeakMap()
    }
    this.shown = Math.min(this.shown, this.text.length)
    if (calm()) this.shown = this.text.length
    if (this.shown < this.text.length) this.stop ||= every(WORD_MS, () => this.type())
    else this.halt()
    this.paint()
    if (active && !this.streaming && !this.stop) this.finish()
  },
  read() {
    this.text = ""
    this.kept = 0 // characters that a patch left on the page
    const texts = document.createTreeWalker(this.body, 5, (node) =>
      node.nodeType === 3 ? 1 : node.matches(WHOLE) ? 2 : 3)
    while (texts.nextNode()) {
      if (!full.has(texts.currentNode)) this.watch(texts.currentNode)
      this.text += full.get(texts.currentNode)
      this.kept += this.seen.get(texts.currentNode) ?? 0
    }
    for (const el of this.body.querySelectorAll("details")) this.js().ignoreAttributes(el, "open")
    this.streaming = this.el.dataset.streaming !== undefined
  },
  // LiveView reads and writes `nodeValue`, and a plain write throws away a selection in the node.
  watch(node) {
    full.set(node, node.data)
    Object.defineProperty(node, "nodeValue", {
      get: () => full.get(node),
      set: (text) => {
        full.set(node, text)
        this.seen.set(node, write(node, text))
      },
    })
  },
  type() {
    const waiting = this.text.length - this.shown
    for (let words = 1 + Math.floor(waiting / 100); words > 0; words--) {
      WORD.lastIndex = this.shown
      this.shown = WORD.test(this.text) ? WORD.lastIndex : this.text.length
    }
    const done = this.shown >= this.text.length
    if (done) this.halt()
    this.paint()
    if (done && !this.streaming) this.finish()
  },
  paint() {
    const all = this.shown >= this.text.length
    this.el.toggleAttribute("data-typing", !!this.stop || !all)
    this.last = null
    this.show(this.body, all ? Infinity : this.shown)
    if (all) this.reach()
    if (all && !this.streaming) return this.caret.remove()
    const at = this.last?.parentElement.closest(".lui-agent-citation") ?? this.last
    if (!at) this.body.prepend(this.caret)
    else if (at.nextSibling !== this.caret) at.after(this.caret)
  },
  // Wide code and tables scroll sideways. Safari gives them no place in the order of the Tab key.
  reach() {
    for (const el of this.body.querySelectorAll(":is(pre, table):not([class], [tabindex])")) {
      if (el.scrollWidth <= el.clientWidth) continue
      this.js().ignoreAttributes(el, "tabindex")
      el.tabIndex = 0
    }
  },
  // Shows the first `left` characters, and what was there already, and returns how many are left after `parent`.
  show(parent, left) {
    for (const node of parent.childNodes) {
      if (node.nodeType === 3) {
        const text = full.get(node)
        const end = Math.min(Math.max(left, this.seen.get(node) ?? 0), text.length)
        this.seen.set(node, end)
        write(node, text.slice(0, end))
        if (left && node.data.trim()) this.last = node
        left = Math.max(left - text.length, 0)
      } else if (node.nodeType === 1) {
        if (left) this.seen.set(node, 1)
        node.toggleAttribute("data-ahead", !this.seen.has(node))
        if (this.seen.has(node) && !node.matches(WHOLE)) left = this.show(node, left)
      }
    }
    return left
  },
  halt() {
    this.stop?.()
    this.stop = null
  },
  finish() {
    const status = this.body.nextElementSibling
    status.textContent = status.dataset.ready
    // "Answer again" was hidden while the answer came, and lost the focus.
    if (this.back && document.activeElement === document.body) this.back.focus({ preventScroll: true })
    this.back = null
  },
  destroyed() {
    this.halt()
  },
}

// Swaps the message for a field and back. The server hears only the text that is sent.
export const LanternAgentSent = {
  mounted() {
    const field = () => this.el.querySelector("textarea")
    const close = () => {
      const focused = this.el.querySelector("form").contains(document.activeElement)
      this.el.removeAttribute("data-editing")
      if (focused) this.el.querySelector("[data-edit]").focus()
    }
    this.el.addEventListener("click", ({ target }) => {
      if (!target.closest("[data-edit]")) return
      const text = this.el.firstElementChild.textContent
      // A text the server did not take is still there.
      if (this.from !== text) field().value = this.from = text
      this.el.setAttribute("data-editing", "")
      field().focus()
      field().setSelectionRange(text.length, text.length)
    })
    this.el.addEventListener("submit", close)
    this.el.addEventListener("focusin", ({ target: { form } }) => {
      if (form) this.release ||= onEscape(form, () => form.reset())
    })
    this.el.addEventListener("focusout", () => this.destroyed())
    this.el.addEventListener("reset", (event) => {
      event.preventDefault()
      field().value = this.from
      close()
    })
    this.el.addEventListener("keydown", (event) => {
      if (event.target !== field() || event.isComposing) return
      if (event.key === "Enter" && !event.shiftKey) {
        event.preventDefault()
        event.target.form.requestSubmit()
      }
    })
  },
  destroyed() {
    this.release?.()
    this.release = null
  },
}
