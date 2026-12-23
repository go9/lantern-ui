// LanternUI Accordion on Zag — client state machine + LiveView bridge.
//
// Follows the merged select prototype (`zag/select.js`): the hook root IS
// the Zag root (`data-scope="accordion"` + `data-part="root"`), items carry
// Zag anatomy, and the machine owns expanded state, single/multiple-open
// enforcement, and arrow-key navigation. Styling stays `lui-*` tokens.
//
// Item identity is the stable server-rendered item id (trigger
// `<id>-trigger`, panel `<id>-panel` keep working, so ARIA idrefs survive
// patches). Nested accordions stay isolated: item props apply only to items
// owned by this root. Panels remain in the DOM and use `hidden` when
// collapsed, as before.
//
// What the server says is open (`data-value` on the root, else `data-expanded`
// on the items) is where the machine starts. When that changes it wins; until
// then, what the person did stays.

import { connect, machine } from "@zag-js/accordion"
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
  parseDatasetValueList,
  readPayloadId,
} from "./bridge.js"

const SCOPE = "accordion"

const part = (name) => `[data-scope="${SCOPE}"][data-part="${name}"]`

/** Items owned by THIS root (nearest data-zag ancestor is this element). */
const ownedItems = (el) =>
  [...el.querySelectorAll(part("item"))].filter((item) => item.closest("[data-zag]") === el)

export class LanternAccordion extends Component {
  constructor(el, props) {
    super(el, props)
    this._guardClick = null
  }

  initMachine(props) {
    return new VanillaMachine(machine, props)
  }

  initApi() {
    return this.zagConnect(connect)
  }

  applyItemProps() {
    for (const itemEl of ownedItems(this.el)) {
      const value = itemEl.dataset.value
      if (!value) continue
      const disabled =
        itemEl.hasAttribute("data-disabled-item") ||
        itemEl.querySelector(part("item-trigger"))?.disabled === true

      this.spreadProps(itemEl, this.api.getItemProps({ value, disabled }))

      const trigger = itemEl.querySelector(part("item-trigger"))
      if (trigger && trigger.closest("[data-zag]") === this.el) {
        this.spreadProps(trigger, this.api.getItemTriggerProps({ value, disabled }))
      }

      const content = itemEl.querySelector(part("item-content"))
      if (content && content.closest("[data-zag]") === this.el) {
        this.spreadProps(content, this.api.getItemContentProps({ value }))
      }
    }
  }

  render() {
    const root = this.el
    this.spreadProps(root, this.api.getRootProps())
    this.applyItemProps()
    this.syncOperability()
  }

  /**
   * Legacy parity (`prevent_all_closed`): the lone expanded trigger is
   * marked inoperable so assistive tech announces it cannot be closed.
   * Zag blocks the collapse itself via `collapsible: false`; the marker
   * is ours to maintain.
   */
  syncOperability() {
    const triggers = ownedItems(this.el).map((item) =>
      item.querySelector(part("item-trigger"))
    )
    const openValues = new Set(this.api.value ?? [])
    const open = triggers.filter((trigger) => {
      const item = trigger?.closest(part("item"))
      return item && openValues.has(item.dataset.value)
    })
    const inoperable =
      getBoolean(this.el, "preventAllClosed") && open.length === 1 ? open[0] : null
    for (const trigger of triggers) {
      if (!trigger) continue
      if (trigger === inoperable) trigger.setAttribute("aria-disabled", "true")
      else trigger.removeAttribute("aria-disabled")
    }
  }
}

// ---------------------------------------------------------------------------
// Hook wiring
// ---------------------------------------------------------------------------

const same = (a, b) => JSON.stringify([...a].sort()) === JSON.stringify([...b].sort())

/** Ids of the items the server says are open. */
function serverValue(el) {
  if (el.dataset.value !== undefined) return parseDatasetValueList(el.dataset.value)
  return ownedItems(el).filter((item) => "expanded" in item.dataset).map((item) => item.dataset.value)
}

/** What is open after a patch: only what the server changed moves. */
function patchedValue(accordion) {
  const { el, serverOpen: was, api } = accordion
  const now = (accordion.serverOpen = serverValue(el))
  if (same(was, now)) return api.value
  if (el.dataset.value !== undefined) return now
  const opened = now.filter((id) => !was.includes(id))
  const kept = api.value.filter((id) => now.includes(id) || !was.includes(id))
  return opened.length && !getBoolean(el, "multiple") ? opened.slice(-1) : [...new Set([...kept, ...opened])]
}

function accordionLayoutProps(el) {
  return {
    id: el.id,
    multiple: getBoolean(el, "multiple"),
    collapsible: !getBoolean(el, "preventAllClosed"),
    disabled: getBoolean(el, "disabled"),
    dir: getDir(el),
    ids: {
      // The hook root id and the server-rendered item/trigger/panel ids
      // are stable across patches — keep them so ARIA idrefs survive.
      root: el.id,
      item: (value) => value,
      itemTrigger: (value) => `${value}-trigger`,
      itemContent: (value) => `${value}-panel`,
    },
  }
}

export const LanternZagAccordion = createZagLiveHook({
  key: "accordion",

  destroy(hook, accordion) {
    if (accordion?._guardClick) hook.el.removeEventListener("click", accordion._guardClick, true)
  },

  mount(hook, { dom, server }) {
    const el = hook.el
    const pushEvent = hook.pushEvent.bind(hook)
    const canPush = () => canPushEvent(hook.liveSocket)

    const defaultValue = serverValue(el)
    const component = new LanternAccordion(el, {
      ...accordionLayoutProps(el),
      defaultValue,
      onValueChange: ({ value }) => {
        const byServer = component.fromServer && same(value, component.fromServer)
        component.fromServer = null
        if (byServer) return
        notifyChange({
          el,
          canPushServer: canPush(),
          pushEvent,
          payload: { id: el.id, value },
          serverEventName: getString(el, "onChange"),
          clientEventName: getString(el, "onChangeClient"),
        })
      },
    })
    component.serverOpen = defaultValue
    el.__lanternAccordion = component

    // Legacy parity (`prevent_all_closed` in multiple mode): Zag's
    // `collapsible: false` yields to `multiple`, so the lone expanded
    // trigger (marked inoperable by render) is stopped at capture before
    // the machine sees the click. Keyboard activation funnels through the
    // same native click.
    const guardClick = (event) => {
      const trigger = event.target?.closest?.(part("item-trigger"))
      if (!trigger || !el.contains(trigger)) return
      if (trigger.getAttribute("aria-disabled") === "true") {
        event.preventDefault()
        event.stopPropagation()
      }
    }
    el.addEventListener("click", guardClick, true)
    component._guardClick = guardClick

    const applyValue = (value) => component.api.setValue(value.map(String))

    dom.add("lantern:accordion:set-value", (event) => {
      if (Array.isArray(event.detail?.value)) {
        applyValue(event.detail.value)
      }
    })

    server.add("lantern:accordion:set-value", (payload) => {
      if (!idMatches(el.id, readPayloadId(payload))) return
      if (Array.isArray(payload?.value)) applyValue(payload.value)
    })

    return component
  },

  update(hook, accordion) {
    accordion.updateProps(accordionLayoutProps(hook.el))

    const value = patchedValue(accordion)
    if (!same(value, accordion.api.value)) {
      accordion.fromServer = value
      accordion.api.setValue(value)
    }

    // Always re-render: a morph may have reset Zag-written attributes while
    // the machine holds newer client state.
    accordion.render()
    hook.el.removeAttribute("data-loading")
  },
})
