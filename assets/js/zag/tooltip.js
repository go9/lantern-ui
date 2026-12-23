// LanternUI Tooltip on Zag. The machine owns the open state, the hover and focus timing and the
// position; the server owns the text. See `bridge.js` for the hook.

import { connect, machine } from "@zag-js/tooltip"
import { Component, VanillaMachine, createZagLiveHook, getDir, getNumber, getString } from "./bridge.js"
import { floating, syncLayer } from "../layer.js"

const part = (name) => `[data-scope="tooltip"][data-part="${name}"]`

const CONTROL =
  ["button", "input", "select", "textarea"].map((tag) => `${tag}:not(:disabled)`).join() +
  ', a[href], summary, [tabindex]:not([tabindex="-1"])'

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
    if (control) {
      trigger.removeAttribute("tabindex")
      trigger.removeAttribute("aria-describedby")
    } else trigger.setAttribute("tabindex", "0")

    const target = control || trigger
    // An icon button shows its own name as the tip: nobody needs to hear that twice.
    if (target.getAttribute("aria-label") === content.textContent.trim()) return
    const ids = (target.getAttribute("aria-describedby") || "").split(" ").filter(Boolean)
    if (!ids.includes(content.id)) target.setAttribute("aria-describedby", [...ids, content.id].join(" "))
  }
}

const tooltipProps = (el) => ({
  id: el.id,
  openDelay: getNumber(el, "delay") ?? 200,
  closeDelay: 0,
  dir: getDir(el),
  positioning: floating({ placement: getString(el, "placement") || "top", fitViewport: false }),
})

export const LanternZagTooltip = createZagLiveHook({
  key: "tooltip",

  mount: ({ el }) => (el.__lanternTooltip = new LanternTooltip(el, tooltipProps(el))),

  update({ el }, tooltip) {
    tooltip.updateProps(tooltipProps(el))
    tooltip.render()
  },
})
