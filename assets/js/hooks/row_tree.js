// The rows of a data_table with `row_depth`: the browser opens and closes them, and remembers it.

import { roveList } from "../behaviours.js"

export const LanternRowTree = {
  mounted() {
    this.onClick = ({ target }) => {
      const toggle = target.closest('[data-part="tree-toggle"]')
      if (toggle) this.open(toggle.closest("tr"), toggle.getAttribute("aria-expanded") !== "true")
    }
    // The keys of a row that has the focus itself, see `data-lantern-list-nav`.
    this.onKeydown = (e) => {
      const row = e.target
      if (!row.matches("tr[data-depth]") || !["ArrowRight", "ArrowLeft"].includes(e.key)) return
      e.preventDefault()
      const opening = e.key === "ArrowRight"
      const expanded = this.toggle(row)?.getAttribute("aria-expanded")
      if (expanded === String(!opening)) return this.open(row, opening)
      const next = opening ? expanded && this.near(row, 1) : this.near(row, -1)
      if (next) roveList(row.closest("[data-lantern-list-nav]") ?? this.el, next)
    }
    this.el.addEventListener("click", this.onClick)
    this.el.addEventListener("keydown", this.onKeydown)
    this.updated()
  },

  toggle: (row) => row.querySelector('[data-part="tree-toggle"]'),
  rows() { return [...this.el.querySelectorAll("tr[data-depth]")] },

  // The first row below, or the parent.
  near(row, step) {
    const rows = this.rows()
    if (step === 1) return rows[rows.indexOf(row) + 1]
    return rows.slice(0, rows.indexOf(row)).findLast((one) => Number(one.dataset.depth) < Number(row.dataset.depth))
  },

  key() { return `lui-rows:${this.el.id}` },

  remembered() {
    try { return JSON.parse(localStorage.getItem(this.key())) || {} } catch (_) { return this.memory ?? {} }
  },

  open(row, open) {
    this.memory = { ...this.remembered(), [row.dataset.row]: open }
    try { localStorage.setItem(this.key(), JSON.stringify(this.memory)) } catch (_) {}
    this.updated()
  },

  // After a patch too: it brings back what the server started from.
  updated() {
    const remembered = this.remembered()
    let closed = Infinity
    for (const row of this.rows()) {
      const depth = Number(row.dataset.depth)
      row.hidden = depth > closed
      if (row.hidden) continue
      const toggle = this.toggle(row)
      const open = remembered[row.dataset.row] ?? toggle?.hasAttribute("data-open")
      toggle?.setAttribute("aria-expanded", String(open))
      closed = toggle && !open ? depth : Infinity
    }
  },

  destroyed() {
    this.el.removeEventListener("click", this.onClick)
    this.el.removeEventListener("keydown", this.onKeydown)
  },
}
