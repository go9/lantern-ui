const stepOf = (input) => Number(input.step) || 1

// The number that `value` stands for in `input`: on a step, between its lowest and its highest.
const fit = (input, value) => {
  const [min, max, step] = [Number(input.min), Number(input.max), stepOf(input)]
  const steps = Math.round((Math.min(Math.max(value, min), max) - min) / step)
  const digits = Math.max(...[input.min, input.step].map((n) => (n.split(".")[1] || "").length))
  const last = Math.floor((max - min) / step)
  return (min + Math.min(steps, last) * step).toFixed(digits)
}

const complete = (input) => input.value !== "" && input.validity.valid

export const LanternAgentFineTuneCard = {
  mounted() {
    const on = (type, fn, capture) => this.el.addEventListener(type, fn, capture)
    on("pointerdown", (e) => this.grab(e))
    on("pointermove", (e) => this.scrub(e))
    on("pointerup", () => this.drop())
    on("pointercancel", () => this.drop())
    // The end of a drag is no click on the label, which would open the keyboard of a phone.
    on("click", (e) => {
      if (this.dragged) e.preventDefault()
      this.dragged = false
    })
    on("keydown", (e) => {
      const by = { ArrowUp: 10, ArrowDown: -10 }[e.key]
      if (!by || !e.shiftKey || !this.isNumber(e.target)) return
      e.preventDefault()
      this.write(e.target, Number(e.target.value) + by * stepOf(e.target))
      this.send()
    })
    // While a number is half typed the server does not hear of it.
    on("input", (e) => {
      if (!this.isNumber(e.target)) return
      this.typed = true
      if (!complete(e.target)) e.stopPropagation()
    })
    on("change", ({ target }) => {
      if (!this.isNumber(target) || complete(target)) return
      const value = target.value === "" ? this.known(target) : target.value
      if (value === "") return
      this.write(target, value)
      this.send()
    })
    // LiveView leaves a focused field alone. Without an edit it shows what the server has by now.
    on("focusout", ({ target }) => {
      if (this.isNumber(target) && !this.typed) target.value = this.known(target)
    })
  },
  updated() {
    this.typed = false
    if (this.drag) this.drag.input.value = this.drag.value
    // A radio button that was clicked no longer follows its attribute.
    for (const radio of this.el.querySelectorAll("[type=radio]")) radio.checked = radio.defaultChecked
  },
  destroyed() {
    clearTimeout(this.timer)
  },
  isNumber: (target) => target.type === "number",
  known: (input) => input.closest("label").dataset.value ?? "",
  grab(e) {
    const handle = e.target.closest(".lui-agent-tune-scrub")
    if (!handle || e.button) return
    const input = handle.parentElement.querySelector("input")
    handle.setPointerCapture(e.pointerId)
    this.drag = { input, x: e.clientX, from: Number(input.value), value: input.value }
  },
  // Two pixels are one step.
  scrub(e) {
    if (!this.drag) return
    const { input, x, from } = this.drag
    if (!this.write(input, from + ((e.clientX - x) / 2) * stepOf(input))) return
    this.dragged = true
    this.drag.value = input.value
    this.timer ||= setTimeout(() => this.send(), 50)
  },
  drop() {
    if (this.timer) this.send()
    this.drag = null
  },
  write(input, value) {
    const next = fit(input, Number(value))
    if (next === input.value) return false
    input.value = next
    this.edited = input
    return true
  },
  send() {
    clearTimeout(this.timer)
    this.timer = null
    this.edited?.dispatchEvent(new CustomEvent("input", { bubbles: true }))
    this.edited = null
  },
}
