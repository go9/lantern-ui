// The dialog of agent_screen. The browser keeps the focus inside, closes it on Escape and gives the focus back.
export const LanternAgentScreen = {
  mounted() {
    const dialog = this.el
    dialog.addEventListener("click", ({ target, clientX: x, clientY: y }) => {
      const part = target.closest("[data-part]")?.dataset.part
      const { left, right, top, bottom } = dialog.getBoundingClientRect()
      if (part === "open") {
        dialog.setAttribute("role", "dialog")
        dialog.showModal()
      } else if (part === "close" || (target === dialog && (x < left || x > right || y < top || y > bottom))) {
        dialog.close()
      }
    })
    dialog.addEventListener("close", () => dialog.setAttribute("role", "group"))
  },
}
