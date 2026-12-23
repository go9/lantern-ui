// The dialog of agent_screen. The browser keeps the focus inside and gives it back at the end.
import { onEscape } from "./parts.js"

export const LanternAgentScreen = {
  mounted() {
    const dialog = this.el
    dialog.addEventListener("click", ({ target, clientX: x, clientY: y }) => {
      const part = target.closest("[data-part]")?.dataset.part
      const { left, right, top, bottom } = dialog.getBoundingClientRect()
      if (part === "open") {
        dialog.setAttribute("role", "dialog")
        dialog.showModal()
        this.release = onEscape(dialog, () => dialog.close())
      } else if (part === "close" || (target === dialog && (x < left || x > right || y < top || y > bottom))) {
        dialog.close()
      }
    })
    dialog.addEventListener("close", () => {
      dialog.setAttribute("role", "group")
      this.release()
    })
    // When what is around it closes, it would block the page without being seen.
    this.observer = new ResizeObserver(() => dialog.open && !dialog.checkVisibility() && dialog.close())
    this.observer.observe(dialog)
  },
  destroyed() {
    this.observer.disconnect()
    this.release?.()
  },
}
