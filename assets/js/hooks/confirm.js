// alert_dialog/1 with `confirm`: the action unlocks when the name is right.
export const LanternConfirm = {
  mounted() {
    this.typed = ""
    this.onInput = ({ target }) => {
      if (target !== this.input()) return
      this.typed = target.value
      this.sync()
    }
    this.onSubmit = () => (this.sent = true)
    this.el.addEventListener("input", this.onInput)
    this.el.addEventListener("submit", this.onSubmit)

    // Closed is given up: the next time starts empty.
    const dialog = this.el.closest('[phx-hook="LanternModal"]')
    this.closing = new window.MutationObserver(() => {
      if (!dialog.hidden) return
      this.typed = ""
      this.el.querySelector("form").reset()
      this.sync()
    })
    this.closing.observe(dialog, { attributeFilter: ["hidden"] })
    this.sync()
  },

  // Without a name to type there are only the fields of the page.
  input() {
    return this.el.querySelector('input[name="confirm"]')
  },

  sync() {
    const input = this.input()
    if (input && input.value !== this.typed) input.value = this.typed
    for (const button of this.el.querySelectorAll(".lui-alert-dialog-action button")) {
      button.setAttribute("form", this.el.querySelector("form").id)
      if (input) button.disabled = this.typed !== this.el.dataset.confirm
    }
  },

  updated() {
    this.sync()
    if (this.sent) this.el.querySelector('input[aria-invalid="true"]')?.focus()
    this.sent = false
  },

  destroyed() {
    this.closing.disconnect()
    this.el.removeEventListener("input", this.onInput)
    this.el.removeEventListener("submit", this.onSubmit)
  },
}
