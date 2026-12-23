// filter_bar/1: one list with the filters, and the values of the one that is open.
import { onEscape } from "../layer.js"
import { Choices } from "../../agent/choices.js"

class Options extends Choices {
  point(option) {
    super.point(option)
    for (const other of this.el.querySelectorAll('[role="option"]')) other.toggleAttribute("data-active", other === option)
  }
}

export const LanternFilterBar = {
  mounted() {
    this.el.addEventListener("click", (e) => this.onClick(e), true)
    this.setUp()
  },

  // Without a filter to add there is no button, and a patch can bring one.
  setUp() {
    this.field = this.el.querySelector("input")
    this.release?.()
    if (!this.field) return
    this.all ??= this.field.placeholder
    this.panel = this.field.closest('[data-part="content"]')
    this.list = new Options(this.panel, this.field)
    this.field.addEventListener("input", () => this.show(true))
    this.field.addEventListener("keydown", (e) => {
      if (e.key === "Backspace" && !this.field.value && this.open) this.go()
      else this.list.key(e)
    })
    // One step back, then the popover closes.
    this.release = onEscape(this.panel, () => {
      if (!this.open || !this.panel.contains(document.activeElement)) return false
      this.go()
    })
    this.show(true)
  },

  updated() {
    if (this.field !== this.el.querySelector("input")) this.setUp()
    else if (this.field) this.show()
    // The chip that was pressed is gone, and its focus too.
    if (this.leaving && !this.leaving.isConnected) {
      if (document.activeElement === document.body) this.el.querySelector('[data-part="trigger"] button, [data-part="remove"]')?.focus()
      this.leaving = null
    }
  },

  destroyed() {
    this.release?.()
  },

  onClick({ target }) {
    const option = target.closest('[role="option"]')
    if (target.closest('[data-part="remove"]')) this.leaving = target.closest('[data-part="remove"]')
    else if (target.closest('[data-part="trigger"]')) this.go()
    else if (target.closest('[data-part="back"]')) this.go()
    else if (option?.dataset.open) this.go(option)
    else if (option && "close" in option.dataset) {
      const id = this.field.closest(".lui-popover").id
      setTimeout(() => document.getElementById(id)?.dispatchEvent(new CustomEvent("lantern:dialog:close")))
    }
  },

  // To the values of the filter behind `option`, or to the list of filters.
  go(option) {
    this.open = option?.dataset.open
    this.field.value = ""
    this.field.placeholder = option?.dataset.placeholder ?? this.all
    this.show(true)
    if (option || this.panel.contains(document.activeElement)) this.field.focus()
  },

  // `first` marks the first option; else the marked one stays.
  show(first) {
    const query = this.field.value.trim().toLowerCase()
    const start = this.list.filter((o) => o.dataset.of === this.open && o.textContent.toLowerCase().includes(query))
    this.list.point(first ? start : this.list.current())
    this.field.setAttribute("aria-expanded", String(!!start))
    this.panel.querySelector('[data-part="back"]').hidden = !this.open
  },
}
