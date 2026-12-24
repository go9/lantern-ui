// LanternUI Tabs on Zag — client state machine + LiveView bridge.
//
// Serves `tabs_list/1` (both `segmented` and `underline` variants) behind
// the unchanged `LanternTabs` hook name. Follows the merged select
// prototype (`zag/select.js`): hooked lists carry `data-zag`, Zag anatomy
// (`data-scope="tabs"` + `data-part`) lives under them, and the machine
// owns the value, roving tabindex, and arrow-key/Home/End navigation.
// Styling stays `lui-*` tokens.
//
// Patch/navigate/URL stay the source of truth: the machine never
// intercepts activation — link tabs navigate and button tabs fire
// `phx-click` natively (Zag sends no preventDefault on trigger click).
// Keyboard uses the manual model: arrows move focus + highlight,
// Enter/Space/click activates natively. (Legacy clicked on arrows; the
// manual model matches APG tabs and keeps every tab operable.)
//
// Panels (`tabs_panel`) render server-side only when active and sit next to
// the list, so the hook ties the open panel to its tab and drops the
// dangling `aria-controls` of the others.
//
// Two modes, inferred from attrs (public attrs otherwise unchanged):
//   * client (default, no `active_tab`) — Zag owns the value from
//     `data-default-value`.
//   * server-driven (`active_tab` present) — the server
//     value is truth; selections flow out through `on_change`, patches
//     flow in. `role="radiogroup"` lists stay on the legacy keyboard path
//     (Zag's tab machine queries `role=tab`).

import { connect, machine } from "@zag-js/tabs"
import {
  Component,
  VanillaMachine,
  canPushEvent,
  createZagLiveHook,
  getDir,
  getString,
  idMatches,
  notifyChange,
  readPayloadId,
} from "./bridge.js"
import { showOpenTab } from "../show_open_tab.js"

const SCOPE = "tabs"

const part = (name) => `[data-scope="${SCOPE}"][data-part="${name}"]`

export class LanternTabsMachine extends Component {
  initMachine(props) {
    return new VanillaMachine(machine, props)
  }

  initApi() {
    return this.zagConnect(connect)
  }

  /** `tabs/1` with `panel`: all panels are on the page, and nobody asks the server. */
  get inBrowser() {
    return this.el.dataset.defaultValue !== undefined
  }

  /** The list is the hook root itself (single div, both parts). */
  listEl() {
    return this.el.querySelector(part("list")) ?? this.el
  }

  /** Triggers owned by THIS root (nearest data-zag ancestor is this element). */
  ownedTriggers() {
    return [...this.el.querySelectorAll(`${part("trigger")}[data-value]`)].filter(
      (trigger) => trigger.closest("[data-zag]") === this.el
    )
  }

  /** Overridden at mount with the hook's sticky setter, so a patch keeps it. */
  setSticky(node, name, value) {
    node.setAttribute(name, value)
  }

  applyTriggerProps() {
    // Panels are siblings of the list, so look in the surrounding `tabs/1`.
    const root = this.el.closest(".lui-tabs")
    const panels = [...(root ?? this.el.parentElement).querySelectorAll(part("content"))].filter(
      (panel) => panel.closest(".lui-tabs") === root
    )

    for (const trigger of this.ownedTriggers()) {
      const value = trigger.dataset.value ?? ""
      const disabled = trigger.hasAttribute("data-disabled-item")
      this.spreadProps(trigger, this.api.getTriggerProps({ value, disabled }))

      // Panels render server-side only when active: tie the open one to its
      // tab, and drop the reference to a panel that is not there.
      const panel = panels.find((node) => node.dataset.value === value)
      if (!panel) {
        trigger.removeAttribute("aria-controls")
        continue
      }
      // A morph can reuse the node for another tab: replace the id we set.
      if (!panel.id || panel.id.startsWith("tabs:")) {
        this.setSticky(panel, "id", this.api.getContentProps({ value }).id)
      }
      this.setSticky(panel, "aria-labelledby", trigger.id)
      trigger.setAttribute("aria-controls", panel.id)

      if (!this.inBrowser) continue
      const selected = value === this.api.value
      panel.hidden = !selected
      trigger.classList.toggle("lui-tab-active", selected)
      trigger.classList.toggle("lui-segmented-item-active", selected && trigger.matches(".lui-segmented-item"))
    }
  }

  render() {
    // The hook root is both the Zag root and the list (single div): spread
    // both, keeping the stable server id for each role so server pushes
    // (matched on `el.id`) keep working.
    this.spreadProps(this.el, this.api.getRootProps())
    const list = this.el.querySelector(part("list")) ?? this.el
    this.spreadProps(list, this.api.getListProps())
    this.applyTriggerProps()
  }
}

// ---------------------------------------------------------------------------
// Hook wiring
// ---------------------------------------------------------------------------

