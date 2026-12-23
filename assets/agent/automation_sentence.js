import { claimEscape, leaveLayer, reopenLayers, topLayer } from "../js/layer.js"
import { moveMark } from "./parts.js"

const TAG = /\{([^{}]*)\}/g
const BUTTON = ".lui-agent-btn:not([hidden])"
const SHOWN = 5 // options under the sentence

// Whether an option may start after the text `before`.
const fits = (before, typed, after) => {
  if (!after) return typed.length >= 3 || !/[\p{L}\p{N}]/u.test(typed[0])
  const text = before.toLowerCase().trimEnd()
  const start = text.length - after.length
  if (!/\s$/.test(before) || !text.endsWith(after.toLowerCase())) return false
  return !/\p{L}/u.test(after[0]) || !/\p{L}/u.test(text[start - 1] ?? "")
}

// The longest phrase at the end of `text` that one of `options` begins with. `context` is what
// stands before `text`.
const suggest = (context, text, options) => {
  for (let start = 0; start < text.length; start++) {
    if ((start && text[start - 1] !== " ") || text[start] === " ") continue
    const typed = text.slice(start)
    const before = context + text.slice(0, start)
    const found = options.filter(
      (o) => o.label.toLowerCase().startsWith(typed.toLowerCase()) && fits(before, typed, o.after),
    )
    if (found.length) return { start, typed, options: found.slice(0, SHOWN) }
  }
}

/* The server draws the tags. This hook owns the text after the last one, the editor.
 *
 * base     the sentence up to the text that is still only here
 * skip     how much of the editor's text is in `base`: words that will be a tag in a moment
 * saved    the sentence as the server and the editor last agreed on it
 * waiting  how many edits the server has not answered
 * away     whether the connection is gone; what is here stays until it is back
 */
