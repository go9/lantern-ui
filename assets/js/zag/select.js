// LanternUI Select on Zag — client state machine + LiveView form bridge.
//
// Component class adapted from Corex v0.2.2 `assets/components/select.ts`
// (MIT, © 2025 Netoum.com); hook wiring adapted from Corex
// `assets/hooks/select.ts`. See THIRD_PARTY_NOTICES.md. Lantern differences:
//
// - Groups are only markup, no redirect, no update_trigger flag, no value-input part: the
//   options are read from the server's own markup and the single hidden
//   <select> is the only form control.
// - The button shows the placeholder, the labels, or "N selected" when they do not fit.
// - A search box in the list filters the options (`filter`).
// - The machine owns the value until the server sends another `data-value`.

import { connect, machine, collection } from "@zag-js/select"
import {
  Component,
  VanillaMachine,
  canPushEvent,
  createZagLiveHook,
  datasetKeyChanged,
  getBoolean,
  getDir,
  getString,
  notifyChange,
  parseDatasetValueList,
  readPayloadId,
  syncInputFormAssociation,
} from "./bridge.js"

import { floating, isComposing, markLayerPositioned, prepareLayerPositioning, syncLayer } from "../layer.js"
const SCOPE = "select"

const part = (name) => `[data-scope="${SCOPE}"][data-part="${name}"]`

const itemElements = (el) => [...el.querySelectorAll(part("item"))]

function readItems(el) {
  return itemElements(el).map(({ dataset, textContent }) => ({
    value: dataset.value ?? "",
    label: dataset.label ?? textContent.trim(),
    keywords: dataset.keywords?.split("\n") ?? [],
    disabled: "off" in dataset, // a patch leaves `aria-disabled` to Zag
  }))
}

/** A copy without the names LiveView finds elements by: two with one name, and a patch removes both. */
function copyContent(el) {
  const copy = el.cloneNode(true)
  for (const node of copy.querySelectorAll("*"))
    for (const name of ["id", "phx-hook", "data-phx-id", "data-phx-skip"]) node.removeAttribute(name)
  return copy
}

const itemCollection = (items) =>
  collection({ items, itemToValue: (item) => item.value, itemToString: (item) => item.label })

export class LanternSelect extends Component {
  constructor(el, props) {
    super(el, props)
    this.options = props.collection.items
  }

  get searchInput() {
    return this.el.querySelector('[data-part="search-input"]')
  }

  get query() {
    return this.searchInput?.value.trim().toLowerCase() ?? ""
  }

  /** The options the search leaves, all of them without a search. */
  getCollection() {
    const { query, options = [] } = this
    const found = ({ label, keywords }) => [label.toLowerCase(), ...keywords].some((text) => text.includes(query))
    return itemCollection(query ? options.filter(found) : options)
  }

  /** The marked option is disabled: it is the chosen or the scanned one, or a patch disabled it. */
  get markedOff() {
    return this.options.find((item) => item.value === this.api.highlightedValue)?.disabled
  }

  /** Applies the search and marks the best match: a whole keyword (a scanned code), or the first. */
  filter() {
    const { query } = this
    const items = this.getCollection()
    this.machine.updateProps({ collection: items })
    const best = query && (items.items.find((item) => item.keywords.includes(query)) ?? items.items.find((item) => !item.disabled))
    if (best) this.api.setHighlightValue(best.value)
    else this.api.clearHighlightValue()
    this.render()
  }

  initMachine(props) {
    return new VanillaMachine(machine, props)
  }

  initApi() {
    return this.zagConnect(connect)
  }

  /** Tab goes on from the button, as with a native select, and takes the marked option along. */
  leave(event) {
    const { highlightedValue, multiple } = this.api
    if (highlightedValue != null && !multiple && !this.markedOff) this.api.selectValue(highlightedValue)
    event.stopPropagation() // the list keeps Tab inside
    // A dialog around it may have moved the focus already.
    if (!event.defaultPrevented) this.el.querySelector(part("trigger")).focus()
    // Without this a frame later the button would take the focus back.
    this.machine.service.send({ type: "CLOSE", restoreFocus: false })
  }

  applyItemProps() {
    const found = this.getCollection()
    for (const el of itemElements(this.el)) {
      const item = found.find(el.dataset.value ?? "")
      el.hidden = !item
      if (item) this.spreadProps(el, this.api.getItemProps({ item }))
    }
    const empty = this.el.querySelector(".lui-select-noresults")
    if (empty) empty.hidden = found.size > 0
  }

