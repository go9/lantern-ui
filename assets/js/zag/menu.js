// LanternUI Menu on Zag — client state machine + LiveView bridge.
//
// Serves `dropdown/1` (`LanternDropdown`) and `menu/1` (`LanternMenu`)
// behind their unchanged hook names. Follows the merged select prototype
// (`zag/select.js`): the hook root carries `data-zag`, Zag anatomy
// (`data-scope="menu"` + `data-part`) lives under it, and the machine owns
// open state, arrow-key/Home/End navigation, typeahead, and positioning
// (Zag's internal popper — the legacy `trackPosition` path is only the
// non-Zag fallback).
//
// Kept contracts: a menu keeps `role="menu"` (a popover is the surface
// sibling that must NOT be a menu); any `[role="menuitem"]` click closes;
// Escape/outside-click dismisses with focus return. Items are found by DOM
// (`[role^="menuitem"]` inside the content — headers, separators, and
// custom blocks are skipped by Zag itself), so heterogeneous item lists
// (links, buttons, custom) need no item JSON.
//
// Two modes, inferred from attrs (public attrs otherwise unchanged):
//   * client (default) — Zag owns open state from `data-default-value`.
//   * server-driven (`controlled`) — the server value (`data-value`) is
//     truth; opens flow out through `on_change`, patches flow in.

import { connect, machine } from "@zag-js/menu"
import {
  Component,
  VanillaMachine,
  canPushEvent,
  createZagLiveHook,
  getBoolean,
  getDir,
  getString,
  idMatches,
  notifyChange,
  parseDatasetBoolean,
  readBooleanControlledZagProps,
  readPayloadId,
  readUpdatedServerBoolean,
} from "./bridge.js"

import { floating, markLayerPositioned, prepareLayerPositioning, syncLayer } from "../layer.js"
const SCOPE = "menu"

const part = (name) => `[data-scope="${SCOPE}"][data-part="${name}"]`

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
    for (const item of this.items()) {
      const value = item.dataset.value || item.id || `item-${(this.lastItem = (this.lastItem ?? 0) + 1)}`
      // The server says what is disabled. Zag only needs the mark to skip the item, and would
      // keep its own copy after the server enables it.
      if ("disabled" in item) item.toggleAttribute("data-disabled", item.disabled)
      const disabled = item.hasAttribute("data-disabled")
      const { id, "aria-disabled": _aria, "data-disabled": _data, ...props } =
        this.api.getItemProps({ value, disabled })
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

// ---------------------------------------------------------------------------
// Hook wiring
// ---------------------------------------------------------------------------

function serverOpenKey(el) {
  return String(parseDatasetBoolean(el.dataset.value) ?? false)
}

function menuLayoutProps(el) {
  const props = {
    id: el.id,
    disabled: getBoolean(el, "disabled"),
    dir: getDir(el),
    positioning: floating({
      placement: getString(el, "placement") || "bottom-start",
      onPositioned: (details) => markLayerPositioned(el.querySelector(part("positioner")), details),
    }),
  }
  const triggerId = getString(el, "triggerId")
  const contentId = getString(el, "contentId")
  if (triggerId || contentId) {
    props.ids = {}
    if (triggerId) props.ids.trigger = triggerId
    if (contentId) props.ids.content = contentId
  }
  return props
}

function createOnOpenChange(getEl, pushEvent, canPush) {
  return (details) => {
    const el = getEl()
    const open = !!details.open

    // Controlled mode: a change that already matches the server value is an
    // echo of our own patch — do not re-notify.
    if (getBoolean(el, "controlled") && String(open) === serverOpenKey(el)) return

    notifyChange({
      el,
      canPushServer: canPush(),
      pushEvent,
      payload: { id: el.id, open },
      serverEventName: getString(el, "onChange"),
      clientEventName: getString(el, "onChangeClient"),
    })
  }
}

function wireMenuHook(key, componentKey, setEvent) {
  return createZagLiveHook({
    key,
    controlledKeys: ["value"],

    mount(hook, { dom, server }) {
      const el = hook.el
      const pushEvent = hook.pushEvent.bind(hook)
      const canPush = () => canPushEvent(hook.liveSocket)

      const component = new LanternMenuMachine(el, {
        ...menuLayoutProps(el),
        onOpenChange: createOnOpenChange(() => hook.el, pushEvent, canPush),
        ...readBooleanControlledZagProps(el, "open", "defaultOpen"),
      })
      el[componentKey] = component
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

      // Controlled machines ignore api.setOpen (the prop is truth).
      const applyOpen = (open) => {
        if (getBoolean(el, "controlled")) {
          component.updateProps({ ...menuLayoutProps(el), open })
        } else {
          component.api.setOpen(open)
        }
      }

      // Legacy parity: any menuitem click closes (links navigate, buttons
      // fire phx-click — the machine also closes on select; this covers
      // items Zag does not track).
      dom.add("click", (event) => {
        const item = event.target?.closest?.('[role="menuitem"]')
        if (item && el.contains(item) && component.api.open) applyOpen(false)
      })

      dom.add(setEvent, (event) => {
        if (typeof event.detail?.open === "boolean") applyOpen(event.detail.open)
      })

      server.add(setEvent, (payload) => {
        if (!idMatches(el.id, readPayloadId(payload))) return
        if (typeof payload?.open === "boolean") applyOpen(payload.open)
      })

      return component
    },

    update(hook, menu) {
      const openPatch = readUpdatedServerBoolean(hook.el, hook.beforeAttrs, "open")

      menu.updateProps({
        ...menuLayoutProps(hook.el),
        ...(openPatch.open !== undefined ? { open: openPatch.open } : {}),
      })

      // Always re-render: a morph may have reset Zag-written attributes
      // while the machine holds newer client state.
      menu.render()
      hook.el.removeAttribute("data-loading")
    },
  })
}

export const LanternZagDropdown = wireMenuHook("dropdown", "__lanternDropdown", "lantern:menu:set-open")
export const LanternZagMenu = wireMenuHook("menu", "__lanternMenu", "lantern:menu:set-open")
