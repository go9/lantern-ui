// LanternUI Dropdown on Zag: client state machine + LiveView bridge, for `dropdown/1`.
//
// The machine owns the open state, the arrow keys, Home, End, typing the first letters and the
// position. The items are found in the DOM by their role, so links, buttons and anything between
// them need no data. The focus stays on the list, which names the marked item in
// `aria-activedescendant`.

import { connect, machine } from "@zag-js/menu"
import {
  Component,
  VanillaMachine,
  createZagLiveHook,
  getDir,
  getString,
  idMatches,
  readPayloadId,
} from "./bridge.js"
import { floating, markLayerPositioned, prepareLayerPositioning, syncLayer } from "../layer.js"

const part = (name) => `[data-scope="menu"][data-part="${name}"]`

export class LanternMenuMachine extends Component {
  initMachine(props) {
    const zag = new VanillaMachine(machine, props)
    // Zag looks for an item as `<menu id>/<value>`. One with an id of its own keeps that id:
    // LiveView finds it by the id, and empties an item it cannot find.
    const { getById } = zag.scope
    zag.scope.getById = (id) =>
      getById(id) ?? this.items().find((item) => id === `${this.el.id}/${item.dataset.value}`)
    return zag
  }

  initApi() {
    return this.zagConnect(connect)
  }

  /** The items of this list, not of a menu inside it. */
  items() {
    const content = this.el.querySelector(part("content"))
    return [...content.querySelectorAll('[role^="menuitem"]')].filter((item) => item.closest(part("content")) === content)
  }

  applyItemProps() {
    const items = this.items().map((item) => [item, getComputedStyle(item).display === "none"])
    for (const [item, hidden] of items) {
      const value = item.dataset.value || item.id || `item-${(this.lastItem = (this.lastItem ?? 0) + 1)}`
      // The server says what is disabled. Zag only needs the mark to skip the item, and would
      // keep its own copy after the server enables it.
      // CSS may hide an item, as in the action bar. A link says it in ARIA; one with a
      // reason to read (`data-keep-open`) can be reached.
      item.toggleAttribute("data-disabled", hidden || item.disabled || item.matches("a[aria-disabled=true]:not([data-keep-open])"))
      const disabled = item.hasAttribute("data-disabled")
      const closeOnSelect = !item.hasAttribute("data-keep-open")
      const { id, role, "aria-disabled": _aria, "data-disabled": _data, ...props } =
        this.api.getItemProps({ value, disabled, closeOnSelect })
      const ownId = this.spreads.get(item)?.ownId ?? !item.id
      this.spreadProps(item, ownId ? { ...props, id } : props)
    }
  }

  render() {
    const trigger = this.el.querySelector(part("trigger"))
    if (trigger) this.spreadTrigger(trigger, this.api.getTriggerProps())

    const positioner = this.el.querySelector(part("positioner"))
    if (positioner) {
      syncLayer(positioner, this.api.open, { positionBeforeReveal: true })
      this.spreadProps(positioner, this.api.getPositionerProps())
    }

    const content = this.el.querySelector(part("content"))
    if (content) {
      this.applyItemProps()
      const { "aria-activedescendant": active, ...props } = this.api.getContentProps()
      const item = active && this.machine.scope.getById(active)
      this.spreadProps(content, { ...props, "aria-activedescendant": item?.id })
    }
  }
}

const menuProps = (el) => ({
  id: el.id,
  dir: getDir(el),
  positioning: floating({
    placement: getString(el, "placement") || "bottom-start",
    onPositioned: (details) => markLayerPositioned(el.querySelector(part("positioner")), details),
  }),
})

export const LanternZagDropdown = createZagLiveHook({
  key: "dropdown",

  mount({ el }, { dom, server }) {
    const component = new LanternMenuMachine(el, menuProps(el))
    el.__lanternDropdown = component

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

    // Zag closes only after an item it knows. This one may be newer than the last render.
    dom.add("click", (event) => {
      const item = event.target?.closest?.('[role^="menuitem"]:not([data-keep-open])')
      if (item && el.contains(item) && component.api.open) component.api.setOpen(false)
    })

    const setOpen = (detail) => typeof detail?.open === "boolean" && component.api.setOpen(detail.open)
    dom.add("lantern:menu:set-open", (event) => setOpen(event.detail))
    server.add("lantern:menu:set-open", (payload) => idMatches(el.id, readPayloadId(payload)) && setOpen(payload))

    return component
  },

  update({ el }, menu) {
    menu.updateProps(menuProps(el))
    // Always re-render: a morph may have reset Zag-written attributes
    // while the machine holds newer client state.
    menu.render()
    el.removeAttribute("data-loading")
  },
})
