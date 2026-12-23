// A file of tool_chips: its diff shows while the pointer or the focus is on it, or after a tap.
const GAP = 6
const EDGE = 12

export const LanternAgentToolFile = {
  mounted() {
    const [button, diff] = this.el.children
    const show = () => {
      if (diff.matches(":popover-open")) return
      diff.showPopover()
      const { left, top, bottom } = button.getBoundingClientRect()
      const below = bottom + GAP + diff.offsetHeight <= innerHeight - EDGE
      Object.assign(diff.style, {
        left: `${Math.max(EDGE, Math.min(left, innerWidth - diff.offsetWidth - EDGE))}px`,
        top: `${below ? bottom + GAP : Math.max(EDGE, top - GAP - diff.offsetHeight)}px`,
        transformOrigin: below ? "top left" : "bottom left",
      })
    }
    const hide = () => diff.hidePopover()
    const mouse = (fn) => ({ pointerType }) => pointerType !== "touch" && fn()
    this.el.addEventListener("pointerenter", mouse(show))
    this.el.addEventListener("pointerleave", mouse(hide))
    button.addEventListener("focus", show)
    button.addEventListener("blur", hide)
    // The browser closes it on Escape and on a press outside, and this is one.
    button.addEventListener("click", show)
    diff.addEventListener("toggle", ({ newState }) => button.setAttribute("aria-expanded", newState === "open"))
  },
}
