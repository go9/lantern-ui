import { Choices } from "./choices.js"
import { onEscape } from "./parts.js"

export const LanternAgentSearch = {
  mounted() {
    this.field = this.el.querySelector("input")
    this.clear = this.el.querySelector('[data-part="clear"]')
    this.list = new Choices(this.el, this.field)
    this.field.addEventListener("input", () => {
      this.filter()
      this.list.point(this.field.value.trim() ? this.list.shown()[0] : undefined)
      this.say()
      clearTimeout(this.timer)
      this.timer = setTimeout(() => this.ask(), 200)
    })
    this.field.addEventListener("keydown", (e) => this.list.key(e))
    for (const type of ["focus", "blur"]) this.field.addEventListener(type, () => this.listen())
    this.el.addEventListener("pointerleave", () => this.list.point())
    this.el.addEventListener("click", ({ target }) => {
      const option = target.closest('[role="option"]')
      if (option) {
        const multiple = "multiple" in this.el.dataset
        // In a popover a choice is the end of it, as in a menu.
        const popover = !multiple && this.el.closest(".lui-popover")
        this.write(multiple || popover ? "" : option.textContent.trim())
        if (popover) popover.dispatchEvent(new CustomEvent("lantern:dialog:close"))
      }
      else if (target.closest('[data-part="clear"]')) this.write("")
    })
    this.filter()
  },

  updated() {
    this.filter()
    this.list.point(this.list.current())
    this.say()
  },

  // The server forgot what it had found.
  reconnected() {
    if (this.field.value) this.ask()
  },

  destroyed() {
    clearTimeout(this.timer)
    this.release?.()
  },

  // Escape empties the field. An empty one leaves the key to the dialog around it.
  listen() {
    if (!this.field.value || document.activeElement !== this.field) this.release = this.release?.()
    else this.release ??= onEscape(this.el, () => this.write(""))
  },

  // The command takes its values from the element, as with a press.
  ask() {
    const { onSearch } = this.el.dataset
    if (!onSearch) return
    this.el.setAttribute("phx-value-query", this.field.value)
    this.liveSocket.execJS(this.el, onSearch)
    this.el.removeAttribute("phx-value-query")
  },

  write(text) {
    this.field.value = text
    this.field.focus()
    this.field.dispatchEvent(new Event("input", { bubbles: true }))
  },

  // Without `data-limit` the server has filtered.
  filter() {
    const { limit } = this.el.dataset
    const query = this.field.value.trim().toLowerCase()
    this.list.filter(
      (option, i) => limit === undefined || (query ? option.textContent.toLowerCase().includes(query) : i < limit),
    )
    this.clear.hidden = !this.field.value
    this.listen()
    this.field.setAttribute("aria-expanded", String(this.list.shown().length > 0))
  },

  // The current result says itself. That there is none has to be said.
  say() {
    const status = this.el.querySelector('[role="status"]')
    const text = this.list.shown().length ? "" : this.el.querySelector('[data-part="empty"] b').textContent
    if (status.textContent !== text) status.textContent = text
  },
}
