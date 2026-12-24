// LanternUI Tooltip on Zag. The machine owns the open state, the hover and focus timing and the
// position; the server owns the text. See `bridge.js` for the hook.

import { setInteractionModality } from "@zag-js/focus-visible"
import { connect, machine } from "@zag-js/tooltip"
import { Component, VanillaMachine, createZagLiveHook, getDir, getNumber, getString } from "./bridge.js"
import { floating, syncLayer } from "../layer.js"

// After a tap Safari moves the focus once more by itself, which Zag takes for a screen reader. Then
// a popover that puts the focus on its first button would show the tip of that button too.
const clicked = ({ detail }) => detail && setInteractionModality("pointer")

const part = (name) => `[data-scope="tooltip"][data-part="${name}"]`

const CONTROL =
  ["button", "input", "select", "textarea"].map((tag) => `${tag}:not(:disabled)`).join() +
  ', a[href], summary, [tabindex]:not([tabindex="-1"])'

/** `value={nil}`: then there is nothing to show. */
const isEmpty = (el) => {
  const content = el.querySelector(part("content"))
  return !content.childElementCount && !content.textContent.trim()
}

export class LanternTooltip extends Component {
  initMachine(props) {
    return new VanillaMachine(machine, props)
  }

  initApi() {
    return this.zagConnect(connect)
  }

  render() {
    const [trigger, positioner, content] = ["trigger", "positioner", "content"].map((name) =>
      this.el.querySelector(part(name))
    )
    const { "aria-describedby": _onlyWhileOpen, ...props } = this.api.getTriggerProps()
    this.spreadProps(trigger, props)
    this.spreadProps(positioner, this.api.getPositionerProps())
    syncLayer(positioner, this.api.open)
    this.spreadProps(content, this.api.getContentProps())
    this.describe(trigger, content)
  }

  /**
   * One tab stop, and it has the description. That is the control inside; around plain text or
   * a disabled control, which take no focus, it is the wrapper.
   */
  describe(trigger, content) {
    const control = trigger.querySelector(CONTROL)
    if (control) trigger.removeAttribute("aria-describedby")
    if (control || isEmpty(this.el)) trigger.removeAttribute("tabindex")
    else trigger.setAttribute("tabindex", "0")

    const target = control || trigger
    const ids = (target.getAttribute("aria-describedby") || "").split(" ").filter((id) => id && id !== content.id)
    // An icon button shows its own name as the tip: nobody needs to hear that twice.
    if (!isEmpty(this.el) && target.getAttribute("aria-label") !== content.textContent.trim()) ids.push(content.id)
    if (ids.length) target.setAttribute("aria-describedby", ids.join(" "))
    else target.removeAttribute("aria-describedby")
  }
}

/** A finger has no hover. Around something that a tap does nothing with, the tap shows the hint. */
const onTap = (el, tooltip) => {
  let opens
  const away = ({ target }) => el.contains(target) || tooltip.api.setOpen(false)
  // Before Zag, which closes an open one here.
  el.addEventListener("pointerdown", (e) => (opens = e.pointerType !== "mouse" && !tooltip.api.open), true)
  el.addEventListener("click", () => {
    if (!opens || !el.querySelector(part("trigger")).hasAttribute("tabindex")) return
    tooltip.api.setOpen(true)
    document.addEventListener("pointerdown", away, { capture: true, once: true })
  })
}

const tooltipProps = (el) => ({
  id: el.id,
  openDelay: getNumber(el, "delay") ?? 200,
  closeDelay: 0,
  disabled: isEmpty(el),
  dir: getDir(el),
  positioning: floating({ placement: getString(el, "placement") || "top", fitViewport: false }),
})

export const LanternZagTooltip = createZagLiveHook({
  key: "tooltip",

  mount({ el }) {
    document.addEventListener("click", clicked, true) // the same function, so once for all
    el.__lanternTooltip = new LanternTooltip(el, tooltipProps(el))
    onTap(el, el.__lanternTooltip)
    return el.__lanternTooltip
  },

  update({ el }, tooltip) {
    tooltip.updateProps(tooltipProps(el))
    // Disabled, it no longer hears the pointer leave, and would skip the next hover.
    if (isEmpty(el)) tooltip.machine.send({ type: "pointer.leave" })
    tooltip.render()
  },
})
