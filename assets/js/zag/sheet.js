// LanternUI Sheet on Zag — client state machine + LiveView bridge.
//
// Same `@zag-js/dialog` machine as `modal/1` (shared `dialog.js` wiring),
// behind the unchanged `LanternSheet` hook name. Differences from modal:
// `placement` (the screen edge — CSS only, the machine has no such prop)
// and the slide-out exit: closes play the `data-closing` keyframe for 200ms
// before hiding (reduced-motion users get the instant path, as before).

import { syncLayer } from "../layer.js"
import { LanternDialog, dialogLayoutProps, part } from "./dialog.js"
import { addOpenEvents, applyServerOpen, createZagLiveHook, reportOpen, startOpen } from "./bridge.js"

export class LanternSheet extends LanternDialog {
  constructor(el, props) {
    super(el, props)
    this._closeTimer = undefined
    this.opener = document.activeElement // of one that comes open; otherwise see `onOpenChange`
  }

  render() {
    const backdrop = this.el.querySelector(part("backdrop"))
    if (backdrop) this.spreadProps(backdrop, this.api.getBackdropProps())

    const positioner = this.el.querySelector(part("positioner"))
    if (positioner) this.spreadProps(positioner, this.api.getPositionerProps())

    const content = this.el.querySelector(part("content"))
    if (content) {
      // Slide-out exit: the machine is already closed, but spread
      // `hidden: false` (through the diff, not around it — a direct write
      // would poison spreadProps' prev-attrs map and the final `hidden`
      // would be skipped as unchanged) until the keyframe finishes.
      if (!this.api.open && this._closeTimer !== undefined) {
        this.spreadProps(content, { ...this.contentProps(), hidden: false })
        this.el.setAttribute("data-closing", "")
        // The root stays visible for the slide-out too: the
        // delegate owns root `hidden`, the server only renders it.
        this.el.hidden = false
      } else {
        this.spreadProps(content, this.contentProps())
        if (!this.api.open) this.el.removeAttribute("data-closing")
        this.el.hidden = !this.api.open
      }
    } else {
      this.el.hidden = !this.api.open
    }

    const closeTrigger = this.el.querySelector(part("close-trigger"))
    if (closeTrigger) this.spreadProps(closeTrigger, this.api.getCloseTriggerProps())

    syncLayer(this.el, !this.el.hidden)
  }

  // Base `Component.destroy` is an instance field (not a prototype method),
  // so it cannot be super-called — inline its logic after clearing ours.
  destroy = () => {
    clearTimeout(this._closeTimer)
    this._closeTimer = undefined
    this.el.removeAttribute("data-loading")
    this.el.removeAttribute("data-closing")
    this.unsubscribe?.()
    this.unsubscribe = undefined
    this.clearSpreadPropsCleanups()
    this.machine.stop()
  }
}

export const LanternZagSheet = createZagLiveHook({
  key: "sheet",
  controlledKeys: ["open"],

  mount(hook, registries) {
    const { el } = hook
    const component = new LanternSheet(el, {
      ...dialogLayoutProps(el),
      ...startOpen(el),
      onOpenChange: (details) => {
        clearTimeout(component._closeTimer)
        component._closeTimer = undefined
        const byPerson = reportOpen(hook, details)
        // Zag brings the focus back only when it trapped it.
        if (details.open) component.opener = document.activeElement
        else if (el.dataset.modal === "false" && el.contains(document.activeElement)) component.opener?.focus()
        if (details.open || !byPerson || el.hidden) return
        if (window.matchMedia?.("(prefers-reduced-motion: reduce)").matches) return
        component._closeTimer = setTimeout(() => {
          component._closeTimer = undefined
          component.render()
        }, 200)
      },
    })
    el.__lanternSheet = component
    addOpenEvents(registries, el, component)
    return component
  },

  update(hook, sheet) {
    applyServerOpen(hook, sheet)
    sheet.updateProps(dialogLayoutProps(hook.el))
    sheet.render()
    hook.el.removeAttribute("data-loading")
  },
})
