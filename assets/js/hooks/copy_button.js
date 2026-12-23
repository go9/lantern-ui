// copy_button/1 and the secret form of copy_field/1.

import { copyText } from "../clipboard.js"

const SAY_FOR = 2000
export const HIDE_AFTER = 30000

export const LanternCopy = {
  mounted() {
    this.onClick = async ({ target }) => {
      if (!target.closest("button:enabled")) return
      const copied = await copyText(this.el.__lanternText?.() ?? this.el.dataset.value, this.el)
      if (this.gone) return
      clearTimeout(this.timer)
      this.copied = copied
      this.say(copied ? this.el.dataset.copiedText : this.el.dataset.failedText)
      this.timer = setTimeout(() => this.say(""), SAY_FOR)
    }
    this.el.addEventListener("click", this.onClick)
  },

  say(message) {
    this.message = message
    this.updated()

    // The icon form has a tooltip with its name. It says so there too.
    const tip = this.el.querySelector(".lui-tooltip")
    if (!tip) return
    tip.firstElementChild.textContent = message || this.el.querySelector("button").getAttribute("aria-label")
    tip.closest("[phx-hook]").__lanternTooltip?.api.setOpen(!!message)
  },

  updated() {
    this.el.toggleAttribute("data-copied", !!this.message && this.copied)
    this.el.querySelector('[role="status"]').textContent = this.message ?? ""
  },

  destroyed() {
    this.gone = true
    clearTimeout(this.timer)
    this.el.removeEventListener("click", this.onClick)
  },
}

export const LanternSecret = {
  mounted() {
    this.onClick = ({ target }) => {
      if (target.closest('[data-part="show"]')) this.show(this.value == null)
    }
    this.el.addEventListener("click", this.onClick)
    if (this.el.dataset.reveal) this.copy().__lanternText = () => this.value ?? this.ask()
  },

  copy() {
    return this.el.querySelector("[data-value]")
  },

  // Gets the value from the server. `undefined` when it gives none.
  async ask() {
    const { reveal, failedText } = this.el.dataset
    const target = this.el.getAttribute("phx-target")
    const params = {}
    for (const { name, value } of this.el.attributes) {
      if (name.startsWith("phx-value-")) params[name.slice(10)] = value
    }
    let reply
    try {
      reply = target
        ? (await this.pushEventTo(target, reveal, params))[0].value.reply
        : await this.pushEvent(reveal, params)
    } catch (_) {
      // No connection, no answer.
    }
    if (this.gone) return
    const known = typeof reply?.value === "string"
    this.error = known ? "" : reply?.error || failedText
    this.updated()
    return known ? reply.value : undefined
  },

  show(shown) {
    if (!shown) this.set(null)
    else if (!this.el.dataset.reveal) this.set(this.copy().dataset.value)
    else this.ask().then((value) => value !== undefined && this.set(value))
  },

  set(value) {
    clearTimeout(this.timer)
    this.value = value
    if (value != null) this.timer = setTimeout(() => this.set(null), HIDE_AFTER)
    this.updated()
  },

  // In sight only while it is shown. The value of `on_reveal` is only here, and only that long.
  updated() {
    const part = (name) => this.el.querySelector(`[data-part="${name}"]`)
    const shown = this.value != null
    part("secret").textContent = this.value ?? ""
    part("hidden").hidden = shown || !!this.error
    part("show").setAttribute("aria-pressed", String(shown))
    if (part("error")) part("error").textContent = this.error ?? ""
  },

  destroyed() {
    this.gone = true
    this.value = null
    clearTimeout(this.timer)
    this.el.removeEventListener("click", this.onClick)
  },
}
