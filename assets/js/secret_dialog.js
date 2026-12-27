// secret_dialog/1 and inline_secret/1: shows what `LanternUI.show_secret` sends, and forgets it when
// it closes. Not a lazy hook: the event can come with the component, and it comes only once.
import { focusBack, focusIn } from "./focus_back.js"

export const LanternSecretDialog = {
  mounted() {
    const box = this.el.querySelector("[data-secret]")
    // An inline_secret has its own id, also when it stands in a window.
    const inline = this.el.matches(".lui-inline-secret")
    const dialog = inline ? null : this.el.closest('[phx-hook="LanternModal"]')
    const root = dialog ?? this.el
    this.el.querySelector(".lui-copy").__lanternText = () => box.textContent
    // The dialog can come in the same answer as the secret, and its own code loads then.
    const open = () => {
      dialog.dispatchEvent(new CustomEvent("lantern:dialog:open"))
      this.timer = setTimeout(() => dialog.hidden && box.textContent && open(), 50)
    }
    const show = () => {
      if (root.hidden) this.back = focusBack(root)
      root.hidden = false
      focusIn(root.querySelector(".lui-copy button"))
    }
    this.handleEvent("lantern:secret", ({ id, value }) => {
      if (id !== root.id) return
      clearTimeout(this.timer)
      box.textContent = value
      dialog ? open() : show()
    })
    if (!dialog)
      root.addEventListener("lantern:dialog:close", (event) => {
        event.stopPropagation() // else a window around it closes too
        root.hidden = true
        this.back?.()
      })
    this.closing = new MutationObserver(() => root.hidden && (box.textContent = ""))
    this.closing.observe(root, { attributeFilter: ["hidden"] })
  },

  destroyed() {
    clearTimeout(this.timer)
    this.closing.disconnect()
  },
}
