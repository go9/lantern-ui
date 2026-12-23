// LanternUI Dialog on Zag — client state machine + LiveView bridge.
//
// Serves `modal/1` (and `alert_dialog/1`, which composes it) behind the
// unchanged `LanternModal` hook name. Follows the merged select prototype
// (`zag/select.js`): the hook root carries `data-zag`, Zag anatomy
// (`data-scope="dialog"` + `data-part`) lives under it, and the machine
// owns open state, focus trap + return, scroll lock, Escape/outside
// dismissal, and initial focus.
//
// Open and closed is the same for every popup: see `bridge.js`.

import { connect, machine } from "@zag-js/dialog"
import {
  Component,
  VanillaMachine,
  addOpenEvents,
  applyServerOpen,
  createZagLiveHook,
  getBoolean,
  getDir,
  getString,
  reportOpen,
  startOpen,
} from "./bridge.js"

import { syncLayer } from "../layer.js"
export const SCOPE = "dialog"

export const part = (name) => `[data-scope="${SCOPE}"][data-part="${name}"]`

export class LanternDialog extends Component {
  constructor(el, props) {
    // Of one that comes open. Before the focus trap starts, Safari moves the focus to an `autofocus` field in it.
    let opener = props.defaultOpen && document.activeElement
    super(el, {
      ...props,
      finalFocusEl: () => {
        const back = opener
        opener = null
        return back
      },
    })
  }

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

  /**
   * The server owns the role and the name; Zag would point at a title that is not there. Without
   * a name from the server, the first heading inside is the name.
   */
  contentProps() {
    const content = this.el.querySelector(part("content"))
    const heading = content.querySelector("h1, h2, h3, h4")
    if (heading && !content.matches("[aria-label], [aria-labelledby]")) {
      content.setAttribute("aria-label", heading.textContent.trim())
    }
    const props = this.api.getContentProps()
    for (const name of ["role", "aria-label", "aria-labelledby", "aria-describedby"]) delete props[name]
    return props
  }
}

// ---------------------------------------------------------------------------
// Hook wiring (shared by dialog.js and sheet.js)
// ---------------------------------------------------------------------------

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
    // The page beside it is in use, and has its own Escape.
    onEscapeKeyDown: (event) => {
      if (!modal && !el.contains(document.activeElement)) event.preventDefault()
    },
    closeOnInteractOutside: getBoolean(el, "closeOnOutside") && !blocked,
    // Focus leaving the panel never dismisses: LiveView blurs the active
    // field on `phx-submit` and patches move focus, neither of which is user
    // intent. Backdrop pointerdown (and Escape) still dismiss; the focus
    // trap pulls stray focus back in.
    onFocusOutside: (event) => event.preventDefault(),
    // Toasts show above the dialog. Closing one is not a click beside the dialog.
    onPointerDownOutside: (event) => {
      if (event.detail.originalEvent.target.closest?.('[phx-hook="LanternToast"]')) event.preventDefault()
    },
    dir: getDir(el),
  }
  const initialFocus = getString(el, "initialFocus")
  if (initialFocus) props.initialFocusEl = () => el.querySelector(initialFocus)
  return props
}

export const LanternZagDialog = createZagLiveHook({
  key: "dialog",
  controlledKeys: ["open"],

  mount(hook, registries) {
    const { el } = hook
    const component = new LanternDialog(el, {
      ...dialogLayoutProps(el),
      ...startOpen(el),
      onOpenChange: (details) => reportOpen(hook, details),
    })
    el.__lanternDialog = component
    addOpenEvents(registries, el, component)
    return component
  },

  update(hook, dialog) {
    applyServerOpen(hook, dialog)
    dialog.updateProps(dialogLayoutProps(hook.el))
    // Always re-render: a morph may have reset Zag-written attributes while
    // the machine holds newer client state.
    dialog.render()
    hook.el.removeAttribute("data-loading")
  },
})
