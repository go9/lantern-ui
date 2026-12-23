import { moveMark, onEscape } from "./parts.js"

export const LanternAgentSidebar = {
  mounted() {
    const { remember } = this.el.dataset
    this.key = remember && `lantern:sidebar:${remember}`
    try {
      this.el.toggleAttribute("data-collapsed", this.key !== undefined && localStorage.getItem(this.key) === "true")
    } catch {} // storage can be off
    this.el.addEventListener("click", ({ target }) => {
      const part = target.closest("[data-part]")?.dataset.part
      if (part === "collapse" || part === "expand") this.collapse(part === "collapse")
      if (part === "search") this.search(true)
      if (part === "close") this.search(false)
    })
    this.field = this.el.querySelector('input[name="query"]')
    this.field?.addEventListener("input", () => {
      this.filter()
      // The open chat may have moved, or gone.
      const list = this.el.querySelector(".lui-agent-sidebar-list")
      const open = list.querySelector("[data-active]")
      moveMark(list.querySelector(".lui-agent-glide-mark"), open?.offsetParent ? open : undefined)
    })
    const form = this.field?.form
    form?.addEventListener("submit", (e) => e.preventDefault())
    // Escape closes the search from inside it, and is free for the page otherwise.
    form?.addEventListener("focusin", () => (this.release ??= onEscape(this.el, () => this.search(false))))
    form?.addEventListener("focusout", () => (this.release = this.release?.()))
  },

  beforeUpdate() {
    this.focused = this.el.contains(document.activeElement) && document.activeElement
  },

  updated() {
    this.filter()
    // LiveView moves a row to its new place, and that takes the focus off it.
    if (this.focused && document.activeElement === document.body)
      (this.focused.isConnected ? this.focused : this.part("fold"))?.focus({ preventScroll: true })
  },

  destroyed() {
    this.release?.()
  },

  part(name) {
    return this.el.querySelector(`[data-part="${name}"]`)
  },

  collapse(collapsed) {
    if (collapsed && this.el.hasAttribute("data-searching")) this.search(false)
    this.el.toggleAttribute("data-collapsed", collapsed)
    this.part(collapsed ? "expand" : "collapse").focus()
    try {
      if (this.key) localStorage.setItem(this.key, String(collapsed))
    } catch {} // storage can be off
  },

  search(open) {
    this.el.toggleAttribute("data-searching", open)
    if (!open && this.field.value) {
      this.field.value = ""
      this.field.dispatchEvent(new Event("input", { bubbles: true }))
    }
    const fold = this.part("fold")
    if (open && fold.getAttribute("aria-expanded") === "false") fold.click()
    ;(open ? this.field : this.part("search")).focus()
  },

  // Without `data-filter` the server has filtered.
  filter() {
    if (!this.field) return
    const query = this.field.value.trim().toLowerCase()
    const here = this.el.dataset.filter !== undefined
    let found = false
    for (const row of this.el.querySelectorAll(".lui-agent-sidebar-list [data-glide-row]")) {
      const hidden = here && !row.textContent.toLowerCase().includes(query)
      ;(row.closest("li") ?? row).hidden = hidden
      found ||= !hidden
    }
    const status = this.el.querySelector('[role="status"]')
    const text = query && !found ? status.dataset.text : ""
    if (status.textContent !== text) status.textContent = text
  },
}
