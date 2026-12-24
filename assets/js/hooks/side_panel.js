// side_panel/1 with `on_close`: the focus goes in when it opens and back when it closes, and Escape
// closes it.

import { keyIsFree } from "../layer.js"

export const LanternSidePanel = {
  mounted() {
    this.open = !this.el.hidden
    this.remember()
    // A menu inside closes on the way of the same Escape, so whose key it is gets decided first.
    this.first = (e) => {
      this.mine = e.key === "Escape" && !this.el.hidden && keyIsFree(e, this.el)
    }
    this.last = (e) => {
      if (this.mine && !e.defaultPrevented) this.liveSocket.execJS(this.el, this.el.dataset.onClose)
    }
    window.addEventListener("keydown", this.first, true)
    window.addEventListener("keydown", this.last)
  },

  // The row that the panel shows, also when people went on to another one, or else what opened it.
  remember() {
    if (this.el.hidden) return
    const at = document.activeElement
    const row = [...this.el.parentElement.querySelectorAll("[aria-current]")].find((el) => !this.el.contains(el))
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
    const from = this.from?.isConnected ? this.from : this.el.parentElement.querySelector("[data-lantern-list-item]")
    from?.focus()
  },

  destroyed() {
    window.removeEventListener("keydown", this.first, true)
    window.removeEventListener("keydown", this.last)
  },
}
