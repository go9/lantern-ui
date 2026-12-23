// secret_dialog/1: shows what `LanternUI.show_secret` sends, and forgets it when the dialog closes.
// Not a lazy hook: the event can come with the dialog, and it comes only once.
export const LanternSecretDialog = {
  mounted() {
    const box = this.el.querySelector("[data-secret]")
    const dialog = this.el.closest('[phx-hook="LanternModal"]')
    this.el.querySelector(".lui-copy").__lanternText = () => box.textContent
    // The dialog can come in the same answer as the secret, and its own code loads then.
    const open = () => {
      dialog.dispatchEvent(new CustomEvent("lantern:dialog:open"))
      this.timer = setTimeout(() => dialog.hidden && box.textContent && open(), 50)
    }
    this.handleEvent("lantern:secret", ({ id, value }) => {
      if (id !== dialog.id) return
      clearTimeout(this.timer)
      box.textContent = value
      open()
    })
    this.closing = new MutationObserver(() => dialog.hidden && (box.textContent = ""))
    this.closing.observe(dialog, { attributeFilter: ["hidden"] })
  },

  destroyed() {
    clearTimeout(this.timer)
    this.closing.disconnect()
  },
}
