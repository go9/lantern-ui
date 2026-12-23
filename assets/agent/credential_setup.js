import { hold } from "./form.js"

const fits = ({ dataset: { prefix, pattern } }, text) =>
  (prefix && text.startsWith(prefix)) || (pattern && new RegExp(`^(?:${pattern})$`).test(text))

export const LanternAgentCredentials = {
  mounted() {
    this.state = this.el.dataset.state
    this.el.addEventListener("paste", (event) => this.paste(event))
    this.el.addEventListener("input", ({ target }) => {
      this.sent = false
      // What was wrong with the old text says nothing about the new one.
      const { dataset } = this.keyOf(target)
      dataset.edited = ""
      delete dataset.moved
    })
    this.el.addEventListener("submit", ({ submitter }) => {
      this.sent = true
      if (submitter?.name === "action") this.clear()
      for (const { dataset } of this.keys()) {
        delete dataset.edited
        delete dataset.moved
      }
    })
  },
  beforeUpdate() {
    this.restore = hold(this.el)
    this.marks = this.keys().map((key) => [key, { ...key.dataset }])
  },
  updated() {
    this.restore()
    for (const [key, { edited, moved }] of this.marks) {
      if (edited !== undefined) key.dataset.edited = ""
      if (moved !== undefined) key.dataset.moved = ""
    }
    const { state } = this.el.dataset
    const reopened = this.state === "connected" && state === "editing"
    this.state = state
    if (state === "connected") this.clear()
    if (state === "checking" || !this.sent) return
    this.sent = false
    const next = this.el.querySelector(state === "connected" ? "[value=replace]" : reopened ? "input" : "[aria-invalid]")
    // Later, because LiveView gives the focus back to the button first, and a fold shows nothing in its first frame.
    setTimeout(() => {
      const { activeElement } = document
      if (activeElement === document.body || this.el.contains(activeElement)) next?.focus({ preventScroll: true })
    }, 50)
  },

  keys() {
    return [...this.el.querySelectorAll(".lui-agent-credential-key")]
  },
  keyOf(input) {
    return input.closest(".lui-agent-credential-key")
  },
  // No key stays in the page after it was used.
  clear() {
    for (const key of this.keys()) key.querySelector("input").value = ""
  },
  // A key goes where its shape says that it belongs.
  paste(event) {
    const text = event.clipboardData.getData("text").trim()
    const into = this.keyOf(event.target)
    if (event.target.readOnly || fits(into, text)) return
    const own = this.keys().find((key) => fits(key, text))
    if (!own) return
    event.preventDefault()
    const input = own.querySelector("input")
    input.value = text
    input.dispatchEvent(new Event("input", { bubbles: true }))
    own.dataset.moved = ""
    input.focus({ preventScroll: true })
  },
}
