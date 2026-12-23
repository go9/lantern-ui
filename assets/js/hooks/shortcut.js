// shortcut/1: a hidden button that its key presses.
import { keyIsFree } from "../layer.js"

// Enter and Space belong to what has the focus.
const TAKES_ENTER = 'a, button, input, summary, [tabindex="0"]'

export const LanternShortcut = {
  mounted() {
    this.onKey = (e) => {
      const { key } = this.el.dataset
      const same = e.key === key || (!e.shiftKey && e.key?.toLowerCase() === key)
      if (!same || e.repeat || !keyIsFree(e, this.el)) return
      if ((key === "Enter" || key === " ") && e.target.closest(TAKES_ENTER)) return
      e.preventDefault()
      this.el.click()
    }
    document.addEventListener("keydown", this.onKey)
  },

  destroyed() {
    document.removeEventListener("keydown", this.onKey)
  },
}
