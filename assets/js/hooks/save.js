// button/1 with `saved`: a ring while the server works, then "Saved" when it says so.

const SAY_FOR = 2000

export const LanternSave = {
  mounted() {
    this.form = this.el.form
    this.busy = this.mine = false
    this.onClick = (e) => {
      if (!this.busy) return
      e.preventDefault()
      e.stopPropagation()
    }
    this.onInput = () => this.state === "saved" && this.say("")
    this.onSubmit = (e) => {
      this.mine = (e.submitter ?? this.el) === this.el // the form can have other buttons
      this.had = document.activeElement === this.el
    }
    this.el.addEventListener("click", this.onClick)
    this.form?.addEventListener("submit", this.onSubmit)
    this.form?.addEventListener("input", this.onInput)
    // LiveView has a class on the form, or on a button with phx-click, until the answer is in the page.
    this.watch = new MutationObserver(() => this.turn())
    for (const el of [this.form, this.el]) if (el) this.watch.observe(el, { attributeFilter: ["class"] })
  },

  turn() {
    const busy = (this.mine && this.form.classList.contains("phx-submit-loading")) || this.el.classList.contains("phx-click-loading")
    if (busy === this.busy) return
    this.busy = busy
    if (busy) {
      // LiveView turns the button off and takes its focus away. `onClick` stops a second press.
      this.el.disabled = false
      if (this.had) this.el.focus({ preventScroll: true })
      this.had = false
      this.lost = false
    }
    this.say(busy ? "busy" : !this.lost && this.el.dataset.saved === "true" ? "saved" : "")
  },

  say(state) {
    clearTimeout(this.timer)
    this.state = state
    this.updated()
    const saved = state === "saved"
    const status = document.getElementById(`${this.el.id}-status`)
    if (status) status.textContent = saved ? this.el.querySelector(".lui-btn-answer").lastElementChild.textContent.trim() : ""
    if (saved) this.timer = setTimeout(() => this.say(""), SAY_FOR)
  },

  updated() {
    if (this.state) this.el.dataset.state = this.state
    else delete this.el.dataset.state
  },

  // Without a connection there is no answer, only an older one.
  disconnected() {
    this.lost = true
  },

  destroyed() {
    this.watch.disconnect()
    clearTimeout(this.timer)
    this.el.removeEventListener("click", this.onClick)
    this.form?.removeEventListener("input", this.onInput)
    this.form?.removeEventListener("submit", this.onSubmit)
  },
}