export const LanternAgentAutomationSentence = {
  mounted() {
    const el = this.el
    const on = (target, type, fn) => target.addEventListener(type, fn)
    this.editor = el.querySelector(".lui-agent-sentence-editor")
    this.ghost = el.querySelector(".lui-agent-sentence-ghost")
    this.list = el.querySelector("[role=listbox]")
    this.waiting = 0
    // A person may be writing before the page is connected.
    const early = document.activeElement === this.editor && this.text()
    this.take(this.drawn())
    if (early) {
      this.write(early)
      this.caret(early.length)
    }

    on(this.editor, "input", (e) => e.isComposing || this.typed())
    on(this.editor, "compositionstart", () => (this.composing = true))
    on(this.editor, "compositionend", () => {
      this.composing = false
      this.typed()
    })
    on(this.editor, "keydown", (e) => this.key(e))
    on(this.editor, "focus", () => {
      // As in a text field: the Tab key goes to the end of it, a click to where it was.
      if (!this.editor.matches(":active")) this.caret(this.text().length)
      this.show()
    })
    on(this.editor, "blur", () => {
      this.flush()
      this.show()
    })
    // The focus stays in the sentence.
    on(this.list, "mousedown", (e) => e.preventDefault())
    on(this.list, "pointermove", (e) => {
      const row = e.target.closest("[role=option]")
      if (row && row !== this.current()?.row) this.point(row)
    })
    on(this.list, "click", (e) => {
      const row = e.target.closest("[role=option]")
      if (row) this.accept(row)
      this.editor.focus()
    })
    on(el, "click", (e) => {
      const item = e.target.closest("[data-tag]")
      if (e.target.closest(".lui-agent-btn")) this.toggle(true)
      if (item) this.change(Number(item.dataset.tag), item.dataset.to)
      if (e.target.matches(".lui-agent-sentence-line")) this.caret(this.text().length)
    })
    on(el, "change", (e) => this.toggle(e.target.checked))
    this.moved = () => document.activeElement === this.editor && this.show()
    on(document, "selectionchange", this.moved)
    // Before a dialog around the sentence hears it.
    this.escape = (e) => {
      if (e.key !== "Escape" || e.isComposing || e.defaultPrevented || topLayer() !== this.list) return
      e.preventDefault()
      this.closed = true
      this.show()
    }
    window.addEventListener("keydown", this.escape, true)
    // In a closed dialog or tab the rows have no size yet.
    this.sizes = new ResizeObserver(() => this.mark())
    this.sizes.observe(this.list)
    this.flush()
    this.show()
  },
  beforeUpdate() {
    this.held = this.el.contains(document.activeElement) && document.activeElement
  },
  updated() {
    if (!this.away) this.follow()
    reopenLayers(this.el)
    const { held } = this
    if (held && (!held.isConnected || held.disabled || held.closest("[hidden]"))) {
      const foot = held.matches(".lui-agent-btn, [type=checkbox]") && this.el.querySelector(`${BUTTON}:enabled, :not([hidden]) > * > * > [type=checkbox]`)
      ;(foot || this.changed() || this.editor).focus()
    }
    // Its tag was moved.
    else if (held && document.activeElement === document.body) held.focus()
    this.show()
  },
  disconnected() {
    this.away = true
  },
  // The page of the server may have started again, without the last edits or without any.
  reconnected() {
    this.away = false
    this.waiting = 0
    if (this.edited && this.value() !== this.el.dataset.value) this.send()
    else this.take(this.drawn())
    this.show()
  },
  destroyed() {
    clearTimeout(this.timer)
    document.removeEventListener("selectionchange", this.moved)
    window.removeEventListener("keydown", this.escape, true)
    this.sizes?.disconnect()
    leaveLayer(this.list)
  },

  text() {
    return this.editor.textContent
  },
  // The sentence as it is here.
  value() {
    return this.base + this.text().slice(this.skip).replace(/[{}]/g, "")
  },
  // The sentence as the server drew it: up to the last tag, and after it.
  drawn() {
    const value = this.el.dataset.value ?? ""
    const tail = this.editor.dataset.tail ?? ""
    return { head: value.slice(0, value.length - tail.length), tail }
  },
  // A sentence with the words of its tags.
  words(sentence) {
    return sentence.replace(TAG, (tag, value) => {
      const row = [...this.list.children].find((el) => el.dataset.value === value)
      return row ? this.label(row) : tag
    })
  },
  take({ head, tail }) {
    this.base = head
    this.skip = 0
    this.write(tail)
    this.saved = this.value()
  },
  // After the server has drawn: the editor shows what comes after that. An edit stays.
  follow() {
    if (this.composing) return
    const drawn = this.drawn()
    const value = this.value()
    if (!this.waiting && value === this.saved) return this.take(drawn)
    if (value.startsWith(drawn.head)) {
      const words = this.words(this.base.slice(drawn.head.length))
      const text = words + this.text().slice(this.skip)
      this.skip = words.length
      this.write(text)
    } else if (!this.waiting) {
      const text = this.text().slice(this.skip)
      this.take(drawn)
      this.write(text)
    }
  },
  // Replaces the text and keeps the caret where it was, counted from the end.
  write(text) {
    if (text === this.text()) return
    const fromEnd = this.text().length - this.at()
    this.editor.textContent = text
    if (document.activeElement === this.editor) this.caret(Math.max(text.length - fromEnd, 0))
  },
  // Where the caret is in the text.
  at() {
    const selection = getSelection()
    if (document.activeElement !== this.editor || !selection.rangeCount) return this.text().length
    const range = document.createRange()
    const { startContainer, startOffset } = selection.getRangeAt(0)
    range.setStart(this.editor, 0)
    range.setEnd(startContainer, startOffset)
    return range.toString().length
  },
  caret(at) {
    this.editor.focus()
    getSelection().collapse(this.editor.firstChild ?? this.editor, this.editor.firstChild ? at : 0)
  },

  typed() {
    let text = this.text().replace(/\s/g, " ")
    // A sign takes the place of the space after a tag.
    if (this.base.endsWith("}")) text = text.slice(0, this.skip) + text.slice(this.skip).replace(/^ (?=[,.;:!?])/, "")
    if (text !== this.editor.textContent || !text) this.write(text)
    if (!text) this.editor.replaceChildren() // Some browsers leave a line break.
    this.closed = false
    this.chosen = null
    clearTimeout(this.timer)
    this.timer = setTimeout(() => this.flush(), 300)
    this.show()
  },
  flush() {
    if (this.value() !== this.saved) this.send()
  },
  push(...event) {
    const target = this.el.getAttribute("phx-target")
    return target ? this.pushEventTo(target, ...event) : this.pushEvent(...event)
  },
  toggle(enabled) {
    this.push(this.el.dataset.onToggle, { enabled })
  },
  send(done = () => {}) {
    clearTimeout(this.timer)
    this.saved = this.value()
    this.edited = true
    this.waiting++
    this.push(this.el.dataset.onChange, { value: this.saved }, () => {
      this.waiting = Math.max(this.waiting - 1, 0)
      this.follow()
      done()
      this.show()
    })
  },

  accept(row) {
    const { start } = this.found
    this.base += `${this.text().slice(this.skip).slice(0, start)}{${row.dataset.value}}`
    // The words are there at once. The server turns them into a tag.
    const words = this.text().slice(0, this.skip + start) + this.label(row)
    this.skip = words.length
    this.editor.textContent = `${words} `
    if (document.activeElement === this.editor) this.caret(words.length + 1)
    this.chosen = null
    this.send()
    this.show()
  },
  // Another option for tag number `n`, or none.
  change(n, to) {
    let i = 0
    let cut
    this.base = this.base.replace(TAG, (tag, _value, at) => {
      if (i++ !== n) return tag
      if (to === undefined) cut = at
      return to === undefined ? "" : `{${to}}`
    })
    if (cut !== undefined) {
      const rest = this.base.slice(cut) + this.text().slice(this.skip)
      const before = this.base.slice(0, cut)
      if (before.endsWith(" ") && rest.startsWith(" ")) this.base = before.slice(0, -1) + this.base.slice(cut)
    }
    this.next = cut === undefined && n
    this.send(() => {
      // The tag is not new: only its words move.
      for (const move of this.changed()?.getAnimations?.({ subtree: true }) ?? []) if (move.animationName !== "lui-agent-words") move.finish()
      this.next = false
    })
  },
  // The tag that was just given another option.
  changed() {
    return this.next !== false && this.el.querySelector(`.lui-dropdown:has([data-tag="${this.next}"]) .lui-agent-sentence-tag`)
  },
  key(e) {
    if (e.isComposing) return
    const { key } = e
    const step = { ArrowDown: 1, ArrowUp: -1 }[key]
    const { options = [] } = this.found ?? {}
    const done = () => e.preventDefault()
    if (step && options.length > 1) {
      done()
      const i = options.indexOf(this.current()) + step
      this.chosen = options.at(i % options.length)
      this.show()
    } else if (this.found && !e.shiftKey && (key === "Tab" || key === "ArrowRight" || (key === "Enter" && options.length > 1))) {
      done()
      this.accept(this.current().row)
    } else if (key === "Enter") {
      done()
      this.flush()
      this.el.querySelector(BUTTON)?.click()
    } else if (key === "Backspace" && getSelection().isCollapsed && this.at() <= this.skip) {
      if (this.skip) return done() // Those words are a tag any moment now.
      if (this.at() || !this.base) return
      done()
      this.base = this.base.replace(/\{[^{}]*\}$/, "")
      this.send()
    }
  },

  label: (row) => row.children[1].textContent,
  current() {
    return this.found?.options.find((o) => o.row === this.chosen?.row) ?? this.found?.options[0]
  },
  mark() {
    moveMark(this.list.firstElementChild, this.current()?.row)
  },
  point(row) {
    this.chosen = { row }
    this.show()
  },
  // Draws the options, the words that Tab would add, and the hint.
  show() {
    const { el, editor, list } = this
    const text = this.text()
    const focused = document.activeElement === editor
    const live = focused ? getSelection().isCollapsed && this.at() === text.length : "writing" in el.dataset
    const rows = [...list.querySelectorAll("[role=option]")]
    const all = rows.map((row) => ({ row, label: this.label(row), after: row.dataset.after }))
    this.found = live && !this.closed ? suggest(this.words(this.base), text.slice(this.skip), all) : undefined
    const { typed = "", options = [] } = this.found ?? {}
    const current = this.current()
    this.ghost.textContent = current?.label.slice(typed.length) ?? ""
    for (const { row, label } of all) {
      const shown = options.some((o) => o.row === row)
      row.hidden = !shown
      row.setAttribute("aria-selected", row === current?.row)
      if (!shown) continue
      const [mark] = row.children[1].children
      mark.textContent = label.slice(0, typed.length)
      mark.nextSibling.data = label.slice(typed.length)
    }
    list.hidden = !options.length
    const open = focused && !list.hidden
    if (open !== this.open) open ? claimEscape(list) : leaveLayer(list)
    this.open = open
    list.toggleAttribute("data-one", options.length === 1)
    this.mark()
    el.toggleAttribute("data-found", !!current)
    editor.setAttribute("aria-expanded", !!current)
    if (current) editor.setAttribute("aria-activedescendant", current.row.id)
    else editor.removeAttribute("aria-activedescendant")
  },
}
