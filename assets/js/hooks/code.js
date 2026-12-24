// input/1 with type="code": keeps the digits, rings the box of the caret, and sends the form when
// the last digit is there. The boxes are CSS; without this it is a plain field over them.

const LENGTH = 6
const digits = (text) => text.replace(/\D/g, "")

export const LanternCode = {
  mounted() {
    this.onInput = () => this.typed()
    this.onCaret = () => this.ring()
    this.onFocus = () => setTimeout(this.onCaret) // Safari puts the caret back after it
    this.el.addEventListener("input", this.onInput)
    this.el.addEventListener("focus", this.onFocus)
    document.addEventListener("selectionchange", this.onCaret)
    // LiveView has a class on the form until the answer is in the page.
    this.watch = new MutationObserver(() => this.answered())
    if (this.el.form) this.watch.observe(this.el.form, { attributeFilter: ["class"] })
    this.ring()
  },

  typed() {
    const { value, selectionStart } = this.el
    const code = digits(value).slice(0, LENGTH) // "482 913" is a code too
    if (code !== value) {
      const caret = digits(value.slice(0, selectionStart)).length
      this.el.value = code
      this.el.setSelectionRange(caret, caret)
    }
    this.ring()
    if (code === this.sent) return
    this.sent = null
    if (code.length < LENGTH) return
    this.sent = code
    // After LiveView's own phx-change of this digit.
    setTimeout(() => this.el.form?.requestSubmit())
  },

  answered() {
    const busy = this.el.form.classList.contains("phx-submit-loading")
    if (this.busy && !busy && this.el.getAttribute("aria-invalid") === "true") {
      this.sent = null
      this.el.focus()
      this.el.select()
    }
    this.busy = busy
  },

  ring() {
    const at = Math.min(this.el.selectionStart, LENGTH - 1)
    this.el.previousElementSibling.style.setProperty("--lui-at", at)
  },

  destroyed() {
    this.watch.disconnect()
    this.el.removeEventListener("input", this.onInput)
    this.el.removeEventListener("focus", this.onFocus)
    document.removeEventListener("selectionchange", this.onCaret)
  },
}
