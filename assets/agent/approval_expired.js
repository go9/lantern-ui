import { keepFocus } from "./form.js"
import { trackHeight } from "./parts.js"

export const LanternAgentExpired = {
  mounted() {
    this.focus = keepFocus(this.el)
    this.fold()
    // Enter anywhere in the card approves, except on a control that does something else with it.
    this.el.addEventListener("keydown", (event) => {
      const { key, target, repeat, isComposing, defaultPrevented } = event
      const approve = this.el.querySelector("[value=approve]")
      if (key !== "Enter" || repeat || isComposing || defaultPrevented || !approve || approve.disabled) return
      if (event.metaKey || event.ctrlKey || event.altKey || event.shiftKey) return
      if (target.closest("button, a, textarea, select, summary, [contenteditable]")) return
      event.preventDefault()
      this.el.requestSubmit(approve)
    })
  },
  // The card glides to the one line that is left. A patch takes the height off, so it is set again.
  fold() {
    this.stop?.()
    const fold = this.el.querySelector(".lui-agent-reveal")
    this.stop = trackHeight(fold, fold.firstElementChild)
  },
  updated() {
    this.fold()
    this.focus.move(() => this.el)
  },
  destroyed() {
    this.stop()
    this.focus.stop()
  },
}
