// editable/1: a text that turns into a field. The browser opens and closes it, the server saves.

import { isComposing } from "../layer.js"

export const LanternEditable = {
  mounted() {
    this.onClick = (e) => {
      // A link in the text stays a link.
      if (e.target.closest('[data-part="edit"]') && !e.target.closest("a")) this.open()
    }
    this.onKeydown = (e) => {
      if (e.target !== this.input() || isComposing(e)) return
      if (e.key === "Enter") {
        e.preventDefault()
        this.save()
      } else if (e.key === "Escape") {
        // Not also the dialog around it.
        e.preventDefault()
        e.stopPropagation()
        this.close(true)
      }
    }
    this.onBlur = (e) => {
      // Another window took the focus: people come back to the field.
      if (e.target === this.input() && this.editing && document.hasFocus()) this.save()
    }
    this.el.addEventListener("click", this.onClick)
    this.el.addEventListener("keydown", this.onKeydown)
    this.el.addEventListener("focusout", this.onBlur)
    // `LanternUI.open_dialog`, from the browser or the server.
    this.onOpen = () => this.open()
    this.el.addEventListener("lantern:dialog:open", this.onOpen)
    this.handleEvent("lantern:dialog:open", ({ id }) => id === this.el.id && this.open())
    this.updated()
  },

  input() { return this.el.querySelector(".lui-editable-input") },

  open() {
    const input = this.input()
    if (!input) return
    if (!this.editing) this.was = input.value = input.defaultValue
    this.editing = true
    this.updated()
    input.focus()
    input.select()
  },

  close(focus) {
    this.editing = false
    this.updated()
    if (focus) this.el.querySelector('[data-part="edit"]')?.focus()
  },

  async save() {
    const input = this.input()
    if (this.saving) return
    const entered = document.activeElement === input
    if (input.value === input.defaultValue && !("error" in this.el.dataset)) return this.close(entered)
    if (!input.reportValidity()) return
    const payload = { value: input.value, was: this.was }
    for (const { name, value } of input.attributes) {
      if (name.startsWith("phx-value-")) payload[name.slice(10)] = value
    }
    const target = input.getAttribute("phx-target")
    const { event } = this.el.dataset
    this.saving = true
    this.updated()
    try {
      // The answer comes after the patch, so then the error is there or not.
      const [result] = target ? await this.pushEventTo(target, event, payload) : [await this.pushEvent(event, payload)]
      if (result?.status === "rejected") throw result.reason
      this.saving = false
      if (this.gone) return
      if ("error" in this.el.dataset) this.updated()
      else this.close(entered)
    } catch (_) {
      // Nothing was saved, for example without a connection. The text stays to try again.
      this.saving = false
      if (!this.gone) this.updated()
    }
  },

  // After a patch too: it brings back the closed form.
  updated() {
    const input = this.input()
    if (!input) return
    input.hidden = !this.editing
    input.toggleAttribute("aria-busy", !!this.saving)
    this.el.querySelector('[data-part="text"]').hidden = !!this.editing
  },

  destroyed() {
    this.gone = true
    this.el.removeEventListener("click", this.onClick)
    this.el.removeEventListener("keydown", this.onKeydown)
    this.el.removeEventListener("lantern:dialog:open", this.onOpen)
    this.el.removeEventListener("focusout", this.onBlur)
  },
}