function tabsLayoutProps(el) {
  return {
    id: el.id,
    activationMode: el.dataset.defaultValue === undefined ? "manual" : "automatic",
    // Links navigate on their own click. Zag's default clicks a selected link
    // again, which loaded the whole page after the patch.
    navigate() {},
    dir: getDir(el),
    orientation: "horizontal",
    ids: { root: el.id, list: el.id },
  }
}

const serverValue = (el) => el.dataset.activeTab ?? null

/** Server-driven when the server names a tab. */
const isControlled = (el) => el.dataset.activeTab !== undefined

function createOnValueChange(getEl, pushEvent, canPush) {
  return (details) => {
    const el = getEl()
    const value = details.value ?? null

    // A change that already matches the server value is an echo of our own
    // patch — do not re-notify. (Link/button activation itself proceeds
    // natively; this is only the fan-out.)
    if ((serverValue(el) ?? null) === (value ?? null) && serverValue(el) !== null) return

    notifyChange({
      el,
      canPushServer: canPush(),
      pushEvent,
      payload: { id: el.id, value },
      serverEventName: getString(el, "onChange"),
      clientEventName: getString(el, "onChangeClient"),
    })
  }
}

export const LanternZagTabs = createZagLiveHook({
  key: "tabs",
  controlledKeys: ["activeTab"],

  mount(hook, { dom, server }) {
    const el = hook.el
    const pushEvent = hook.pushEvent.bind(hook)
    const canPush = () => canPushEvent(hook.liveSocket)

    const controlled = isControlled(el)
    const initial = serverValue(el) ?? el.dataset.defaultValue ?? null
    const component = new LanternTabsMachine(el, {
      ...tabsLayoutProps(el),
      onValueChange: createOnValueChange(() => hook.el, pushEvent, canPush),
      ...(controlled
        ? initial === null
          ? {}
          : { value: initial }
        : initial === null
          ? {}
          : { defaultValue: initial }),
    })
    el.__lanternTabs = component

    let js = null
    try {
      js = hook.js?.()
    } catch (_) {}
    if (js) component.setSticky = (node, name, value) => js.setAttribute(node, name, value)

    // Controlled machines ignore api.setValue (the prop is truth), so
    // route programmatic sets through updateProps there.
    const applyValue = (value) => {
      if (isControlled(el)) component.updateProps({ ...tabsLayoutProps(el), value })
      else component.api.setValue(value)
    }

    // A tab with `on_close`: Delete presses its cross, and the focus goes to the tab that takes its place.
    const closeOf = (target) => target.closest?.(".lui-tab-closable")?.querySelector(".lui-tab-close")
    dom.add("keydown", (event) => {
      if (event.key === "Delete" && event.target.matches("[role=tab]")) closeOf(event.target)?.click()
    })
    dom.add("click", (event) => {
      if (!event.target.closest(".lui-tab-close")) return
      const tabs = component.ownedTriggers()
      const index = tabs.findIndex((tab) => closeOf(tab) === closeOf(event.target))
      component.closing = { index, count: tabs.length }
    })

    dom.add("lantern:tabs:set-value", (event) => {
      if (event.detail?.value !== undefined) applyValue(event.detail.value)
    })

    server.add("lantern:tabs:set-value", (payload) => {
      if (!idMatches(el.id, readPayloadId(payload))) return
      if (payload?.value !== undefined) applyValue(payload.value)
    })

    // Runs once at the start, and when the row is shown or gets another width.
    component.count = component.ownedTriggers().length
    component.sizes = new ResizeObserver(() => showOpenTab(el))
    component.sizes.observe(el)
    return component
  },

  destroy(_hook, tabs) {
    tabs.sizes.disconnect()
  },

  update(hook, tabs) {
    const el = hook.el

    // Server truth flows in when it CHANGES (patch-does-not-reset for
    // client highlight). Flows through the `value` prop: a controlled
    // machine ignores api.setValue (the prop is truth).
    const was = hook.beforeAttrs?.activeTab
    const now = el.dataset.activeTab
    const patch = {}
    if (now !== undefined && now !== null && now !== "" && (was === undefined ? tabs.api.value == null : now !== was)) {
      patch.value = now
    }
    tabs.updateProps({ ...tabsLayoutProps(el), ...patch })

    // Always re-render: a morph may have reset Zag-written attributes while
    // the machine holds newer client state.
    tabs.render()
    el.removeAttribute("data-loading")

    const left = tabs.ownedTriggers()
    if (now !== was || left.length !== tabs.count) showOpenTab(el)
    tabs.count = left.length
    if (tabs.closing && left.length < tabs.closing.count) {
      ;(left[tabs.closing.index] ?? left.at(-1))?.focus()
      tabs.closing = null
    }
  },
})
