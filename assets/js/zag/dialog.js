// LanternUI Dialog on Zag — client state machine + LiveView bridge.
//
// Serves `modal/1` (and `alert_dialog/1`, which composes it) behind the
// unchanged `LanternModal` hook name. Follows the merged select prototype
// (`zag/select.js`): the hook root carries `data-zag`, Zag anatomy
// (`data-scope="dialog"` + `data-part`) lives under it, and the machine
// owns open state, focus trap + return, scroll lock, Escape/outside
// dismissal, and initial focus.
//
// Kept contracts:
//   * `LanternUI.open_dialog/close_dialog` (JS `lantern:dialog:open/close`
//     dispatches) and the server pushes (`lantern:dialog:open/close`
//     push_events) still work — they call `api.setOpen`.
//   * The server owns `open` via `data-open`: a patch asserting open
//     re-opens; a patch withdrawing it closes WITHOUT running `on_close`
//     (the server already knows — same echo rule as the legacy hook).
//   * `on_close` runs via `liveSocket.execJS` when the browser closes it.
//
// Two modes:
//   * client (default) — Zag owns open state, starting from `data-open`.
//   * `controlled` (deprecated, sheet only) — the server value (`data-value`)
//     is strict truth; opens flow out through `on_change`, patches flow in.

import { connect, machine } from "@zag-js/dialog"
import {
  Component,
  VanillaMachine,
  canPushEvent,
  createZagLiveHook,
  datasetKeyChanged,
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

import { syncLayer } from "../layer.js"
export const SCOPE = "dialog"

export const part = (name) => `[data-scope="${SCOPE}"][data-part="${name}"]`

export class LanternDialog extends Component {
  initMachine(props) {
    return new VanillaMachine(machine, props)
  }

  initApi() {
    return this.zagConnect(connect)
  }

  render() {
    const backdrop = this.el.querySelector(part("backdrop"))
    if (backdrop) this.spreadProps(backdrop, this.api.getBackdropProps())

    const positioner = this.el.querySelector(part("positioner"))
    if (positioner) this.spreadProps(positioner, this.api.getPositionerProps())

    const content = this.el.querySelector(part("content"))
    if (content) this.spreadProps(content, this.contentProps())

    const closeTrigger = this.el.querySelector(part("close-trigger"))
    if (closeTrigger) this.spreadProps(closeTrigger, this.api.getCloseTriggerProps())

    // The server renders `hidden` on the ROOT (`hidden={!@open}`); Zag only
    // spreads part props onto the anatomy beneath it, so the delegate must
    // own root visibility or an opened dialog stays invisible.
    // Direct write, like the legacy hook — the root is never spread.
    this.el.hidden = !this.api.open
    // Top layer: a dialog inside a transformed/clipped ancestor must still cover
    // the viewport, and panels opened from it must stack above it.
    syncLayer(this.el, this.api.open)
  }

  /** The server owns the role and the name. Zag would point at a title that is not there. */
  contentProps() {
    const props = this.api.getContentProps()
    for (const name of ["role", "aria-label", "aria-labelledby", "aria-describedby"]) delete props[name]
    return props
  }
}

// ---------------------------------------------------------------------------
// Hook wiring (shared by dialog.js and sheet.js)
// ---------------------------------------------------------------------------

export function serverOpenKey(el) {
  return String(parseDatasetBoolean(el.dataset.value) ?? false)
}

export function dialogLayoutProps(el) {
  const blocked = getBoolean(el, "preventClosing")
  const modal = el.dataset.modal !== "false"
  const props = {
    id: el.id,
    modal,
    trapFocus: modal,
    restoreFocus: true,
    preventScroll: modal,
    closeOnEscape: !blocked,
    closeOnInteractOutside: getBoolean(el, "closeOnOutside") && !blocked,
    // Focus leaving the panel never dismisses: LiveView blurs the active
    // field on `phx-submit` and patches move focus, neither of which is user
    // intent. Backdrop pointerdown (and Escape) still dismiss; the focus
    // trap pulls stray focus back in.
    onFocusOutside: (event) => event.preventDefault(),
    dir: getDir(el),
  }
  const initialFocus = getString(el, "initialFocus")
  if (initialFocus) props.initialFocusEl = () => el.querySelector(initialFocus)
  return props
}

export function createOnOpenChange(getEl, getLiveSocket, pushEvent, canPush) {
  return (details) => {
    const el = getEl()
    const open = !!details.open

    // Controlled echo (change matches the server value): the server already
    // knows — skip everything.
    if (getBoolean(el, "controlled") && String(open) === serverOpenKey(el)) return

    // Non-controlled `update()` drives the machine for server `data-open`
    // patches and marks them; those skip the close command and the
    // fan-out (legacy parity: the server already knows).
    const serverDriven = el.__lanternServerDriven === true
    el.__lanternServerDriven = false

    const liveSocket = getLiveSocket()
    if (serverDriven) return

    const onClose = !open && getString(el, "onClose")
    if (onClose && liveSocket?.execJS) liveSocket.execJS(el, onClose)

    notifyChange({
      el,
      canPushServer: canPush(),
      pushEvent,
      payload: { id: el.id, open },
      serverEventName: getString(el, "onChange"),
    })
  }
}

export function addDialogDomEvents(dom, setOpen) {
  // `LanternUI.open_dialog/close_dialog` dispatch these on the root.
  dom.add("lantern:dialog:open", () => setOpen(true))
  dom.add("lantern:dialog:close", () => setOpen(false))
}

export function addDialogServerEvents(server, el, setOpen) {
  server.add("lantern:dialog:open", (payload) => {
    if (!idMatches(el.id, readPayloadId(payload))) return
    setOpen(true)
  })
  server.add("lantern:dialog:close", (payload) => {
    if (!idMatches(el.id, readPayloadId(payload))) return
    setOpen(false)
  })
}

/**
 * Programmatic open setter honoring controlled mode: a controlled machine
 * ignores api.setOpen (the prop is truth), so route through updateProps
 * there. `layout` rebuilds the machine props for the update.
 */
export function dialogSetOpen(el, component, layout, open) {
  if (getBoolean(el, "controlled")) component.updateProps({ ...layout(el), open })
  else component.api.setOpen(open)
}

/**
 * Apply a server patch to a mounted dialog/sheet machine. The client owns
 * open state: the server only wins when ITS value actually changed across
 * the patch (`beforeAttrs` snapshot, like select), so a patch that merely
 * re-renders — e.g. a `phx-change` inside the dialog — never closes (or
 * re-opens) a dialog the user toggled. `serverOpen(open)` lets the sheet
 * cancel its slide-out before a server open lands.
 */
export function applyServerOpen(hook, dialog, layout, { serverOpen } = {}) {
  const el = hook.el

  if (getBoolean(el, "controlled")) {
    const openPatch = readUpdatedServerBoolean(el, hook.beforeAttrs, "open")
    // A controlled machine whose `open` prop disappears reverts to its
    // internal default and emits on_change(open=false), so always pass the
    // current value through.
    dialog.updateProps({
      ...layout(el),
      open: openPatch.open !== undefined ? openPatch.open : dialog.api.open,
    })
    return
  }

  // Legacy parity: the server owns `data-open` — a patch asserting it
  // re-opens, withdrawing it closes — but only when it changed. Marked so
  // onOpenChange skips the close command and the fan-out.
  if (datasetKeyChanged(hook.beforeAttrs, el, "open")) {
    const wantOpen = el.dataset.open != null
    if (wantOpen !== dialog.api.open) {
      serverOpen?.(wantOpen)
      el.__lanternServerDriven = true
      dialog.api.setOpen(wantOpen)
    }
  }
  dialog.updateProps(layout(el))
}

export const LanternZagDialog = createZagLiveHook({
  key: "dialog",
  controlledKeys: ["value", "open"],

  mount(hook, { dom, server }) {
    const el = hook.el
    const pushEvent = hook.pushEvent.bind(hook)
    const canPush = () => canPushEvent(hook.liveSocket)

    const component = new LanternDialog(el, {
      ...dialogLayoutProps(el),
      onOpenChange: createOnOpenChange(
        () => hook.el,
        () => hook.liveSocket,
        pushEvent,
        canPush
      ),
      ...readBooleanControlledZagProps(el, "open", "defaultOpen"),
      ...(!getBoolean(el, "controlled") && el.dataset.open != null ? { defaultOpen: true } : {}),
    })
    el.__lanternDialog = component

    const setOpen = (open) => dialogSetOpen(el, component, dialogLayoutProps, open)
    addDialogDomEvents(dom, setOpen)
    addDialogServerEvents(server, el, setOpen)

    return component
  },

  update(hook, dialog) {
    const el = hook.el

    applyServerOpen(hook, dialog, dialogLayoutProps)

    // Always re-render: a morph may have reset Zag-written attributes while
    // the machine holds newer client state.
    dialog.render()
    el.removeAttribute("data-loading")
  },
})
