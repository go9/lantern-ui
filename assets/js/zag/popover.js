// LanternUI Popover on Zag — client state machine + LiveView bridge.
//
// The machine owns the open state, the focus return, Escape and a click outside.
//
// A popover is a *surface*, not a menu: it keeps `role="dialog"` (never
// `role="menu"`) and clicking inside does not close it, so panels holding
// form fields stay usable.
//
// Open and closed is the same for every popup: see `bridge.js`.

import { connect, machine } from "@zag-js/popover"
import {
  Component,
  VanillaMachine,
  addOpenEvents,
  applyServerOpen,
  createZagLiveHook,
  getBoolean,
  getDir,
  getString,
  idMatches,
  readPayloadId,
  reportOpen,
  startOpen,
} from "./bridge.js"

import { floating, markLayerPositioned, prepareLayerPositioning, syncLayer } from "../layer.js"

const part = (name) => `[data-scope="popover"][data-part="${name}"]`

export class LanternPopover extends Component {
  constructor(el, props) {
    super(el, props)
    this._closeTimer = undefined
  }

  initMachine(props) {
    return new VanillaMachine(machine, props)
  }

  initApi() {
    return this.zagConnect(connect)
  }

  render() {
    const trigger = this.el.querySelector(part("trigger"))
    if (trigger) this.spreadTrigger(trigger, this.api.getTriggerProps())

    const closing = !this.api.open && this._closeTimer !== undefined

    const positioner = this.el.querySelector(part("positioner"))
    if (positioner) {
      syncLayer(positioner, this.api.open || closing, { positionBeforeReveal: true })
      this.spreadProps(positioner, this.api.getPositionerProps())
    }

    const content = this.el.querySelector(part("content"))
    if (content) {
      // The server names the panel after its button. Zag looks for a title that is not there.
      const { "aria-labelledby": _title, "aria-describedby": _text, ...props } = this.api.getContentProps()
      // Keep the panel painted through the fade+scale exit (same hidden:false
      // spread trick as sheet — a direct write would poison spreadProps).
      if (closing) {
        this.spreadProps(content, { ...props, hidden: false })
        this.el.setAttribute("data-closing", "")
      } else {
        this.spreadProps(content, props)
        if (!this.api.open) this.el.removeAttribute("data-closing")
      }
    }
  }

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

function popoverCloseMs(el) {
  if (!el || typeof getComputedStyle !== "function") return 150
  const raw = getComputedStyle(el).getPropertyValue("--lantern-duration").trim()
  if (!raw) return 150
  const n = Number.parseFloat(raw)
  if (!Number.isFinite(n)) return 150
  if (raw.endsWith("ms")) return n
  if (raw.endsWith("s")) return n * 1000
  return n
}

// ---------------------------------------------------------------------------
// Hook wiring
// ---------------------------------------------------------------------------

function popoverLayoutProps(el) {
  return {
    id: el.id,
    modal: getBoolean(el, "modal"),
    dir: getDir(el),
    positioning: floating({
      placement: getString(el, "placement") || "bottom-start",
      onPositioned: (details) => markLayerPositioned(el.querySelector(part("positioner")), details),
    }),
  }
}

export const LanternZagPopover = createZagLiveHook({
  key: "popover",
  controlledKeys: ["open"],

  mount(hook, registries) {
    const { el } = hook
    const component = new LanternPopover(el, {
      ...popoverLayoutProps(el),
      ...startOpen(el),
      onOpenChange: (details) => {
        clearTimeout(component._closeTimer)
        component._closeTimer = undefined
        const byPerson = reportOpen(hook, details)
        if (details.open) return el.removeAttribute("data-closing")
        component.focused = undefined
        const content = el.querySelector(part("content"))
        const ms = popoverCloseMs(content || el)
        if (!byPerson || ms <= 0 || !content || content.hidden) return
        if (window.matchMedia?.("(prefers-reduced-motion: reduce)")?.matches) return
        component._closeTimer = setTimeout(() => {
          component._closeTimer = undefined
          component.render()
        }, ms)
      },
    })
    el.__lanternPopover = component

    const { dom, server } = registries
    const prepareOpen = (event) => {
      const trigger = event.target?.closest?.(part("trigger"))
      if (trigger && el.contains(trigger) && !component.api.open) {
        prepareLayerPositioning(el.querySelector(part("positioner")))
      }
    }
    dom.add("pointerdown", prepareOpen, true)
    dom.add("keydown", (event) => {
      if (["Enter", " ", "ArrowDown"].includes(event.key)) prepareOpen(event)
    }, true)

    dom.add("focusin", (event) => {
      if (component.api.open) component.focused = event.target
    })

    addOpenEvents(registries, el, component)
    // The event of 0.12 and before.
    const setOpen = (detail) => typeof detail?.open === "boolean" && component.api.setOpen(detail.open)
    dom.add("lantern:popover:set-open", (event) => setOpen(event.detail))
    server.add("lantern:popover:set-open", (payload) => idMatches(el.id, readPayloadId(payload)) && setOpen(payload))

    return component
  },

  update(hook, popover) {
    applyServerOpen(hook, popover)
    popover.updateProps(popoverLayoutProps(hook.el))
    // Always re-render: a morph may have reset Zag-written attributes while
    // the machine holds newer client state.
    popover.render()
    // Something added in front of an open popover makes the patch move it, and what moves loses the focus.
    const { focused } = popover
    if (popover.api.open && document.activeElement === document.body && hook.el.contains(focused)) {
      focused.focus({ preventScroll: true })
    }
    hook.el.removeAttribute("data-loading")
  },
})
