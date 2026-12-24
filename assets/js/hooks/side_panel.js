// side_panel/1 with `on_close`: the focus goes in when it opens and back when it closes, and Escape
// closes it.

import { keyIsFree } from "../layer.js"

export const LanternSidePanel = {
  mounted() {
    this.open = !this.el.hidden
    this.remember()
    // Before a menu closes on the same Escape, because then nothing says that it was the menu's. And
    // run after all others had it: a tooltip stops the event on its way, something else may use it.
    this.onKeydown = (e) => {
      if (e.key !== "Escape" || this.el.hidden || !keyIsFree(e, this.el)) return
      setTimeout(() => {
        if (!e.defaultPrevented && !this.el.hidden) this.liveSocket.execJS(this.el, this.el.dataset.onClose)
      })
    }
    window.addEventListener("keydown", this.onKeydown, true)
  },

  // The row that the panel shows, also when people went on to another one, or else what opened it.
  remember() {
    if (this.el.hidden) return
    const at = document.activeElement
    // Not the page number of the table, which is `aria-current` too.
    const row = this.beside(".lui-tr, .lui-dt-card, .lui-dt-list-row, .lui-list-row").find((el) => el.matches("[aria-current]"))
    if (row) this.from = row
    else if (at !== document.body && !this.el.contains(at)) this.from = at
  },

  updated() {
    const was = this.open
    this.open = !this.el.hidden
    this.remember()
    if (this.open === was) return
    if (this.open) return this.el.focus()
    const at = document.activeElement
    if (at !== document.body && !this.el.contains(at)) return
    // The row can be on another page, or filtered out. Then the first thing in the list that takes it.
    for (const el of [this.from, ...this.beside("[data-lantern-list-item]"), ...this.beside("a[href], button, input")]) {
      el?.focus()
      if (el && document.activeElement === el) return
    }
  },

  beside(selector) {
    return [...this.el.parentElement.querySelectorAll(selector)].filter((el) => !this.el.contains(el))
  },

  destroyed() {
    window.removeEventListener("keydown", this.onKeydown, true)
  },
}
