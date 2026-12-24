// input/1 with type="code": lets only digits in, rings the box of the caret, and sends the form when
// the last digit is there. The boxes are CSS; without this it is a plain field over them.

const LENGTH = 6
const CODE = /(?<!\d)\d{3}[\s-]?\d{3}(?!\d)/ // also in a sentence that has other numbers
const digits = (text) => text.replace(/\D/g, "")

export const LanternCode = {
  mounted() {
    this.onBefore = (e) => this.filter(e)
    this.onInput = (e) => this.typed(e)
    this.onCaret = () => this.ring()
    this.onFocus = () => setTimeout(this.onCaret) // Safari puts the caret back after it
    this.el.addEventListener("beforeinput", this.onBefore)
    this.el.addEventListener("input", this.onInput)
    this.el.addEventListener("focus", this.onFocus)
    document.addEventListener("selectionchange", this.onCaret)
    // LiveView has a class on the form until the answer is in the page.
    this.watch = new MutationObserver(() => this.answered())
    if (this.el.form) this.watch.observe(this.el.form, { attributeFilter: ["class"] })
    this.ring()
  },

  // Before the text is in the field: a change of `value` after it would break Undo.
  filter(e) {
    if (!e.cancelable || !e.inputType.startsWith("insert")) return
    const text = (e.data ?? e.dataTransfer?.getData("text/plain") ?? "").normalize("NFKC")
    const { value, selectionStart, selectionEnd } = this.el
    const whole = text.match(CODE)
    let code = digits(whole ? whole[0] : text)
    let [from, to] = [selectionStart, selectionEnd]
    if (whole) [from, to] = [0, value.length]
    // In a full field a digit takes the place of the one at the caret.
    else if (from === to && value.length === LENGTH) to = Math.min(from + code.length, LENGTH)
    code = code.slice(0, LENGTH - value.length + to - from)
    if (code === e.data && from === selectionStart && to === selectionEnd) return
    if (!text) return // Enter
    e.preventDefault()
    if (!code) return
    this.el.setSelectionRange(from, to)
    document.execCommand("insertText", false, code)
  },

  typed(e) {
    const code = digits(this.el.value).slice(0, LENGTH)
    if (code !== this.el.value) this.el.value = code // a suggestion comes without `beforeinput`
    this.ring()
    if (code.length < LENGTH) this.sent = null
    else if (code !== this.sent && !e.inputType?.startsWith("history")) {
      this.sent = code
      // After LiveView's own phx-change of this digit.
      setTimeout(() => this.el.form?.requestSubmit())
    }
  },

  answered() {
    const busy = this.el.form.classList.contains("phx-submit-loading")
    if (this.busy && !busy && this.el.getAttribute("aria-invalid") === "true") {
      this.sent = null
      // After LiveView has given the focus back to what had it.
      setTimeout(() => {
        this.el.focus()
        this.el.select()
      })
    }
    this.busy = busy
  },

  ring() {
    const at = Math.min(this.el.selectionStart, LENGTH - 1)
    this.el.previousElementSibling.style.setProperty("--lui-at", at)
  },

  destroyed() {
    this.watch.disconnect()
    this.el.removeEventListener("beforeinput", this.onBefore)
    this.el.removeEventListener("input", this.onInput)
    this.el.removeEventListener("focus", this.onFocus)
    document.removeEventListener("selectionchange", this.onCaret)
  },
}