  updateTriggerText() {
    const text = this.el.querySelector(".lui-select-value")
    const { value } = this.api
    const chosen = this.options.filter((item) => value.includes(item.value))
    // An option with content of its own shows that on the button too.
    const [custom] = chosen.length === 1 ? this.customContent(chosen[0].value) : []
    // The nodes stay while they fit: Safari sends no click when the text under the pointer is replaced
    // between press and release.
    const say = (words) => {
      if (text.childNodes.length === 1 && text.firstChild.nodeType === 3) text.firstChild.data = words
      else text.textContent = words
    }
    if (custom) {
      const copy = copyContent(custom)
      if (copy.innerHTML !== text.innerHTML) text.replaceChildren(...copy.childNodes)
    } else say(chosen.length ? chosen.map((item) => item.label).join(", ") : text.dataset.placeholder)
    text.toggleAttribute("data-empty", !chosen.length)
    if (chosen.length > 1 && text.scrollWidth > text.clientWidth) say(`${chosen.length} selected`)
  }

  customContent(value) {
    const option = itemElements(this.el).find((el) => (el.dataset.value ?? "") === value)
    return option?.querySelectorAll(".lui-select-custom") ?? []
  }

  /** Mirror `values` onto the form control. */
  setHiddenValue(hiddenSelect, values) {
    const wanted = new Set(values.map(String))
    for (const option of hiddenSelect.options) {
      option.selected = wanted.has(option.value) || (option.value === "" && wanted.size === 0)
    }
  }

  render() {
    this.spreadProps(this.el.querySelector(part("root")), this.api.getRootProps())

    const hiddenSelect = this.el.querySelector(part("hidden-select"))
    if (hiddenSelect) {
      // The server's name stays: Zag would drop the `[]` of a multi-select.
      const { name: _name, ...props } = this.api.getHiddenSelectProps()
      this.spreadProps(hiddenSelect, props)
      syncInputFormAssociation(hiddenSelect, this.el)
      this.setHiddenValue(hiddenSelect, this.api.value ?? [])
      syncInputFormAssociation(hiddenSelect, this.el)
    }

    const trigger = this.el.querySelector(part("trigger"))
    // The server says whether the list is a listbox or, with a search box, a dialog.
    const { "aria-haspopup": _popup, ...triggerProps } = this.api.getTriggerProps()
    this.spreadProps(trigger, triggerProps)

    const clear = this.el.querySelector(part("clear-trigger"))
    if (clear) this.spreadProps(clear, { ...this.api.getClearTriggerProps(), hidden: !this.api.value.some(Boolean) })

    const positioner = this.el.querySelector(part("positioner"))
    syncLayer(positioner, this.api.open, { positionBeforeReveal: true })
    this.spreadProps(positioner, this.api.getPositionerProps())

    const search = this.searchInput
    const content = this.api.getContentProps()
    // Focus stays in the search box: it is the tab stop, and it announces the marked option.
    if (search) content.tabIndex = -1
    delete content["aria-labelledby"] // it names a label that is not there; the server gave an aria-label
    this.spreadProps(this.el.querySelector(part("content")), content)
    if (search && content["data-activedescendant"]) search.setAttribute("aria-activedescendant", content["data-activedescendant"])
    else search?.removeAttribute("aria-activedescendant")
    this.applyItemProps()
    this.updateTriggerText()
  }
}

// ---------------------------------------------------------------------------
// Hook wiring
// ---------------------------------------------------------------------------

const serverValue = (el) => parseDatasetValueList(el.dataset.value)
const sameValues = (a, b) => JSON.stringify([...a].sort()) === JSON.stringify([...b].sort())

/** Takes the server's value, and tells nobody: the server knows. */
function followServer(hook, select) {
  hook.fromServer = true
  select.api.setValue(serverValue(hook.el))
  queueMicrotask(() => { hook.fromServer = false })
}

const layoutProps = (el) => ({
  id: el.id,
  ids: { trigger: el.dataset.triggerId },
  disabled: getBoolean(el, "disabled"),
  multiple: getBoolean(el, "multiple"),
  invalid: getBoolean(el, "invalid"),
  required: getBoolean(el, "required"),
  composite: !el.querySelector('[data-part="search-input"]'),
  dir: getDir(el),
  positioning: floating({
    placement: "bottom-start",
    sameWidth: !("wideList" in el.dataset),
    onPositioned: (details) => markLayerPositioned(el.querySelector(part("positioner")), details),
  }),
})

