// copy_button/1 and the secret form of copy_field/1.

import { copyText } from "../clipboard.js"

const SAY_FOR = 2000
export const HIDE_AFTER = 30000

export const LanternCopy = {
  mounted() {
    this.onClick = async ({ target }) => {
      if (!target.closest("button:enabled")) return
      const copied = await copyText(this.el.dataset.value, this.el)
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
      if (target.closest('[data-part="show"]')) this.show(!this.shown)
    }
    this.el.addEventListener("click", this.onClick)
  },

  show(shown) {
    clearTimeout(this.timer)
    this.shown = shown
    if (shown) this.timer = setTimeout(() => this.show(false), HIDE_AFTER)
    this.updated()
  },

  // The secret is on the page once, in the copy button inside, and in sight only while shown.
  updated() {
    const secret = this.el.querySelector('[data-part="secret"]')
    secret.textContent = this.shown ? this.el.querySelector("[data-value]").dataset.value : ""
    this.el.querySelector('[data-part="hidden"]').hidden = !!this.shown
    this.el.querySelector('[data-part="show"]').setAttribute("aria-pressed", String(!!this.shown))
  },

  destroyed() {
    clearTimeout(this.timer)
    this.el.removeEventListener("click", this.onClick)
  },
}
