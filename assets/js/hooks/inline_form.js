// inline_form/1: it takes the focus and gives it back, Escape cancels, and with `confirm` the button
// unlocks when the name is right.
import { focusBack, focusIn } from "../focus_back.js"
import { isComposing, isReachable } from "../layer.js"

export const LanternInlineForm = {
  mounted() {
    this.typed = ""
    this.back = focusBack(this.el)
    // Whether people are in it, or went on to something else.
    this.onMove = ({ target }) => (this.here = this.el.contains(target))
    // Before a list in it closes on the same Escape, and not also the dialog around it.
    this.onKeydown = (e) => {
      if (e.key !== "Escape" || e.defaultPrevented || isComposing(e)) return
      if (!this.el.contains(e.target) || !isReachable(this.el)) return
      e.preventDefault()
      e.stopPropagation()
      this.part("cancel").click()
    }
    this.onInput = ({ target }) => {
      if (target !== this.input()) return
      this.typed = target.value
      this.sync()
    }
    this.onSubmit = () => (this.sent = true)
    document.addEventListener("focusin", this.onMove)
    document.addEventListener("pointerdown", this.onMove, true)
    window.addEventListener("keydown", this.onKeydown, true)
    this.el.addEventListener("input", this.onInput)
    this.el.addEventListener("submit", this.onSubmit)
    this.sync()
    focusIn(this.el.querySelector("input:not([type=hidden], [disabled], .lui-sr-only), textarea, .lui-select-toggle, select:not(.lui-sr-only)") ?? this.part("cancel"))
  },

  part(name) {
    return this.el.querySelector(`[data-part="${name}"]`)
  },
  input() {
    return this.el.dataset.answer === undefined ? null : this.el.querySelector('input[name="confirm"]')
  },

  // A patch puts back the button and the field as the server sends them.
  sync() {
    const input = this.input()
    if (!input) return
    if (input.value !== this.typed) input.value = this.typed
    this.part("submit").disabled = this.typed !== this.el.dataset.answer
  },

  updated() {
    this.sync()
    if (this.sent) this.el.querySelector('[aria-invalid="true"]')?.focus()
    this.sent = false
  },

  destroyed() {
    document.removeEventListener("focusin", this.onMove)
    document.removeEventListener("pointerdown", this.onMove, true)
    window.removeEventListener("keydown", this.onKeydown, true)
    if (this.here) this.back?.()
  },
}
