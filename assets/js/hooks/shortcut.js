// shortcut/1: a hidden button that its key presses.
import { keyIsFree } from "../layer.js"

export const LanternShortcut = {
  mounted() {
    this.onKey = (e) => {
      const { key } = this.el.dataset
      const same = e.key === key || (!e.shiftKey && e.key?.toLowerCase() === key)
      if (!same || e.repeat || !keyIsFree(e, this.el)) return
      e.preventDefault()
      this.el.click()
    }
    document.addEventListener("keydown", this.onKey)
  },

  destroyed() {
    document.removeEventListener("keydown", this.onKey)
  },
}
