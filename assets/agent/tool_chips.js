// tool_chips: its tools open and close, and its files show their diff.
import { onEscape } from "./parts.js"

const GAP = 6
const EDGE = 12
const CROSS = 120 // the pointer may take this long from a file to its diff

// What it sets stays through patches. Whoever opens a tool also keeps the list open.
export const LanternAgentTools = {
  mounted() {
    this.el.addEventListener("click", ({ target }) => {
      const tool = target.closest("button.lui-agent-tool-line")
      if (!tool) return
      const js = this.js()
      const set = (button, open) => {
        js.setAttribute(button, "aria-expanded", String(open))
        js.setAttribute(document.getElementById(button.getAttribute("aria-controls")), "data-open", String(open))
      }
      set(this.el.querySelector(".lui-agent-tools-toggle"), true)
      set(tool, tool.getAttribute("aria-expanded") !== "true")
    })
  },
}

// The diff shows while the pointer or the focus is on the file or the diff, or after a tap.
export const LanternAgentToolFile = {
  mounted() {
    const [button, diff] = this.el.children
    let leaving
    const place = () => {
      const { left, top, bottom } = button.getBoundingClientRect()
      if (bottom < 0 || top > innerHeight) return hide()
      const below = bottom + GAP + diff.offsetHeight <= innerHeight - EDGE
      Object.assign(diff.style, {
        left: `${Math.max(EDGE, Math.min(left, innerWidth - diff.offsetWidth - EDGE))}px`,
        top: `${below ? bottom + GAP : Math.max(EDGE, top - GAP - diff.offsetHeight)}px`,
        transformOrigin: below ? "top left" : "bottom left",
      })
    }
    const scroll = ({ target }) => target !== diff && place()
    const show = () => {
      clearTimeout(leaving)
      if (diff.matches(":popover-open")) return
      this.release?.()
      diff.showPopover()
      document.addEventListener("scroll", scroll, true)
      const release = onEscape(diff, () => hide())
      this.release = () => {
        this.release = null
        document.removeEventListener("scroll", scroll, true)
        release()
      }
      place()
    }
    const hide = () => {
      clearTimeout(leaving)
      this.release?.()
    }
    const mouse = (fn) => ({ pointerType }) => pointerType !== "touch" && fn()
    this.el.addEventListener("pointerenter", mouse(show))
    this.el.addEventListener("pointerleave", mouse(() => (leaving = setTimeout(hide, CROSS))))
    button.addEventListener("focus", show)
    this.el.addEventListener("focusout", ({ relatedTarget }) => this.el.contains(relatedTarget) || this.el.querySelector(":hover") || hide())
    // The browser closes it on a press outside, and this is one.
    button.addEventListener("click", show)
    diff.addEventListener("toggle", ({ newState }) => {
      button.setAttribute("aria-expanded", newState === "open")
      if (newState !== "open") hide()
    })
  },
  destroyed() {
    this.release?.()
  },
}