export const LanternZagSelect = createZagLiveHook({
  key: "select",
  controlledKeys: ["value"],

  mount(hook, { dom, server }) {
    const el = hook.el
    const controlled = getBoolean(el, "controlled")

    const component = new LanternSelect(el, {
      ...layoutProps(el),
      collection: itemCollection(readItems(el)),
      [controlled ? "value" : "defaultValue"]: serverValue(el),
      onOpenChange({ open }) {
        if (open || !component.searchInput?.value) return
        component.searchInput.value = ""
        component.filter()
      },
      onValueChange({ value }) {
        if (hook.fromServer && sameValues(value, serverValue(el))) return
        if (controlled && sameValues(value, serverValue(el))) return
        notifyChange({
          el,
          canPushServer: canPushEvent(hook.liveSocket),
          pushEvent: hook.pushEvent.bind(hook),
          payload: { id: el.dataset.triggerId || el.id, value },
          serverEventName: getString(el, "onChange"),
          clientEventName: getString(el, "onChangeClient"),
        })
      },
    })
    el.__lanternSelect = component

    const prepareOpen = (event) => {
      if (event.target.closest(part("trigger")) && !component.api.open)
        prepareLayerPositioning(el.querySelector(part("positioner")))
    }
    dom.add("pointerdown", prepareOpen, true)
    dom.add("keydown", (event) => {
      if (isComposing(event)) return event.stopPropagation()
      if (event.key === "Tab" && component.api.open) return component.leave(event)
      if (["Enter", " ", "ArrowDown"].includes(event.key)) prepareOpen(event)
      // In the search box these keys edit the text. Zag would choose or move with them.
      if (event.target === component.searchInput && [" ", "Home", "End"].includes(event.key)) event.stopPropagation()
      // Zag would pick it.
      else if (["Enter", " "].includes(event.key) && component.markedOff) {
        event.preventDefault()
        event.stopPropagation()
      }
      if (["Delete", "Backspace"].includes(event.key) && event.target.matches(part("trigger")) && el.querySelector(part("clear-trigger")))
        component.api.clearValue()
    }, true)
    for (const type of ["input", "change"]) {
      dom.add(type, (event) => {
        if (event.target !== component.searchInput) return
        event.stopPropagation() // it is not a field of the form
        if (type === "input") component.filter()
      })
    }

    hook.onReset = (event) => {
      if (event.target === el.querySelector(part("hidden-select"))?.form) followServer(hook, component)
    }
    document.addEventListener("reset", hook.onReset)

    // In a closed modal the names have no width, so whether they fit shows when it opens.
    hook.resize = new ResizeObserver(() => component.updateTriggerText())
    hook.resize.observe(el)

    const setValue = ({ value } = {}) => Array.isArray(value) && component.api.setValue(value.map(String))
    const setOpen = ({ open } = {}) => typeof open === "boolean" && component.api.setOpen(open)
    for (const [name, set] of [["lantern:select:set-value", setValue], ["lantern:select:set-open", setOpen]]) {
      dom.add(name, (event) => set(event.detail))
      server.add(name, (payload) => [el.id, el.dataset.triggerId].includes(readPayloadId(payload)) && set(payload))
    }

    server.add("lantern:reset-field", (payload) => {
      if (![el.id, el.dataset.triggerId].includes(readPayloadId(payload))) return
      const hidden = el.querySelector(part("hidden-select"))
      if (hidden) component.setHiddenValue(hidden, serverValue(el))
      followServer(hook, component)
    })

    // `LanternUI.open` with the id of the button.
    const open = () => {
      prepareLayerPositioning(el.querySelector(part("positioner")))
      component.api.setOpen(true)
    }
    dom.add("lantern:dialog:open", (event) => event.target.id === el.dataset.triggerId && open())
    server.add("lantern:dialog:open", (payload) => readPayloadId(payload) === el.dataset.triggerId && open())

    return component
  },

  destroy(hook) {
    document.removeEventListener("reset", hook.onReset)
    hook.resize?.disconnect()
  },

  update(hook, select) {
    const items = readItems(hook.el)
    const itemsChanged = JSON.stringify(items) !== JSON.stringify(select.options)
    select.options = items

    const value = serverValue(hook.el)
    const valueChanged = datasetKeyChanged(hook.beforeAttrs, hook.el, "value")
    const controlled = getBoolean(hook.el, "controlled")

    select.updateProps(
      {
        ...layoutProps(hook.el),
        collection: select.getCollection(),
        ...(controlled && valueChanged ? { value } : {}),
      },
      { force: itemsChanged }
    )

    if (valueChanged && !controlled) {
      followServer(hook, select)
    } else if (itemsChanged) {
      // A chosen option that the server took away is no longer chosen.
      const chosen = select.api.value
      const left = chosen.filter((v) => items.some((item) => item.value === v))
      if (left.length < chosen.length) select.api.setValue(left)
    }

    // A patch may have put back the server's text and form value.
    select.render()
  },
})
