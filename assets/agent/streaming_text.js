import { calm, every } from "./parts.js"

const WORD_MS = 55
const WORD = /\s*\S{1,24}/uy // a text without spaces comes in pieces

// Shows the text up to `this.shown` and holds back the rest. The page always has the server's own
// elements: words are cut off at the end and put back before each patch.
export const LanternAgentAnswer = {
  mounted() {
    this.body = this.el.firstElementChild
    this.caret = Object.assign(document.createElement("span"), { className: "lui-agent-answer-caret" })
    this.held = []
    this.read()
    this.shown = this.text.length
    this.paint()
  },
  beforeUpdate() {
    this.release()
  },
  updated() {
    const before = this.text
    const active = this.streaming || this.stop
    this.read()
    if (!active && !this.streaming) this.shown = this.text.length
    let same = 0
    while (same < this.shown && before[same] === this.text[same]) same++
    // A word that changed on the way is not typed again. Another answer is.
    this.shown = same < this.shown / 2 ? same : Math.min(this.shown, this.text.length)
    if (calm()) this.shown = this.text.length
    if (this.shown < this.text.length) this.stop ||= every(WORD_MS, () => this.type())
    else this.halt()
    this.release()
    this.paint()
    if (active && !this.streaming && !this.stop) this.finish()
  },
  read() {
    this.text = this.body.textContent
    this.streaming = this.el.dataset.streaming !== undefined
  },
  type() {
    const waiting = this.text.length - this.shown
    for (let words = 1 + Math.floor(waiting / 100); words > 0; words--) {
      WORD.lastIndex = this.shown
      this.shown = WORD.test(this.text) ? WORD.lastIndex : this.text.length
    }
    this.release()
    if (this.shown >= this.text.length) {
      this.halt()
      if (!this.streaming) this.finish()
    }
    this.paint()
  },
  // Puts back what `paint` held back.
  release() {
    this.caret.remove()
    for (const [node, text] of this.held.splice(0)) {
      if (text === undefined) node.removeAttribute("data-ahead")
      else node.data = text
    }
  },
  paint() {
    this.el.toggleAttribute("data-typing", !!this.stop || this.shown < this.text.length)
    this.last = null
    if (this.shown < this.text.length) this.hold(this.body, this.shown)
    if (!this.streaming && this.shown >= this.text.length) return
    if (!this.last) this.walk(this.body)
    const at = this.last?.parentElement.closest(".lui-agent-citation") ?? this.last
    if (at) at.after(this.caret)
    else this.body.prepend(this.caret)
  },
  // Cuts everything after `left` characters and returns how many are left after `parent`.
  hold(parent, left) {
    for (const node of [...parent.childNodes]) {
      if (node.nodeType === 3) {
        const text = node.data
        if (text.length > left) {
          this.held.push([node, text])
          node.data = text.slice(0, left)
        }
        if (node.data.trim()) this.last = node
        left = Math.max(left - text.length, 0)
      } else if (node.nodeType === 1 && left === 0) {
        this.held.push([node])
        node.setAttribute("data-ahead", "")
      } else {
        left = this.hold(node, left)
      }
    }
    return left
  },
  // The last text on the page, when nothing is held back.
  walk(parent) {
    const texts = document.createTreeWalker(parent, 4)
    while (texts.nextNode()) if (texts.currentNode.data.trim()) this.last = texts.currentNode
  },
  halt() {
    this.stop?.()
    this.stop = null
  },
  finish() {
    this.body.nextElementSibling.textContent = "The answer is ready"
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
      } else if (event.key === "Escape") {
        event.preventDefault()
        event.target.form.reset()
      }
    })
  },
}
