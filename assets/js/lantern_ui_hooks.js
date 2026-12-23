// LanternUI LiveView hooks.
//
// Import and merge into your LiveSocket hooks:
//
//   import LanternHooks from "../../deps/lantern_ui/priv/static/lantern_ui_hooks.js"
//   let Hooks = { ...LanternHooks /* , ...yourHooks */ }
//   let liveSocket = new LiveSocket("/live", Socket, { hooks: Hooks, ... })
//
// The file you import is the esbuild bundle of `assets/js/`. Rebuild with
// `npm run build`. Data-attribute behaviours (list nav, persist)
// install themselves on import — no page-local hook.

import { computePosition, flip, offset, shift, size, autoUpdate } from "@floating-ui/dom"
import { claimEscape, enterLayer, isComposing, leaveLayer, topLayer, FLOATING } from "./layer.js"
import { installBehaviours } from "./behaviours.js"

export { installBehaviours }

// Hooks that load on first mount, so a page only ships the code of what it shows. With a
// `legacy` hook, roots without `data-zag` run that one, spread in (not `.call`ed across) so its
// `this.show()` / `this.hide()` calls resolve.
const lazyZag = (load, legacy) => {
  const forward = (name) =>
    function () {
      if (legacy && !this.el.hasAttribute("data-zag")) return legacy[name]?.call(this)
      this._zagDelegate?.[name]?.()
    }

  return {
    ...legacy,

    mounted() {
      if (legacy && !this.el.hasAttribute("data-zag")) return legacy.mounted.call(this)
      load().then((Hook) => {
        if (this._zagDestroyed || !this.el.isConnected) return
        this._zagDelegate = Object.assign(Object.create(Hook), {
          el: this.el,
          pushEvent: this.pushEvent.bind(this),
          pushEventTo: this.pushEventTo?.bind(this),
          handleEvent: this.handleEvent.bind(this),
          removeHandleEvent: this.removeHandleEvent?.bind(this),
          liveSocket: this.liveSocket,
        })
        this._zagDelegate.mounted()
      })
    },

    destroyed() {
      this._zagDestroyed = true
      forward("destroyed").call(this)
    },
    beforeUpdate: forward("beforeUpdate"),
    updated: forward("updated"),
    disconnected: forward("disconnected"),
    reconnected: forward("reconnected"),
  }
}

const ChartInteraction = lazyZag(() => import("./hooks/charts.js").then((m) => m.ChartInteraction))

// ── Runtime core ──────────────────────────────────────────────────────────
//
// Shared substrate for LanternUI's interactive components (popover, dropdown,
// select, date picker). Three pieces:
//
//   position(anchor, floating, opts) — @floating-ui/dom flip+shift placement
//   trapFocus(container)             — dialog-style focus containment
//   onDismiss(el, cb)                — Escape / outside-click dismissal
//
// Component hooks compose these; nothing here touches LiveView state. All
// motion respects prefers-reduced-motion via the --lantern-duration token.

// Panels that match their trigger's width (searchable select, autocomplete):
// live-tracks the trigger, but never wider than the room on screen.
const TRIGGER_WIDTH = "min(var(--reference-width, 0px), var(--available-width, 100vw))"

// Position `floating` relative to `anchor` via @floating-ui/dom (flip + shift).
// Placement is "bottom-start" | "bottom-end" | "top-start" | "top-end". Returns
// a promise of the chosen placement. `trackPosition` keeps it attached while
// the overlay is open (scroll / resize / layout).
function position(anchor, floating, { placement = "bottom-start" } = {}) {
  if (!anchor || !floating) return Promise.resolve(placement)
  // Fix before measuring. A panel still in normal flow takes space next to its
  // trigger and the first open lands in the wrong place (see the previous
  // hand-rolled position()). Zeroing offsets first stops a stale one near the
  // viewport edge from squeezing shrink-to-fit.
  floating.style.position = "fixed"
  floating.style.top = "0px"
  floating.style.left = "0px"
  const padding = FLOATING.overflowPadding
  return computePosition(anchor, floating, {
    placement,
    strategy: FLOATING.strategy,
    middleware: [
      offset(FLOATING.gutter),
      flip({ padding }),
      shift({ padding }),
      // Cap the panel to the room left on the chosen side; it scrolls inside.
      size({
        padding,
        apply({ availableHeight, availableWidth, rects }) {
          floating.style.setProperty("--reference-width", `${Math.round(rects.reference.width)}px`)
          floating.style.setProperty("--available-height", `${Math.max(Math.floor(availableHeight), 96)}px`)
          floating.style.setProperty("--available-width", `${Math.floor(availableWidth)}px`)
        },
      }),
    ],
  }).then(({ x, y, placement: placed }) => {
    floating.style.left = `${x}px`
    floating.style.top = `${y}px`
    return placed
  })
}

// Keeps `floating` attached to `anchor` while open: top layer (never clipped by
// an ancestor), re-placed on scroll of any ancestor, resize, and layout shift
// (including LiveView patches that move the trigger). Returns the cleanup.
function trackPosition(anchor, floating, opts) {
  enterLayer(floating)
  const stop = autoUpdate(anchor, floating, () => position(anchor, floating, opts))
  return () => {
    stop()
    leaveLayer(floating)
  }
}

const FOCUSABLE =
  "a[href], button:not([disabled]), input:not([disabled]), select:not([disabled]), textarea:not([disabled]), [tabindex]"

// Contain Tab focus inside `container`. Returns a release function that
// restores focus to the previously focused element.
function trapFocus(container, initialFocusSelector = null) {
  const prev = document.activeElement

  const visibleFocusable = (root) =>
    [...root.querySelectorAll(FOCUSABLE)].filter(
      (el) => el.tabIndex >= 0 && el.offsetParent !== null && el.checkVisibility?.({ visibilityProperty: true }) !== false
    )

  const onKeydown = (e) => {
    if (e.key !== "Tab") return
    const items = visibleFocusable(container)
    // The focus may be on something Tab does not stop at. What counts is what comes after it.
    const side = e.shiftKey ? Node.DOCUMENT_POSITION_PRECEDING : Node.DOCUMENT_POSITION_FOLLOWING
    if (!items.length || items.some((el) => document.activeElement.compareDocumentPosition(el) & side)) return
    items.at(e.shiftKey ? -1 : 0).focus()
    e.preventDefault()
  }

  // Before a select in it closes on Tab, and stops the event.
  container.addEventListener("keydown", onKeydown, true)
  const initial = initialFocusSelector && container.querySelector(initialFocusSelector)
  const target =
    initial?.matches(FOCUSABLE) && initial.offsetParent !== null ? initial : initial && visibleFocusable(initial)[0]
  ;(target || visibleFocusable(container)[0])?.focus()

  return () => {
    container.removeEventListener("keydown", onKeydown, true)
    prev?.focus?.()
  }
}

// Stops the page behind a dialog from scrolling. It scrolls again once the last one is closed,
// whichever closes first.
let locks = 0
let overflow = ""
function lockScroll() {
  const { style } = document.body
  if (!locks++) overflow = style.overflow
  style.overflow = "hidden"
  return () => {
    if (!--locks) style.overflow = overflow
  }
}

// Call `cb` on Escape or on a pointerdown outside `el` (and outside the
// optional `anchor`). Returns a release function.
function onDismiss(el, cb, { anchor = null } = {}) {
  // Window capture runs before Zag's own listener. preventDefault marks the key
  // as used: Zag and the other layers then leave it alone.
  const onKey = (e) => {
    if (e.key !== "Escape" || isComposing(e) || e.defaultPrevented) return
    const top = topLayer()
    if (top && top !== el && !top.contains(el)) return
    e.preventDefault()
    cb("escape")
  }
  const onPointer = (e) => {
    if (!el.contains(e.target) && !anchor?.contains(e.target)) cb("outside")
  }
  window.addEventListener("keydown", onKey, true)
  document.addEventListener("pointerdown", onPointer)
  return () => {
    window.removeEventListener("keydown", onKey, true)
    document.removeEventListener("pointerdown", onPointer)
  }
}

// Generic overlay hook: a trigger (`data-part="trigger"`) toggles a floating
// panel (`data-part="panel"`), positioned via `trackPosition`, focus-trapped,
// dismissed by Escape/outside-click. Component hooks (popover, dropdown,
// date picker) extend this shape or use the primitives directly.
const LanternOverlayLegacy = {
  mounted() {
    this.trigger = this.el.querySelector('[data-part="trigger"]')
    this.panel = this.el.querySelector('[data-part="panel"]')
    if (!this.trigger || !this.panel) return
    this.open = false
    this.cleanup = []

    this.trigger.addEventListener("click", () => (this.open ? this.hide() : this.show()))
    this.trigger.addEventListener("keydown", (e) => {
      if ((e.key === "ArrowDown" || e.key === "Enter") && !this.open) {
        e.preventDefault()
        this.show()
      }
    })
  },

  show() {
    this.open = true
    this.panel.hidden = false
    this.cleanup.push(trackPosition(this.trigger, this.panel, { placement: this.el.dataset.placement }))
    this.trigger.setAttribute("aria-expanded", "true")
    this.cleanup.push(trapFocus(this.panel))
    this.cleanup.push(onDismiss(this.panel, () => this.hide(), { anchor: this.trigger }))
  },

  hide() {
    this.open = false
    this.cleanup?.forEach((fn) => fn())
    this.cleanup = []
    this.panel.hidden = true
    this.trigger.setAttribute("aria-expanded", "false")
  },

  destroyed() {
    this.cleanup?.forEach((fn) => fn())
  },
}

// `LanternOverlay` serves two implementations behind one public hook name.
// Roots carrying `data-zag` (popover) run the Zag state machine, loaded on
// demand so pages that render no Zag popover ship no Zag code. Everything
// else stays on the legacy hook.
const LanternOverlay = lazyZag(() => import("./zag/popover.js").then((m) => m.LanternZagPopover), LanternOverlayLegacy)

// The date scripts load with the first calendar or date field of a page.
const LanternCalendar = lazyZag(() => import("./hooks/dates.js").then((m) => m.LanternCalendar))
const LanternDatetimeField = lazyZag(() => import("./hooks/dates.js").then((m) => m.LanternDatetimeField))
const LanternPicker = lazyZag(() => import("./hooks/dates.js").then((m) => m.LanternPicker).then((hook) => ({ ...hook, ...runtime })))

// App-shell sidebar. Two independent states:
//
//   data-collapsed — desktop icon rail, persisted per element id in
//     localStorage. Triggered by the sidebar's own collapse control
//     ([data-part="sidebar-collapse"]) — deliberately NOT the generic
//     [data-part="toggle"], which other components (date picker, dropdown)
//     use inside the shell.
//   data-nav-open — the mobile off-canvas drawer, opened by the bar's
//     hamburger. Ephemeral: closes on its close button, scrim click, Escape,
//     widening past the drawer breakpoint, and on any nav item click that is a
//     destination — that last one is what stops a `navigate` link from leaving
//     the drawer over the new page. A disclosure parent or a row action (pin)
//     is not a destination and is excluded, or using it would close the drawer
//     around it. While open the drawer is a modal sheet: role=dialog, focus
//     trapped inside and restored to the hamburger on close, main content and
//     the rest of the bar inert. The scroll lock is CSS (`:has`), so it cannot
//     leak. Escape is left to a menu or dialog opened on top of the drawer.
//   nav disclosures with data-storage-key — open state persisted per key in
//     localStorage (`lui-nav:<key>`); only "true"/"false" are trusted.
//
// The drawer attribute is re-asserted in updated() because a LiveView patch
// re-renders the root without it. Attributes on other elements go through the
// hook's sticky `js()` commands where LiveView provides them, so patches keep
// them too.
const MOBILE_NAV_MQ = "(min-width: 769px)"
const NAV_STATE_PREFIX = "lui-nav:"

function readNavState(key) {
  try {
    const value = localStorage.getItem(NAV_STATE_PREFIX + key)
    if (value === "true") return true
    if (value === "false") return false
  } catch (_) {}
  return null
}

function writeNavState(key, open) {
  try {
    localStorage.setItem(NAV_STATE_PREFIX + key, String(open))
  } catch (_) {}
}

// Another floating layer (menu, popover, dialog) is open, so Escape is its.
function otherLayerOpen(root) {
  for (const el of document.querySelectorAll("[popover]")) {
    if (el.classList.contains("lui-toasts")) continue
    try {
      if (el.matches(":popover-open")) return true
    } catch (_) {
      return false
    }
  }
  const sidebar = root.querySelector('[data-part="sidebar"]')
  return !!sidebar?.querySelector('[aria-expanded="true"]:not([data-part="nav-disclosure"])')
}

const LanternSidebar = {
  key() {
    return `lui-sidebar:${this.el.id}`
  },

  mounted() {
    this.navOpen = false
    this.transientTables = new Set()
    this.transientCollapse = null
    this.sessionCollapseChoice = null
    this.syncCollapsed()
    this.restoreDisclosures()

    this.onClick = (e) => {
      if (e.target.closest('[data-part="sidebar-collapse"]')) {
        return this.setCollapsed(!this.el.hasAttribute("data-collapsed"), true)
      }
      if (e.target.closest('[data-part="sidebar-toggle"]')) return this.setNav(!this.navOpen)
      if (e.target.closest('[data-part="sidebar-scrim"]')) return this.setNav(false)
      if (e.target.closest('[data-part="sidebar-close"]')) return this.setNav(false)

      // A row action (pin) acts in place; remember where it was so focus has
      // somewhere to go if the action removes its own row.
      const action = e.target.closest('[data-part="nav-action"]')
      if (action) return this.rememberAction(action)

      // A disclosure parent wears .lui-nav-item but is not a destination: it
      // reveals its children in place. Closing the drawer on it would shut the
      // menu in the same click that opened the section, so it is handled here
      // and never falls through to the nav-item rule below.
      const disclosure = e.target.closest('[data-part="nav-disclosure"]')
      if (disclosure) {
        // LiveView's own click listener (on window) runs after this one, so
        // the attribute still holds the state before its toggle.
        if (!this.el.hasAttribute("data-collapsed")) {
          return this.persistDisclosure(disclosure, disclosure.getAttribute("aria-expanded") !== "true")
        }
        // On the icon rail the panel is hidden, so the markup's own toggle
        // would flip a section nobody can see — and it would still be flipped
        // when the rail comes back. Take the click instead: open the rail with
        // the section showing. Stopping propagation is what keeps the markup's
        // phx-click from toggling it straight back.
        e.stopPropagation()
        this.setCollapsed(false)
        disclosure.setAttribute("data-expanded", "")
        disclosure.setAttribute("aria-expanded", "true")
        return this.persistDisclosure(disclosure, true)
      }

      if (e.target.closest('[data-part="sidebar"] .lui-nav-item')) this.setNav(false)
    }
    this.el.addEventListener("click", this.onClick)

    this.showSidebarTooltip = (target) => {
      if (!this.el.hasAttribute("data-collapsed") || !target || !this.el.contains(target)) return
      this.hideFocusTooltip()
      const tooltip = document.createElement("div")
      tooltip.className = "lui-sidebar-tooltip"
      tooltip.setAttribute("role", "tooltip")
      tooltip.textContent = target.dataset.tooltip
      document.body.append(tooltip)
      const rect = target.getBoundingClientRect()
      tooltip.style.left = `${Math.round(rect.right + 8)}px`
      tooltip.style.top = `${Math.round(rect.top + rect.height / 2)}px`
      target.setAttribute("aria-describedby", "lui-sidebar-focus-tooltip")
      tooltip.id = "lui-sidebar-focus-tooltip"
      this.focusTooltipTarget = target
      this.focusTooltip = tooltip
    }
    this.onPointerOver = (e) => {
      const target = e.target.closest("[data-tooltip]")
      if (!target || target === this.focusTooltipTarget) return
      this.showSidebarTooltip(target)
    }
    this.onPointerOut = (e) => {
      const target = e.target.closest("[data-tooltip]")
      if (target && target === this.focusTooltipTarget && !target.contains(e.relatedTarget)) this.hideFocusTooltip()
    }
    this.onFocusIn = (e) => {
      if (this.pendingFocus && e.target !== this.pendingFocus.button) this.pendingFocus = null
      const target = e.target.closest("[data-tooltip]")
      if (!target || !target.matches(":focus-visible")) return
      this.showSidebarTooltip(target)
    }
    this.onFocusOut = (e) => {
      if (e.target === this.focusTooltipTarget || this.focusTooltipTarget?.contains(e.target)) this.hideFocusTooltip()
    }
    this.el.addEventListener("pointerover", this.onPointerOver)
    this.el.addEventListener("pointerout", this.onPointerOut)
    this.el.addEventListener("focusin", this.onFocusIn)
    this.el.addEventListener("focusout", this.onFocusOut)

    this.onTableExpand = (e) => {
      const { tableId, expanded } = e.detail || {}
      if (!tableId) return
      if (expanded) this.transientTables.add(tableId)
      else this.transientTables.delete(tableId)
      this.syncTransientCollapse()
    }
    this.el.addEventListener("lantern:table-expand", this.onTableExpand)
    this.syncTablesFromDOM()

    // Capture phase: a menu inside the drawer has not closed itself yet, so
    // its open state still says this Escape belongs to it.
    this.onKey = (e) => {
      if (e.key !== "Escape" || e.defaultPrevented || !this.navOpen || otherLayerOpen(this.el)) return
      this.setNav(false)
    }
    document.addEventListener("keydown", this.onKey, true)

    this.mq = window.matchMedia(MOBILE_NAV_MQ)
    this.onMq = () => this.mq.matches && this.setNav(false)
    this.mq.addEventListener("change", this.onMq)
  },

  setCollapsed(collapsed, manual = true) {
    this.el.toggleAttribute("data-collapsed", collapsed)
    if (manual && this.transientCollapse) {
      this.transientCollapse.userChoice = collapsed
      this.sessionCollapseChoice = collapsed
      this.el.toggleAttribute("data-table-expand-sidebar-open", !collapsed)
      return
    }
    if (manual) {
      this.sessionCollapseChoice = null
      this.persistCollapsed(collapsed)
    }
  },

  persistCollapsed(collapsed) {
    try {
      localStorage.setItem(this.key(), String(collapsed))
    } catch (_) {}
  },

  syncTransientCollapse() {
    if (this.transientTables.size > 0) {
      if (!this.transientCollapse) {
        this.transientCollapse = {
          wasCollapsed: this.el.hasAttribute("data-collapsed"),
          userChoice: null,
        }
      }
      this.el.setAttribute("data-table-expand", "")
      const userChoice = this.transientCollapse.userChoice
      this.el.toggleAttribute("data-table-expand-sidebar-open", userChoice === false)
      this.el.toggleAttribute("data-collapsed", userChoice ?? true)
      return
    }
    if (!this.transientCollapse) return
    this.el.removeAttribute("data-table-expand")
    this.el.removeAttribute("data-table-expand-sidebar-open")
    this.el.toggleAttribute(
      "data-collapsed",
      this.transientCollapse.userChoice ?? this.transientCollapse.wasCollapsed,
    )
    this.transientCollapse = null
  },

  syncTablesFromDOM() {
    const expanded = new Set(
      [...this.el.querySelectorAll('[data-expandable="true"][data-expanded="true"]')]
        .map((table) => table.dataset.tableId)
        .filter(Boolean)
    )
    this.transientTables = expanded
    this.syncTransientCollapse()
  },

  setNav(open) {
    if (this.navOpen === open) return
    this.navOpen = open
    this.el.toggleAttribute("data-nav-open", open)
    const btn = this.el.querySelector('[data-part="sidebar-toggle"]')
    if (btn) btn.setAttribute("aria-expanded", String(open))
    this.applyModal(open)
    if (open) {
      this.releaseTrap = trapFocus(this.el.querySelector('[data-part="sidebar"]') || this.el)
    } else {
      // Returns focus to the hamburger (a no-op once it is hidden on desktop).
      this.releaseTrap?.()
      this.releaseTrap = null
    }
  },

  // Set or (value null) remove an attribute so a LiveView patch keeps it.
  stickyAttr(el, name, value) {
    let js = null
    try {
      js = this.js?.()
    } catch (_) {}
    if (js) value === null ? js.removeAttribute(el, name) : js.setAttribute(el, name, value)
    else value === null ? el.removeAttribute(name) : el.setAttribute(name, value)
  },

  // The open drawer is a modal: a dialog, with the page behind it inert. The
  // hamburger stays live so a tap on it still closes the drawer.
  applyModal(open) {
    const sidebar = this.el.querySelector('[data-part="sidebar"]')
    if (sidebar) {
      this.stickyAttr(sidebar, "role", open ? "dialog" : null)
      this.stickyAttr(sidebar, "aria-modal", open ? "true" : null)
    }
    if (open) {
      const bar = this.el.querySelector(".lui-appbar")
      const background = [
        ...(bar ? [...bar.children].filter((el) => el.dataset.part !== "sidebar-toggle") : []),
        ...this.el.querySelectorAll(".lui-app-main"),
      ]
      this.inerted = this.inerted || []
      for (const el of background) {
        if (el.hasAttribute("inert") && !this.inerted.includes(el)) continue
        this.stickyAttr(el, "inert", "")
        if (!this.inerted.includes(el)) this.inerted.push(el)
      }
    } else {
      for (const el of this.inerted || []) this.stickyAttr(el, "inert", null)
      this.inerted = []
    }
  },

  restoreDisclosures() {
    for (const btn of this.el.querySelectorAll('[data-part="nav-disclosure"][data-storage-key]')) {
      const key = btn.dataset.storageKey
      const previous = btn.__lanternNavKey
      if (previous === key) continue
      btn.__lanternNavKey = key
      let open = readNavState(key)
      // A retained node whose key changed (another user/org/group) must not
      // keep the previous key's state: with nothing stored, fall back to the
      // server default.
      if (open === null && previous === undefined) continue
      if (open === null) open = btn.dataset.defaultExpanded === "true"
      this.stickyAttr(btn, "aria-expanded", String(open))
      this.stickyAttr(btn, "data-expanded", open ? "" : null)
    }
  },

  persistDisclosure(btn, open) {
    if (btn.dataset.storageKey) writeNavState(btn.dataset.storageKey, open)
  },

  rememberAction(button) {
    const scope = button.closest(".lui-nav-group") || button.closest('[data-part="sidebar"]') || this.el
    const index = [...scope.querySelectorAll('[data-part="nav-action"]')].indexOf(button)
    this.pendingFocus = { button, id: button.id, scope, index }
  },

  // A patch after a row action dropped focus to <body>. If the row was only
  // moved (a reorder detaches the node and blurs it), focus its button again;
  // if the row is gone, focus the action now in its place, else the group's
  // first link. Focus the user moved elsewhere is never taken.
  recoverFocus() {
    const pending = this.pendingFocus
    if (!pending) return
    const active = document.activeElement
    if (active && active !== document.body && active.isConnected) {
      if (!pending.button.isConnected) this.pendingFocus = null
      return
    }
    this.pendingFocus = null
    const same = pending.button.isConnected ? pending.button : pending.id && document.getElementById(pending.id)
    if (same) return same.focus()
    const sidebar = this.el.querySelector('[data-part="sidebar"]') || this.el
    const scope = pending.scope.isConnected ? pending.scope : sidebar
    const actions = [...scope.querySelectorAll('[data-part="nav-action"]:not(:disabled)')]
    const target =
      actions[Math.min(pending.index, actions.length - 1)] ||
      scope.querySelector(".lui-nav-item") ||
      sidebar.querySelector(".lui-nav-item")
    target?.focus()
  },

  syncCollapsed() {
    let stored = null
    try {
      stored = localStorage.getItem(this.key())
    } catch (_) {}
    if (stored === "true") this.el.setAttribute("data-collapsed", "")
    if (stored === "false") this.el.removeAttribute("data-collapsed")
  },

  hideFocusTooltip() {
    this.focusTooltip?.remove()
    this.focusTooltip = null
    this.focusTooltipTarget?.removeAttribute("aria-describedby")
    this.focusTooltipTarget = null
  },

  updated() {
    this.syncTablesFromDOM()
    if (this.transientCollapse) {
      const userChoice = this.transientCollapse.userChoice
      this.el.toggleAttribute("data-table-expand-sidebar-open", userChoice === false)
      this.el.toggleAttribute("data-collapsed", userChoice ?? true)
    } else if (this.sessionCollapseChoice !== null) {
      this.el.toggleAttribute("data-collapsed", this.sessionCollapseChoice)
    } else {
      this.syncCollapsed()
    }
    this.el.toggleAttribute("data-nav-open", this.navOpen)
    if (this.navOpen) this.applyModal(true)
    this.restoreDisclosures()
    this.recoverFocus()
  },

  destroyed() {
    this.el.removeEventListener("click", this.onClick)
    this.el.removeEventListener("pointerover", this.onPointerOver)
    this.el.removeEventListener("pointerout", this.onPointerOut)
    this.el.removeEventListener("focusin", this.onFocusIn)
    this.el.removeEventListener("focusout", this.onFocusOut)
    this.hideFocusTooltip()
    this.el.removeEventListener("lantern:table-expand", this.onTableExpand)
    this.transientTables.clear()
    this.syncTransientCollapse()
    document.removeEventListener("keydown", this.onKey, true)
    this.mq.removeEventListener("change", this.onMq)
    if (this.navOpen) this.applyModal(false)
    this.releaseTrap?.()
    this.releaseTrap = null
    this.pendingFocus = null
  },
}

// A reply says that the handler ran, not that its results are here: it may still be searching. An
// unchanged list is the answer at once if the last results came with their reply (`hook.prompt`).
// shortcut: else after 2 seconds, so a slower search shows its old results as if they were new.
function onAnswer(hook, list, mark) {
  if (hook.old !== list) hook.prompt = true
  if (hook.prompt) hook.old = null
  mark()
  return setTimeout(() => {
    hook.old = null
    mark()
  }, 2000)
}

// The focus stays in the input. This is how people see and hear which item Enter picks.
function markActive(input, items, active) {
  for (const item of items) item.toggleAttribute("data-active", item === active)
  if (active) input.setAttribute("aria-activedescendant", active.id)
  else input.removeAttribute("aria-activedescendant")
  active?.scrollIntoView?.({ block: "nearest" })
}

// Autocomplete: focus stays in the input, and `aria-activedescendant` names the marked option.
// Options are filtered here, or by the server with `data-server-search`. The hidden input holds the
// value: the hook owns it until the server sends another `data-value`.
const LanternAutocomplete = {
  mounted() {
    this.open = false
    this.active = null // value of the marked option, so that it survives a patch
    this.typed = false // after typing the first result is marked, until people move the mark
    this.search = null // the search that is waiting for its answer
    this.labels = new Map() // of every option seen: the chosen one may leave the list
    this.capture()

    // On the root, which outlives a patch of the parts.
    this.el.addEventListener("click", (e) => {
      const item = e.target.closest('[data-part="item"]')
      if (item) this.choose(item.dataset.value)
      else if (e.target.closest('[data-part="clear"]')) {
        this.choose("")
        this.input.focus()
      } else if (e.target.closest(".lui-autocomplete-control") && !this.input.disabled) {
        this.input.focus()
        this.show()
      }
    })
    for (const type of ["input", "change"]) {
      this.el.addEventListener(type, (e) => {
        if (e.target !== this.input) return
        e.stopPropagation() // the text is not a field of the form, the value is
        if (type !== "input") return
        this.active = null
        this.typed = this.query() !== ""
        this.ask()
        this.show()
      })
    }
    // A press in the list keeps the focus in the input.
    this.el.addEventListener("mousedown", (e) => {
      if (this.panel.contains(e.target)) e.preventDefault()
    })
    this.el.addEventListener("focusout", (e) => {
      if (document.hasFocus() && !this.el.contains(e.relatedTarget)) this.leave()
    })
    this.el.addEventListener("keydown", (e) => this.onKey(e))
    this.onReset = (e) => {
      if (e.target !== this.hidden.form) return
      this.hidden.value = this.el.dataset.value ?? ""
      // After this event the browser resets the text.
      setTimeout(() => this.choose(this.hidden.value))
    }
    document.addEventListener("reset", this.onReset)
  },

  capture() {
    this.input = this.el.querySelector('[data-part="input"]')
    this.hidden = this.el.querySelector('[data-part="value"]')
    this.control = this.el.querySelector(".lui-autocomplete-control")
    this.panel = this.el.querySelector('[data-part="panel"]')
    this.empty = this.el.querySelector('[data-part="no-results"]')
    this.clear = this.el.querySelector('[data-part="clear"]')
    for (const item of this.items()) this.labels.set(item.dataset.value, this.labelOf(item))
  },

  beforeUpdate() {
    this.before = {
      server: this.el.dataset.value,
      value: this.hidden.value,
      text: this.input.value,
      list: this.list(),
      focused: document.activeElement === this.input,
    }
  },

  updated() {
    const { server, value, text, focused, list } = this.before
    const { panel, control } = this
    this.capture()
    if (this.typed && !this.search && this.list() !== list) this.prompt = false
    if (this.el.dataset.value === server) this.hidden.value = value
    const typing = (focused || this.open) && this.hidden.value === value
    this.input.value = typing ? text : this.label()
    if (focused) this.input.focus()
    if (this.open && (panel !== this.panel || control !== this.control)) {
      this.close()
      this.show()
    }
    this.render()
  },

  items() {
    return [...this.el.querySelectorAll('[data-part="item"]')]
  },

  visible() {
    return this.items().filter((item) => !item.hidden)
  },

  list() {
    return this.items().map(this.labelOf).join()
  },

  labelOf(item) {
    return item.dataset.label || item.textContent.trim()
  },

  /** What the input shows while nobody types. */
  label() {
    return this.labels.get(this.hidden.value) ?? ""
  },

  /** Writes everything the hook owns: a patch brings the server's copy of it. */
  render() {
    const query = this.query()
    const short = this.short()
    const matches = (item) => this.labelOf(item).toLowerCase().includes(query.toLowerCase())
    for (const item of this.items()) {
      item.hidden = short || !(this.el.dataset.serverSearch || matches(item))
      item.setAttribute("aria-selected", String(item.dataset.value === this.hidden.value))
    }
    const visible = this.visible()
    let active = visible.find((item) => item.dataset.value === this.active)
    if (this.typed) {
      // These may still be the old options. Then only a match counts.
      const old = this.old === this.list()
      active = this.search ? null : visible.find((item) => !old || matches(item))
    }
    this.active = active?.dataset.value ?? null
    markActive(this.input, this.items(), active)

    this.el.querySelector('[data-part="loading"]').hidden = !this.search
    this.empty.hidden = short || !!this.search || visible.length > 0
    if (this.empty.dataset.text) this.empty.textContent = this.empty.dataset.text.replaceAll("%{query}", query)
    this.panel.hidden = !this.open || (this.empty.hidden && !visible.length)
    this.input.setAttribute("aria-expanded", String(!this.panel.hidden))
    if (this.clear) this.clear.hidden = !this.hidden.value
  },

  show() {
    if (!this.open) {
      this.open = true
      if (this.asked && !this.query()) this.ask() // the list still holds the last results
      this.panel.style.minWidth = TRIGGER_WIDTH
      const stop = trackPosition(this.control, this.panel)
      const release = onDismiss(this.panel, (reason) => this.leave(reason), { anchor: this.control })
      this.stop = () => (stop(), release())
    }
    this.render()
  },

  close() {
    if (!this.open) return
    this.open = false
    this.stop()
    this.panel.hidden = true
  },

  /** Closes without a choice. The text goes back to the chosen label. */
  leave(reason) {
    const emptied = this.clear && !this.input.value && reason !== "escape"
    this.choose(emptied ? "" : this.hidden.value)
  },

  cancel() {
    clearTimeout(this.timer)
    this.search = null
  },

  /** The text to search for. The label of the chosen option is not one. */
  query() {
    const text = this.input.value.trim()
    return text === this.label() ? "" : text
  },

  short() {
    return this.query().length < parseInt(this.el.dataset.searchThreshold, 10)
  },

  ask() {
    this.cancel()
    const event = this.el.dataset.serverSearch
    if (!event || this.short()) return
    const search = (this.search = {})
    this.timer = setTimeout(() => {
      this.old = this.list()
      const query = (this.asked = this.query())
      this.pushEvent(event, { query }, () => {
        // LiveView patches the options in the same turn. A newer search keeps waiting.
        setTimeout(() => {
          if (this.search !== search) return
          this.search = null
          this.timer = onAnswer(this, this.list(), () => this.render())
        })
      })
    }, parseInt(this.el.dataset.debounce, 10))
  },

  choose(value) {
    this.cancel()
    const changed = this.hidden.value !== value
    this.hidden.value = value
    this.input.value = this.label()
    this.active = null
    this.typed = false
    this.close()
    if (changed) {
      for (const type of ["input", "change"]) this.hidden.dispatchEvent(new Event(type, { bubbles: true }))
    }
    this.render()
  },

  onKey(e) {
    if (e.target !== this.input || isComposing(e)) return
    const step = { ArrowDown: 1, ArrowUp: -1 }[e.key]
    if (step) {
      e.preventDefault()
      this.show()
      const items = this.visible()
      if (!items.length) return
      const at = items.findIndex((item) => item.dataset.value === this.active) + step
      this.active = (items[at] ?? items.at(step < 0 ? -1 : 0)).dataset.value
      this.typed = false
      this.render()
    } else if (e.key === "Enter" && this.open) {
      e.preventDefault()
      if (this.active !== null) this.choose(this.active)
    }
  },

  destroyed() {
    this.cancel()
    this.close()
    document.removeEventListener("reset", this.onReset)
  },
}

// Slider: Zag-driven (`@zag-js/slider`, on-demand chunk). The hook root
// carries `data-zag`; the machine owns the value, pointer drag, and keyboard
// stepping while the native hidden input stays the form surface. Drag moves
// update visuals only, the release commits; keyboard steps commit
// immediately. No legacy path: every slider renders `data-zag`.
const LanternSlider = lazyZag(() => import("./zag/slider.js").then((m) => m.LanternZagSlider))

const LanternCollapse = {
  key() {
    return `lui-collapse:${this.el.id}`
  },

  restore() {
    let stored
    try { stored = localStorage.getItem(this.key()) } catch (_) {}
    if (stored === "true") this.el.setAttribute("data-collapsed", "")
    if (stored === "false") this.el.removeAttribute("data-collapsed")
    this.syncExpanded()
  },

  syncExpanded() {
    const toggle = this.el.querySelector('[data-part="collapse-toggle"]')
    if (toggle) toggle.setAttribute("aria-expanded", String(!this.el.hasAttribute("data-collapsed")))
  },

  mounted() {
    this.restore()
    this.onClick = (e) => {
      if (!e.target.closest('[data-part="collapse-toggle"]')) return
      const collapsed = this.el.toggleAttribute("data-collapsed")
      this.syncExpanded()
      try {
        localStorage.setItem(this.key(), String(collapsed))
      } catch (_) {}
    }
    this.el.addEventListener("click", this.onClick)
  },

  // LiveView patches strip client-set attributes — re-apply after every patch.
  updated() {
    this.restore()
  },
}

const LanternSelect = lazyZag(() => import("./zag/select.js").then((m) => m.LanternZagSelect))

// The toolbar of a data_table. Search, filters and sort become Flop parameters in the URL, and
// the patch goes through a link that LiveView knows, so a page needs no event handlers.
const LanternTableChrome = {
  mounted() {
    this.updated()

    this.el.addEventListener("input", ({ target }) => {
      if (target.matches('[data-part="search"]')) {
        clearTimeout(this.debounce)
        this.debounce = setTimeout(() => this.apply(), 300)
      }
      if (target.matches('[data-part="filter-search"]')) {
        const query = target.value.trim().toLowerCase()
        this.all('[data-part="add-filter"]').forEach((el) => { el.hidden = !el.textContent.toLowerCase().includes(query) })
      }
    })
    this.el.addEventListener("change", ({ target }) => {
      if (target.matches('[data-part="sort"]')) {
        const path = target.selectedOptions[0]?.dataset.sortPath
        if (path) this.patch(path)
      }
      if (target.matches('[data-part="filter-op"]')) {
        target.closest("[data-filter-editor]").querySelector('[data-part="filter"]').dataset.op = target.value
      }
      if (target.matches('[data-part="column-toggle"]')) this.saveColumns()
    })
    this.el.addEventListener("click", ({ target }) => {
      const field = target.closest('[data-part="add-filter"]')
      if (field) this.showFilter(field.dataset.field)
      // The panel opens with the list of fields.
      if (target.closest('.lui-dt-filters [data-part="trigger"]')) this.showFilter(null)
      if (target.closest('[data-part="apply-filters"]')) {
        target.closest(".lui-dt-filters")?.dispatchEvent(new CustomEvent("lantern:dialog:close"))
        this.apply(true)
      }
    })
    this.onKeydown = (e) => {
      if (e.defaultPrevented || e.altKey || e.ctrlKey || e.metaKey) return
      if (e.target?.matches?.('.lui-dt-filters input') && e.key === "Enter") {
        if (this.el.contains(e.target)) this.el.querySelector('[data-part="apply-filters"]:not([hidden])')?.click()
        return
      }
      if (!this.el.dataset.expandable) return
      const owner = e.target?.closest?.('[data-expandable="true"]')
      if (owner && owner !== this.el) return
      const leave = e.key === "Escape" && this.expanded
      if (!leave && !(e.shiftKey && e.key.toLowerCase() === "e")) return
      // A field keeps its keys, and an open popover or dialog gets Escape first.
      const fields = 'input, textarea, select, [contenteditable]:not([contenteditable="false"]), [role="textbox"]'
      const popups = ', [role="dialog"], [role="menu"], [role="listbox"], [data-part="content"], [data-part="positioner"], [aria-expanded="true"]'
      if (e.target?.closest?.(leave ? fields + popups : fields)) return
      e.preventDefault()
      this.el.querySelector('[data-part="expand"]').click()
    }
    document.addEventListener("keydown", this.onKeydown)
  },

  all(selector) { return [...this.el.querySelectorAll(selector)] },

  // One field, or the list of fields. A table with a single filter has no list.
  showFilter(field) {
    const editors = this.all("[data-filter-editor]")
    if (editors.length < 2) return
    this.el.querySelector(".lui-dt-addfilter").hidden = !!field
    this.el.querySelector('[data-part="apply-filters"]').hidden = !field
    editors.forEach((editor) => { editor.hidden = editor.dataset.filterEditor !== field })
    if (field) this.el.querySelector("[data-filter-editor]:not([hidden])")
      ?.querySelector('input, select:not([tabindex], [data-part="filter-op"]), button')?.focus()
  },

  // Hidden columns are a stylesheet of their own, so no patch and no new row brings them back.
  columnsKey() { return `lui-columns:${this.el.dataset.tableId}` },

  restoreColumns() {
    const toggles = this.all('[data-part="column-toggle"]')
    let hidden = []
    try { hidden = JSON.parse(localStorage.getItem(this.columnsKey())) || [] } catch (_) {}
    toggles.forEach((toggle) => { toggle.checked = !hidden.includes(toggle.dataset.column) })
    this.hideColumns(toggles.filter((toggle) => !toggle.checked))
  },

  saveColumns() {
    const hidden = this.all('[data-part="column-toggle"]:not(:checked)')
    try { localStorage.setItem(this.columnsKey(), JSON.stringify(hidden.map((toggle) => toggle.dataset.column))) } catch (_) {}
    this.hideColumns(hidden)
  },

  hideColumns(toggles) {
    if (!document.adoptedStyleSheets) return
    const others = [...document.adoptedStyleSheets].filter((sheet) => sheet !== this.sheet)
    this.sheet = toggles.length ? new CSSStyleSheet() : null
    const rows = `#${CSS.escape(this.el.dataset.tableId)} > .lui-table-wrap > .lui-table > * > tr`
    toggles.forEach(({ dataset }) => this.sheet.insertRule(
      `${rows} > :nth-child(${Number(dataset.cell)}):not([colspan]) { display: none }`
    ))
    document.adoptedStyleSheets = this.sheet ? [...others, this.sheet] : others
  },

  setExpanded(expanded) {
    if (expanded === this.expanded) return
    this.expanded = expanded
    this.el.dispatchEvent(new CustomEvent("lantern:table-expand", {
      bubbles: true,
      detail: { tableId: this.el.dataset.tableId, expanded },
    }))
  },

  updated() {
    this.restoreColumns()
    this.setExpanded(this.el.dataset.expanded === "true")
  },

  // A search keeps every other filter of the URL. `withPanel` is Apply: the panel then replaces
  // the filters that it has a control for.
  apply(withPanel) {
    const read = (parts) => this.all(parts).flatMap((el) => {
      const { field, op } = el.dataset
      const native = el.querySelector('[data-part="hidden-select"]')
      const values = (native ? [...native.selectedOptions] : [el]).map((one) => one.value.trim()).filter(Boolean)
      return values.length ? [{ field, op, value: op === "in" ? values : values[0] }] : []
    })
    const panel = withPanel ? read('[data-part="filter"], [data-part="filter-rich"]') : []
    const kept = JSON.parse(this.el.dataset.keepFilters || "[]").filter(({ owned }) => !(withPanel && owned))
    const search = read('[data-part="search"]').filter(({ field, op }) => !panel.some((other) => other.field === field && other.op === op))

    // Read now, not at mount: a patch changes the sort and the tab.
    const query = new URLSearchParams()
    const put = (key, value) => [value].flat().forEach((one) => query.append(Array.isArray(value) ? `${key}[]` : key, one))
    Object.entries(JSON.parse(this.el.dataset.params || "{}")).forEach(([key, value]) => put(key, value))
    ;[...kept, ...search, ...panel].forEach(({ field, op, value }, i) => {
      put(`filters[${i}][field]`, field)
      if (op && op !== "==") put(`filters[${i}][op]`, op)
      put(`filters[${i}][value]`, value)
    })
    this.patch(`${query}` ? `${this.el.dataset.path}?${query}` : this.el.dataset.path)
  },

  patch(url) {
    const a = document.createElement("a")
    a.href = url
    a.setAttribute("data-phx-link", "patch")
    a.setAttribute("data-phx-link-state", "push")
    a.hidden = true
    // Stays until the answer: its class shows that the rows are on their way.
    a.className = "phx-click-loading"
    this.el.appendChild(a)
    window.addEventListener("phx:page-loading-stop", () => a.remove(), { once: true })
    a.click()
  },

  destroyed() {
    clearTimeout(this.debounce)
    this.hideColumns([])
    document.removeEventListener("keydown", this.onKeydown)
    this.setExpanded(false)
  },
}

// The rows of a data_table. With `row_click` the whole row runs a JS command: a click or Enter
// on something interactive in it belongs to that thing. (Rows that link have a real anchor.)
// With checkboxes, Shift-click selects every row from the last box to this one.
const ROW_INTERACTIVE =
  'a, button, input, select, textarea, label, summary, [role="button"], [data-row-ignore]'

const LanternRowClick = {
  mounted() {
    const run = (row) => this.liveSocket.execJS(row, row.dataset.rowClick)
    this.el.addEventListener("click", (e) => {
      if (e.defaultPrevented || e.button !== 0) return
      if (e.target.matches(".lui-dt-check")) return this.select(e, e.target)
      const row = e.target.closest("[data-row-click]")
      const hit = e.target.closest(ROW_INTERACTIVE)
      if (row && !(hit && hit !== row && row.contains(hit))) run(row)
    })
    this.el.addEventListener("keydown", ({ key, target }) => {
      if (key === "Enter" && target.matches("[data-row-click]")) run(target)
    })
    this.updated()
  },

  // Only a script can set the third state of a checkbox.
  updated() {
    const all = this.el.querySelector(".lui-th-check input")
    if (all) all.indeterminate = "some" in all.dataset
  },

  // Remembers the id and not the box: on another page the same box stands for another row.
  select(e, box) {
    const boxes = [...this.el.querySelectorAll(".lui-dt-check")]
    const id = (one) => one.getAttribute("phx-value-id")
    const [from, to] = [boxes.findIndex((one) => id(one) === this.last), boxes.indexOf(box)].sort((a, b) => a - b)
    // A real click on each, so the server hears of every box that changes.
    if (e.shiftKey && from >= 0) boxes.slice(from, to + 1).forEach((one) => { if (one.checked !== box.checked) one.click() })
    this.last = id(box)
  },
}

const TILE_INTERACTIVE =
  'a, button, input, select, textarea, label, summary, [role="button"], [data-tile-ignore]'

const LanternMediaTile = {
  mounted() {
    this.toggle = () => {
      if (this.el.dataset.selectable !== "true") return
      const nextSelected = this.el.dataset.selected !== "true"
      const eventName = this.el.dataset.tileSelect

      if (eventName && this.pushEvent) {
        this.pushEvent(eventName, { id: this.el.id, selected: nextSelected })
      } else {
        const checkbox = this.el.querySelector('[data-part="selection"] [role="checkbox"]')
        if (checkbox) {
          checkbox.setAttribute("data-checked", String(nextSelected))
          checkbox.setAttribute("aria-checked", String(nextSelected))
        }
        this.el.dataset.selected = String(nextSelected)
        this.el.setAttribute("aria-selected", String(nextSelected))
        this.el.dispatchEvent(
          new CustomEvent("lantern:tile:select", {
            bubbles: true,
            detail: { id: this.el.id, selected: nextSelected },
          })
        )
      }
    }

    this.onClick = (e) => {
      if (e.defaultPrevented || e.button !== 0) return
      const checkbox = e.target.closest('[data-part="selection"] [role="checkbox"]')
      if (checkbox) {
        this.toggle()
        return
      }
      const interactive = e.target.closest(TILE_INTERACTIVE)
      if (interactive && interactive !== this.el) return

      if (this.el.dataset.selectable === "true") {
        this.toggle()
      }
    }

    this.onKeydown = (e) => {
      if (!e.target.closest('[data-part="selection"] [role="checkbox"]')) return
      if (e.key === " " || e.key === "Enter") {
        e.preventDefault()
        this.toggle()
      }
    }

    this.onImageError = (e) => {
      const image = e.target.closest('[data-part="image"]')
      if (!image) return
      image.hidden = true
      const empty = this.el.querySelector('[data-part="empty"]')
      if (empty) empty.hidden = false
      this.el.dataset.empty = "true"
    }

    this.el.addEventListener("click", this.onClick)
    this.el.addEventListener("keydown", this.onKeydown)
    this.el.addEventListener("error", this.onImageError, true)
  },

  destroyed() {
    this.el.removeEventListener("click", this.onClick)
    this.el.removeEventListener("keydown", this.onKeydown)
    this.el.removeEventListener("error", this.onImageError, true)
  },
}

// Runtime theming: loads persisted --lantern-* overrides and injects them as a
// stylesheet (light overrides on :root/.light, dark overrides on .dark and the
// system media query), so user-selected themes track the active theme instead
// of clobbering both. Update via window "lantern:set-theme" CustomEvent or the
// server push_event of the same name ({reset: true} clears). Persisted per
// data-storage-key in localStorage.
// Overrides live in a constructed stylesheet: a strict CSP allows it, and
// setProperty drops a value that tries to leave its declaration.
let themeSheet = null
function setThemeOverrides(light, dark) {
  if (!document.adoptedStyleSheets) return
  const others = [...document.adoptedStyleSheets].filter((sheet) => sheet !== themeSheet)
  themeSheet = light ? new CSSStyleSheet() : null
  document.adoptedStyleSheets = themeSheet ? [...others, themeSheet] : others
  const rule = (css, values, i) => {
    themeSheet.insertRule(css, i)
    const added = themeSheet.cssRules[i]
    const { style } = added.cssRules?.[0] || added
    for (const [k, v] of Object.entries(values)) style.setProperty(`--lantern-${k.replace(/_/g, "-")}`, v)
  }
  if (!themeSheet) return
  rule(":root, .light {}", light, 0)
  rule(".dark {}", dark, 1)
  rule("@media (prefers-color-scheme: dark) { :root:not(.light) {} }", dark, 2)
}

const LanternTheme = {
  mounted() {
    this.key = this.el.dataset.storageKey || "lui-theme"
    try {
      this.config = JSON.parse(localStorage.getItem(this.key) || "null")
    } catch (_) {
      this.config = null
    }
    this.apply()
    this.applyPreset()

    this.onSet = (e) => this.set(e.detail)
    window.addEventListener("lantern:set-theme", this.onSet)
    this.handleEvent("lantern:set-theme", (config) => this.set(config))
  },

  set(config) {
    if (!config || config.reset) {
      this.config = null
      try {
        localStorage.removeItem(this.key)
      } catch (_) {}
    } else {
      this.config = { ...(this.config || {}), ...config }
      try {
        localStorage.setItem(this.key, JSON.stringify(this.config))
      } catch (_) {}
    }
    this.apply()
  },

  apply() {
    const html = document.documentElement
    const { light, dark, radius, density } = this.config || {}
    const map = (values) => ({ ...values, ...(radius && { radius }) })
    setThemeOverrides(this.config && map(light), map(dark))

    if (density) html.setAttribute("data-lantern-density", density)
    else html.removeAttribute("data-lantern-density")
  },

  updated() {
    this.applyPreset()
  },

  // Built-in preset from `<Theme.theme preset="...">`: a data attribute on
  // <html> that the preset scope in lantern_ui_theme.css keys off. Independent
  // of persisted overrides; a nil preset removes only the value it set.
  applyPreset() {
    const html = document.documentElement
    const preset = this.el.dataset.preset
    // "shadcn-app" = the shadcn theme plus its dense app overlay.
    const [theme, overlay] = preset === "shadcn-app" ? ["shadcn", "app"] : [preset, null]
    if (theme) html.setAttribute("data-lantern-theme", theme)
    else if (html.getAttribute("data-lantern-theme")) html.removeAttribute("data-lantern-theme")
    if (overlay) html.setAttribute("data-lantern-preset", overlay)
    else html.removeAttribute("data-lantern-preset")
  },

  destroyed() {
    window.removeEventListener("lantern:set-theme", this.onSet)
  },
}

export const runtime = { position, trackPosition, trapFocus, onDismiss, installBehaviours }

// `LanternUI.open_dialog/2` and `close_dialog/2`, from the page or from the server.
function followDialogEvents(hook) {
  for (const [name, run] of Object.entries({ open: () => hook.show(), close: () => hook.hide() })) {
    const event = `lantern:dialog:${name}`
    hook.el.addEventListener(event, run)
    hook.handleEvent(event, ({ id }) => id === hook.el.id && run())
  }
}

const LanternModalLegacy = {
  // The SERVER owns `open` for this overlay: the component renders
  // `data-open={@open || nil}` and `hidden={!@open}` from an assign. Without
  // this, the hook only ever learns about opening in `mounted()`, so a sheet
  // opened by a LiveView patch leaves `this.open === false` — and `hide()`
  // starts with `if (!this.open) return`, so the close button, Escape, and the
  // backdrop ALL silently no-op. The overlay is visible and unclosable.
  //
  // Follow the DOM rather than assert over it (the opposite of LanternCommand,
  // where the hook owns the state and re-asserts `hidden`).
  updated() {
    this.el.dataset.open != null ? this.show() : this.hide()
  },
  mounted() {
    this.panel = this.el.querySelector('[data-part="panel"]')

    followDialogEvents(this)

    this.el.querySelectorAll('[data-part="close"]').forEach((btn) =>
      btn.addEventListener("click", () => this.hide())
    )

    if (this.el.dataset.open != null) this.show()
  },

  show() {
    if (this.open) return
    this.open = true
    this.el.hidden = false
    // Not `enterLayer`: hand-rolled roots are not styled for the top layer.
    claimEscape(this.el)
    this.cleanup = [
      lockScroll(),
      () => leaveLayer(this.el),
      trapFocus(this.panel, this.el.dataset.initialFocus),
      onDismiss(this.panel, (reason) => {
        const { closeOnEsc, closeOnOutside } = this.el.dataset
        if ((reason === "escape" ? closeOnEsc : closeOnOutside) === "true") this.hide()
      }),
    ]
  },

  hide() {
    if (!this.open) return
    this.open = false
    this.cleanup.forEach((fn) => fn())
    this.el.hidden = true
  },

  destroyed() {
    this.hide()
  },
}

// ── Modal ────────────────────────────────────────────────────────────────────
//
// `LanternModal` serves two implementations behind one public hook name.
// Roots carrying `data-zag` (every `<.modal>` and `<.alert_dialog>`) run the
// Zag state machine, loaded on demand. Everything else — notably hand-rolled
// dialog markup — stays on the legacy hook, so `LanternUI.open_dialog/close_dialog` keep working there.
const LanternModal = lazyZag(() => import("./zag/dialog.js").then((m) => m.LanternZagDialog), LanternModalLegacy)

// ── Command palette ──────────────────────────────────────────────────────────
//
// Modal combobox over a listbox. Same dialog runtime as the modal (focus trap,
// scroll lock, Escape/backdrop dismissal) plus a global Meta/Ctrl+<hotkey>.
//
// With `on_search` the server renders exactly what it wants shown; without it
// the hook filters. The hook owns: the query push (debounced), the highlight,
// and aria-activedescendant. It also pushes selection, so the component carries no
// phx-change/phx-submit and no <form> that could collide with a host app's own
// test selectors.
const LanternCommand = {
  mounted() {
    this.open = false
    this.activeIndex = -1
    this.moved = false // the first item is marked until people move the mark
    this.waiting = null // the search that is waiting for its answer
    this.capture()

    this.el.addEventListener("click", (e) => {
      const item = e.target.closest('[data-part="item"]')
      if (item && !item.disabled) this.select(item)
    })
    this.el.addEventListener("input", (e) => {
      if (e.target === this.input) this.search(parseInt(this.el.dataset.debounce, 10))
    })
    this.el.addEventListener("keydown", (e) => this.onKey(e))
    this.onHotkey = (e) => {
      const pressed = (e.metaKey || e.ctrlKey) && e.key.toLowerCase() === this.el.dataset.hotkey?.toLowerCase()
      if (!pressed || e.defaultPrevented) return // another palette on the page may have the same key
      e.preventDefault()
      this.open ? this.hide() : this.show()
    }

    document.addEventListener("keydown", this.onHotkey)
    followDialogEvents(this)

    this.filter()
    if (this.el.dataset.open != null) this.show()
  },

  capture() {
    this.panel = this.el.querySelector('[data-part="panel"]')
    this.input = this.el.querySelector('[data-part="input"]')
    this.list = this.el.querySelector('[data-part="list"]')
    this.emptyEl = this.el.querySelector('[data-part="empty"]')
    this.status = this.el.querySelector('[data-part="status"]')
  },

  beforeUpdate() {
    const { id, dataset } = this.items()[this.activeIndex] ?? {}
    this.before = {
      moved: this.moved && { id, value: dataset?.value },
      focused: document.activeElement === this.input,
      query: this.input.value,
      list: this.list.textContent,
      serverOpen: this.el.dataset.open != null,
    }
  },

  updated() {
    const { moved, query, focused, list, serverOpen } = this.before
    this.capture()
    if (this.open && !this.waiting && this.list.textContent !== list) this.prompt = false
    // Re-assert visibility. The server renders `hidden={!@open}` and @open
    // defaults to false, so EVERY patch caused by on_search re-adds the
    // attribute and the palette disappears mid-typing — while the hook still
    // believes it is open, so the next hotkey press "closes" an already
    // invisible palette and you have to press it twice.
    //
    // Other overlay hooks omit this safely because their contents are rarely
    // server-patched while open. A search palette's contents are patched on
    // every keystroke, so here it is the normal case rather than an edge one.
    this.el.hidden = !this.open
    // The server re-renders the input without a value attribute; morphdom can
    // still drop the live value when the node is replaced outright.
    if (this.input.value !== query) this.input.value = query
    const open = this.el.dataset.open != null
    if (open !== serverOpen) open ? this.show() : this.hide()
    this.filter()
    this.mark(moved)
    if (focused && this.open) this.input.focus()
  },

  // pushEvent goes to the parent LiveView. When the palette is rendered from a
  // LiveComponent that is the wrong target — the parent would have to define
  // handlers it does not own — so route to the component when phx-target is
  // present.
  //
  // Keep this name distinct from every other method on the hook. An object
  // literal silently keeps only the LAST definition of a duplicated key, so a
  // second `push` further down shadowed this router entirely: the LiveComponent
  // routing became dead code and the surviving method recursed into itself on
  // every keystroke.
  pushTo(event, payload, onReply) {
    const target = this.el.getAttribute("phx-target")
    if (target) {
      this.pushEventTo(target, event, payload, onReply)
    } else {
      this.pushEvent(event, payload, onReply)
    }
  },

  items() {
    return [...this.el.querySelectorAll('[data-part="item"]')].filter((i) => !i.disabled && !i.hidden)
  },

  matches(item) {
    return item.textContent.toLowerCase().includes(this.input.value.trim().toLowerCase())
  },

  /** Without `on_search` the items are all here, and typing hides the others. */
  filter() {
    if (!this.el.dataset.onSearch) {
      this.el.querySelectorAll('[data-part="item"]').forEach((item) => { item.hidden = !this.matches(item) })
    }
    this.syncEmpty()
  },

  /** Marks the item people moved to while it is there, or else the first one. */
  mark(moved) {
    const items = this.items()
    const same = ({ id, dataset }) => (moved.value ? dataset.value === moved.value : id === moved.id)
    const index = moved ? items.findIndex(same) : -1
    this.moved = index >= 0
    // These may still be the old results. Then only a match counts.
    const old = this.old === this.list.textContent
    const first = !this.open || this.waiting ? -1 : items.findIndex((item) => !old || this.matches(item))
    this.setActive(this.moved ? index : first)
  },

  // Visibility only, never filtering: an explicit empty state must not sit
  // alongside results when a patch races the consumer's own `:if`.
  syncEmpty() {
    const none = this.items().length === 0
    // A listbox has options. Without any this is just a place for the text.
    this.list?.setAttribute("role", none ? "group" : "listbox")
    this.input?.setAttribute("aria-expanded", String(!none))
    if (this.emptyEl) this.emptyEl.hidden = !none
    const text = (none && this.emptyEl?.textContent.trim()) || ""
    if (this.status && this.status.textContent !== text) this.status.textContent = text
  },

  show() {
    if (this.open) return
    this.open = true
    this.el.hidden = false
    enterLayer(this.el)
    this.input.value = ""
    this.cleanup = [
      lockScroll(),
      trapFocus(this.panel, '[data-part="input"]'),
      onDismiss(this.panel, (reason) => {
        const { closeOnEsc, closeOnOutside } = this.el.dataset
        if ((reason === "escape" ? closeOnEsc : closeOnOutside) != null) this.hide()
      }),
    ]
    this.search(0)
  },

  hide() {
    if (!this.open) return
    this.open = false
    this.waiting = null
    clearTimeout(this.searchTimer)
    this.cleanup.forEach((fn) => fn())
    this.setActive(-1)
    leaveLayer(this.el)
    this.el.hidden = true
  },

  search(delay) {
    clearTimeout(this.searchTimer)
    const event = this.el.dataset.onSearch
    const search = (this.waiting = event ? {} : null)
    this.filter()
    this.mark()
    if (!event) return
    const push = () => {
      this.old = this.list.textContent
      this.pushTo(event, { query: this.input.value.trim() }, () => {
        if (this.waiting !== search) return // a newer one is on its way, or the palette is closed
        this.waiting = null
        this.searchTimer = onAnswer(this, this.list.textContent, () => this.moved || this.mark())
      })
    }
    delay ? (this.searchTimer = setTimeout(push, delay)) : push()
  },

  select(item) {
    // An item carrying its own phx-click is already handled by LiveView —
    // pushing on_select too would fire the consumer's handler twice.
    const event = this.el.dataset.onSelect
    if (event && !item.hasAttribute("phx-click")) {
      this.pushTo(event, { value: item.dataset.value ?? null })
    }
    if (this.el.dataset.closeOnSelect != null) this.hide()
  },

  setActive(index) {
    this.activeIndex = index
    const active = this.items()[index]
    const all = this.el.querySelectorAll('[data-part="item"]')
    for (const item of all) item.setAttribute("aria-selected", String(item === active))
    markActive(this.input, all, active)
  },

  onKey(e) {
    const items = this.items()
    if (!this.open || !items.length || isComposing(e)) return
    const last = items.length - 1
    const at = this.activeIndex
    const to = { ArrowDown: at < last ? at + 1 : 0, ArrowUp: at > 0 ? at - 1 : last, Home: 0, End: last }[e.key]
    if (to !== undefined) {
      this.moved = true
      this.setActive(to)
    } else if (e.key === "Enter" && items[at]) {
      // A real click, so that an item's own phx-click runs too.
      items[at].click()
    } else return
    e.preventDefault()
  },

  destroyed() {
    this.hide()
    document.removeEventListener("keydown", this.onHotkey)
  },
}

// Sheet: Zag-driven (`@zag-js/dialog`, on-demand chunk) with the slide-from-
// edge panel and the `data-closing` exit keyframe. Same open/close contracts
// as the modal (`lantern:dialog:*` DOM + server events, server `data-open`
// ownership). No legacy path: every sheet renders `data-zag`.
const LanternSheet = lazyZag(() => import("./zag/sheet.js").then((m) => m.LanternZagSheet))

// ── Dropdown menu ────────────────────────────────────────────────────────────
//
// Zag-driven (`@zag-js/menu`, on-demand chunk).
// The hook root carries `data-zag`; the machine owns open state, arrow-key /
// Home/End navigation, typeahead, and positioning. Any `[role="menuitem"]`
// click still closes. No legacy path: every dropdown renders `data-zag`.
const LanternDropdown = lazyZag(() => import("./zag/menu.js").then((m) => m.LanternZagDropdown))

// Menubar: one horizontal row of role=menuitem triggers with roving tabindex
// (ArrowLeft/ArrowRight wrap, Home/End jump). ArrowDown/Enter/Space open the
// submenu on its first item, ArrowUp on its last. While a submenu is open,
// ArrowRight/ArrowLeft move to the adjacent top-level item and open its
// submenu; Escape closes and returns focus to the top-level item.
const menuItems = (menu) =>
  [...menu.querySelectorAll('[role="menuitem"]:not([disabled]):not([data-disabled])')]

const rove = (items, target) => {
  items.forEach((el) => el.setAttribute("tabindex", el === target ? "0" : "-1"))
  target.focus()
}

const menuNav = (key, items) => {
  const idx = items.indexOf(document.activeElement)
  if (key === "ArrowDown") return items[(idx + 1) % items.length]
  if (key === "ArrowUp") return items[(Math.max(idx, 0) - 1 + items.length) % items.length]
  if (key === "Home") return items[0]
  if (key === "End") return items[items.length - 1]
}

const LanternMenubar = {
  mounted() {
    this.openTrigger = null
    this.cleanup = []

    this.updated()

    this.el.addEventListener("click", (e) => {
      const trigger = e.target.closest('[data-part="trigger"]')
      if (trigger) {
        this.openTrigger === trigger ? this.close() : this.openMenu(trigger)
      } else if (e.target.closest('[role="menuitem"]')) {
        // Closing via activation returns focus to the top-level trigger
        // (close() hides while focus is inside, which would drop it on <body>).
        const opener = this.openTrigger
        this.close()
        if (opener) opener.focus()
      }
    })

    this.el.addEventListener("keydown", (e) => {
      const triggers = this.triggers()
      const onTrigger = e.target.closest('[data-part="trigger"]')

      if (onTrigger) {
        let next = null
        const idx = triggers.indexOf(onTrigger)
        if (e.key === "ArrowRight") next = triggers[(idx + 1) % triggers.length]
        else if (e.key === "ArrowLeft") next = triggers[(idx - 1 + triggers.length) % triggers.length]
        else if (e.key === "Home") next = triggers[0]
        else if (e.key === "End") next = triggers[triggers.length - 1]
        else if (e.key === "ArrowDown" || e.key === "ArrowUp") {
          e.preventDefault()
          this.openMenu(onTrigger, e.key === "ArrowUp" ? "last" : "first")
          return
        }
        if (next) {
          e.preventDefault()
          const wasOpen = this.openTrigger !== null
          rove(triggers, next)
          if (wasOpen) this.openMenu(next)
        }
        return
      }

      const menu = e.target.closest('[data-part="menu"]')
      if (!menu || !this.openTrigger) return
      const items = menuItems(menu)
      const next = items.length > 0 && menuNav(e.key, items)
      if (next) {
        e.preventDefault()
        rove(items, next)
      } else if (e.key === "ArrowRight" || e.key === "ArrowLeft") {
        e.preventDefault()
        const dir = e.key === "ArrowRight" ? 1 : -1
        const idx = triggers.indexOf(this.openTrigger)
        const adjacent = triggers[(idx + dir + triggers.length) % triggers.length]
        rove(triggers, adjacent)
        this.openMenu(adjacent)
      } else if (e.key === "Tab") {
        this.close()
      }
    })
  },

  // One tab stop, also when a patch adds, disables or enables a menu.
  updated() {
    const triggers = this.triggers()
    const stop = triggers.find((t) => t.getAttribute("tabindex") === "0") || triggers[0]
    triggers.forEach((t) => t.setAttribute("tabindex", t === stop ? "0" : "-1"))
  },

  triggers() {
    return [...this.el.querySelectorAll('[data-part="trigger"]:not([disabled])')]
  },

  menuFor(trigger) {
    return document.getElementById(trigger.getAttribute("aria-controls"))
  },

  openMenu(trigger, focusTarget = "first") {
    this.close()
    const menu = this.menuFor(trigger)
    if (!menu) return
    this.openTrigger = trigger
    // Keep the roving tabindex in sync on every open path (mouse click
    // included): the focused menubar item must be the single tab stop.
    rove(this.triggers(), trigger)
    menu.hidden = false
    this.cleanup.push(trackPosition(trigger, menu))
    trigger.setAttribute("aria-expanded", "true")
    const items = menuItems(menu)
    const target = focusTarget === "last" ? items[items.length - 1] : items[0]
    if (target) rove(items, target)
    this.cleanup.push(
      onDismiss(
        menu,
        (reason) => {
          this.close()
          // Rove, not just focus: the trigger must also become the single
          // tab stop so tabbing away and back lands on it.
          if (reason === "escape") rove(this.triggers(), trigger)
        },
        { anchor: trigger },
      ),
    )
  },

  close() {
    if (!this.openTrigger) return
    const menu = this.menuFor(this.openTrigger)
    this.cleanup?.forEach((fn) => fn())
    this.cleanup = []
    if (menu) menu.hidden = true
    this.openTrigger.setAttribute("aria-expanded", "false")
    this.openTrigger = null
  },

  destroyed() {
    this.cleanup?.forEach((fn) => fn())
  },
}

// ── Tooltip ────────────────────────────────────────────────────────────────
//
// Zag-driven (`@zag-js/tooltip`, on-demand chunk). The hook root carries
// `data-zag`; the machine owns open state, hover/focus timing, and
// positioning. There is no legacy path — every tooltip renders `data-zag`.
const LanternTooltip = lazyZag(() => import("./zag/tooltip.js").then((m) => m.LanternZagTooltip))

// ── Switch ─────────────────────────────────────────────────────────────────
//
// Zag-driven (`@zag-js/switch`, on-demand chunk). Native inputs stay the form
// surface; the machine owns checked state. No legacy path — the switch was
// hook-free before, every instance renders `data-zag`.
const LanternSwitch = lazyZag(() => import("./zag/switch.js").then((m) => m.LanternZagSwitch))

// ── Radio group ────────────────────────────────────────────────────────────
//
// Zag-driven (`@zag-js/radio-group`, on-demand chunk). Native radio inputs
// stay the form surface; the machine owns the value and arrow-key nav.
// No legacy path — the radio group was hook-free before, every instance
// renders `data-zag`.
const LanternRadio = lazyZag(() => import("./zag/radio_group.js").then((m) => m.LanternZagRadioGroup))

// ── Toasts ─────────────────────────────────────────────────────────────────
//
// Notification stack driven by LiveView push_event("lantern:toast", payload).
const LanternToast = {
  mounted() {
    this.timers = new Set()
    this.toastTimers = new Map()
    this.toastOrder = Date.now() * 1000
    this.clientEl = this.el.querySelector('[data-part="client"]')
    this.expanded = false
    this.hovered = false
    this.focusWithin = false
    this.onPointerEnter = () => { this.hovered = true; this.syncExpanded() }
    this.onPointerLeave = () => { this.hovered = false; this.syncExpanded() }
    this.onFocusIn = () => { this.focusWithin = true; this.syncExpanded() }
    this.onFocusOut = (event) => {
      if (!this.el.contains(event.relatedTarget)) { this.focusWithin = false; this.syncExpanded() }
    }
    this.onVisibilityChange = () => document.visibilityState === "hidden" ? this.pauseAll() : this.resumeAll()
    this.onClick = (event) => {
      const close = event.target.closest?.('[data-part="close"]')
      if (close && this.el.contains(close)) {
        const toast = close.closest(".lui-toast")
        if (!toast?.dataset.flashKey) this.remove(toast)
        return
      }
      const action = event.target.closest?.('[data-part="action"]')
      if (!action || !this.el.contains(action)) return
      const toast = action.closest(".lui-toast")
      if (action.dataset.event) this.pushEvent(action.dataset.event, {})
      this.remove(toast)
    }
    this.el.addEventListener("pointerenter", this.onPointerEnter)
    this.el.addEventListener("pointerleave", this.onPointerLeave)
    this.el.addEventListener("focusin", this.onFocusIn)
    this.el.addEventListener("focusout", this.onFocusOut)
    this.el.addEventListener("click", this.onClick)
    document.addEventListener("visibilitychange", this.onVisibilityChange)
    this.handleEvent("lantern:toast", (toast) => this.add(toast))
    this.el.querySelectorAll(".lui-toast").forEach((toast) => this.initializeToast(toast))
    this.syncTimers()
    // Top layer, like every other overlay; re-raised above panels opened later.
    enterLayer(this.el)
  },

  updated() {
    this.el.querySelectorAll(".lui-toast").forEach((toast) => this.initializeToast(toast))
    const current = new Set(this.el.querySelectorAll(".lui-toast"))
    for (const [toast, state] of this.toastTimers) {
      if (current.has(toast)) continue
      this.clearTimer(state.timer)
      this.toastTimers.delete(toast)
    }
    this.enforceLimit()
    this.syncTimers()
  },

  add({ kind = "info", message = "", title = null, duration = 4000, action = null } = {}) {
    const toast = document.createElement("div")
    toast.className = "lui-toast lui-toast-in"
    toast.dataset.kind = kind || "info"
    if (title) {
      const header = document.createElement("div")
      header.className = "lui-toast-header"
      const heading = document.createElement("strong")
      heading.className = "lui-toast-title"
      heading.textContent = String(title)
      header.append(heading, this.closeButton())
      toast.appendChild(header)
    }

    const body = document.createElement("div")
    body.className = "lui-toast-body"
    const copy = document.createElement("p")
    copy.className = "lui-toast-message"
    copy.textContent = message == null ? "" : String(message)
    body.appendChild(copy)
    if (!title) body.appendChild(this.closeButton())
    toast.appendChild(body)

    if (action && typeof action.label === "string" && typeof action.event === "string") {
      const actions = document.createElement("div")
      actions.className = "lui-toast-actions"
      const button = document.createElement("button")
      button.type = "button"
      button.className = "lui-btn"
      button.dataset.part = "action"
      button.dataset.size = "sm"
      button.dataset.variant = "solid"
      button.dataset.color = "primary"
      button.dataset.event = action.event
      button.textContent = action.label
      actions.appendChild(button)
      toast.appendChild(actions)
    }

    this.clientEl.insertBefore(toast, this.clientEl.firstChild)
    this.initializeToast(toast, duration)
    this.enforceLimit()
    this.syncTimers()
  },

  closeButton() {
    const close = document.createElement("button")
    close.type = "button"
    close.className = "lui-toast-close"
    close.dataset.part = "close"
    close.setAttribute("aria-label", "Close notification")
    close.textContent = "×"
    return close
  },

  initializeToast(toast, duration = 4000) {
    if (toast.dataset.initialized) return
    toast.dataset.initialized = "true"
    const ms = toast.dataset.flashKey
      ? 0
      : Number.isInteger(duration) && duration >= 0 ? duration : 4000
    toast.dataset.createdAt ||= String(++this.toastOrder)
    toast.style.setProperty("--duration", `${ms}ms`)
    if (ms === 0) return
    const progress = document.createElement("span")
    progress.className = "lui-toast-progress"
    progress.setAttribute("aria-hidden", "true")
    toast.appendChild(progress)
    this.toastTimers.set(toast, { remaining: ms, timer: null, startedAt: null })
  },

  startTimer(toast) {
    const state = this.toastTimers.get(toast)
    if (!state || state.timer || state.remaining <= 0) return
    state.startedAt = Date.now()
    state.timer = this.setTimer(() => this.remove(toast), state.remaining)
  },

  pauseTimer(toast) {
    const state = this.toastTimers.get(toast)
    if (!state?.timer) return
    state.remaining = Math.max(0, state.remaining - (Date.now() - state.startedAt))
    this.clearTimer(state.timer)
    state.timer = null
    state.startedAt = null
  },

  pauseAll() {
    this.el.dataset.paused = "true"
    this.syncTimers()
  },

  resumeAll() {
    if (this.expanded || document.visibilityState === "hidden") return
    delete this.el.dataset.paused
    this.syncTimers()
  },

  // Only the newest timed toast counts down; the ones behind it keep their full
  // time and take over one at a time as the front one leaves.
  syncTimers() {
    const running = !this.expanded && document.visibilityState !== "hidden"
    const front = [...this.toastTimers.keys()]
      .filter((toast) => toast.isConnected && !toast.classList.contains("lui-toast-out"))
      .sort((a, b) => Number(b.dataset.createdAt) - Number(a.dataset.createdAt))[0]
    this.activeToast = running ? front : null
    for (const toast of this.toastTimers.keys()) {
      if (toast === this.activeToast) this.startTimer(toast)
      else this.pauseTimer(toast)
    }
    this.updateDeck()
  },

  syncExpanded() {
    const expanded = this.hovered || this.focusWithin
    this.expanded = expanded
    this.el.dataset.expanded = expanded ? "true" : "false"
    if (expanded) this.pauseAll()
    else this.resumeAll()
  },

  updateDeck() {
    const max = Math.min(Math.max(Number(this.el.dataset.max) || 3, 1), 10)
    const toasts = [...this.el.querySelectorAll(".lui-toast")]
      .sort((a, b) => Number(b.dataset.createdAt) - Number(a.dataset.createdAt))
    toasts.forEach((toast, index) => {
      toast.style.setProperty("--toast-index", index)
      toast.dataset.stackBack = index > 0 ? "true" : "false"
      toast.dataset.stackHidden = !this.expanded && index >= max ? "true" : "false"
      toast.dataset.paused = toast === this.activeToast ? "false" : "true"
    })
  },

  enforceLimit() {
    const toasts = [...this.el.querySelectorAll(".lui-toast")]
    while (toasts.length > 10) {
      const toast = toasts.slice(10).reverse().find((item) => !item.dataset.flashKey)
      if (!toast) break
      this.clearTimer(this.toastTimers.get(toast)?.timer)
      this.toastTimers.delete(toast)
      toast.remove()
      toasts.splice(toasts.indexOf(toast), 1)
    }
  },

  remove(toast) {
    if (!toast || !toast.parentNode) return
    if (toast.classList.contains("lui-toast-out")) return
    this.clearTimer(this.toastTimers.get(toast)?.timer)
    this.toastTimers.delete(toast)
    toast.classList.remove("lui-toast-in")
    toast.classList.add("lui-toast-out")
    this.syncTimers()
    this.setTimer(() => {
      toast.remove()
      this.updateDeck()
    }, 400)
  },

  setTimer(callback, ms) {
    const timer = setTimeout(() => {
      this.timers.delete(timer)
      callback()
    }, ms)
    this.timers.add(timer)
    return timer
  },

  clearTimer(timer) {
    if (!timer) return
    clearTimeout(timer)
    this.timers.delete(timer)
  },

  destroyed() {
    this.el.removeEventListener("pointerenter", this.onPointerEnter)
    this.el.removeEventListener("pointerleave", this.onPointerLeave)
    this.el.removeEventListener("focusin", this.onFocusIn)
    this.el.removeEventListener("focusout", this.onFocusOut)
    this.el.removeEventListener("click", this.onClick)
    document.removeEventListener("visibilitychange", this.onVisibilityChange)
    this.timers?.forEach((timer) => clearTimeout(timer))
    this.timers.clear()
    this.toastTimers.clear()
  },
}

// ── Accordion ─────────────────────────────────────────────────────────────
//
// Zag-driven (`@zag-js/accordion`, on-demand chunk). The hook root carries
// `data-zag`; the machine owns expanded state, single/multiple-open
// enforcement, and arrow-key navigation. Item identity is the stable
// server-rendered item id; nested accordions stay isolated. No legacy path:
// every accordion renders `data-zag`.
const LanternAccordion = lazyZag(() => import("./zag/accordion.js").then((m) => m.LanternZagAccordion))

const LanternActionBar = {
  mounted() {
    this._syncPromotion = () => {
      const width = this.el.getBoundingClientRect().width
      // Keep these CSS-pixel cutoffs aligned with the action-bar container queries.
      const promoted = width > 1100 ? 3 : width >= 740 ? 2 : 1
      this.el.setAttribute("data-promoted", String(promoted))
    }

    this._syncNoticeDismissal = () => {
      const notice = this.el.querySelector("[data-action-bar-notice]")
      if (!notice || this.el.dataset.dismissalEvent) return

      const key = notice.dataset.dismissalKey
      const serverDismissed = notice.dataset.serverDismissed === "true"
      if (serverDismissed) {
        notice.hidden = true
        return
      }

      let stored = false
      if (key) {
        try {
          stored = localStorage.getItem(`lantern:notice:${key}`) === "dismissed"
        } catch (_) {
          // Private browsing and storage quotas do not prevent this page from working.
        }
      }

      notice.hidden = stored || this._fallbackDismissedKey === key
    }

    this._onDismissClick = (event) => {
      const dismiss = event.target.closest?.("[data-part='dismiss']")
      const notice = this.el.querySelector("[data-action-bar-notice]")
      if (!dismiss || !notice || !notice.contains(dismiss) || this.el.dataset.dismissalEvent) return

      const key = notice.dataset.dismissalKey
      if (!key) return
      this._fallbackDismissedKey = key
      try {
        localStorage.setItem(`lantern:notice:${key}`, "dismissed")
      } catch (_) {
        // Keep the dismissal for this mounted page even if storage is unavailable.
      }
      notice.hidden = true
    }

    this._syncPromotion()
    if (typeof ResizeObserver !== "undefined") {
      this._promotionObserver = new ResizeObserver(this._syncPromotion)
      this._promotionObserver.observe(this.el)
    } else {
      this.el.ownerDocument.defaultView.addEventListener("resize", this._syncPromotion)
    }

    this.el.addEventListener("click", this._onDismissClick)
    this._syncNoticeDismissal()
  },

  updated() {
    this._syncPromotion?.()
    this._syncNoticeDismissal?.()
  },

  destroyed() {
    this._promotionObserver?.disconnect()
    this.el.ownerDocument.defaultView.removeEventListener("resize", this._syncPromotion)
    this.el.removeEventListener("click", this._onDismissClick)
  },
}

const LanternThumbnail = {
  mounted() {
    this.onShow = () => this.showPreview()
    this.onHide = () => this.hidePreview()
    this.onKey = (event) => { if (event.key === "Escape") this.hidePreview() }
    this.onPosition = () => this.positionPreview()
    this.el.addEventListener("mouseenter", this.onShow)
    this.el.addEventListener("mouseleave", this.onHide)
    this.el.addEventListener("focus", this.onShow)
    this.el.addEventListener("blur", this.onHide)
    this.el.addEventListener("keydown", this.onKey)
    this.el.ownerDocument.defaultView.addEventListener("scroll", this.onPosition, true)
    this.el.ownerDocument.defaultView.addEventListener("resize", this.onPosition)
    // A source that fails to load shows the same placeholder as a missing one.
    this.onError = () => { this.brokenSrc = this.el.dataset.previewSrc; this.markBroken() }
    // Capture on the button: `error` does not bubble, and a patch may replace the <img>.
    this.el.addEventListener("error", this.onError, true)
    const img = this.el.querySelector("img")
    if (img && img.complete && img.naturalWidth === 0) this.onError()
  },
  updated() {
    if (this.preview) this.preview.querySelector("img").src = this.el.dataset.previewSrc || ""
    this.markBroken()
    this.positionPreview()
  },
  markBroken() {
    const broken = this.brokenSrc != null && this.brokenSrc === this.el.dataset.previewSrc
    this.el.toggleAttribute("data-broken", broken)
  },
  showPreview() {
    if (!this.el.dataset.previewSrc || this.el.hasAttribute("data-broken")) return
    if (!this.preview) {
      this.preview = this.el.ownerDocument.createElement("div")
      this.preview.className = "lui-thumbnail-preview"
      this.preview.setAttribute("role", "img")
      this.preview.setAttribute("aria-label", this.el.dataset.previewAlt || "Image preview")
      const img = this.el.ownerDocument.createElement("img")
      img.alt = ""
      img.src = this.el.dataset.previewSrc
      this.preview.append(img)
      this.el.ownerDocument.body.append(this.preview)
    }
    this.positionPreview()
  },
  positionPreview() {
    if (!this.preview) return
    const win = this.el.ownerDocument.defaultView
    const rect = this.el.getBoundingClientRect()
    const size = this.preview.getBoundingClientRect().width
    const gap = 8
    const right = rect.right + gap
    const left = rect.left - size - gap
    if (right + size <= win.innerWidth - gap || left >= gap) {
      this.preview.style.left = `${right + size <= win.innerWidth - gap ? right : left}px`
      this.preview.style.top = `${Math.max(gap, Math.min(rect.top, win.innerHeight - size - gap))}px`
    } else {
      const below = rect.bottom + gap
      this.preview.style.left = `${Math.max(gap, Math.min(rect.left, win.innerWidth - size - gap))}px`
      this.preview.style.top = `${below + size <= win.innerHeight - gap ? below : Math.max(gap, rect.top - size - gap)}px`
    }
  },
  hidePreview() { this.preview?.remove(); this.preview = null },
  destroyed() {
    this.hidePreview()
    this.el.removeEventListener("mouseenter", this.onShow)
    this.el.removeEventListener("mouseleave", this.onHide)
    this.el.removeEventListener("focus", this.onShow)
    this.el.removeEventListener("blur", this.onHide)
    this.el.removeEventListener("keydown", this.onKey)
    this.el.ownerDocument.defaultView.removeEventListener("scroll", this.onPosition, true)
    this.el.ownerDocument.defaultView.removeEventListener("resize", this.onPosition)
    this.el.removeEventListener("error", this.onError, true)
  },
}


// Drag-and-drop between lists (LanternUI.Components.Sortable). Native HTML5
// drag events; the hook only reports where things were dropped and the server
// owns the order. One drag at a time, so the payload lives at module scope.
let sortableDrag = null

const LanternSortable = {
  mounted() {
    const el = this.el
    const items = () => [...el.querySelectorAll('[data-part="item"]')]
    const clear = () => {
      el.removeAttribute("data-drop-active")
      el.querySelectorAll("[data-drop]").forEach((n) => n.removeAttribute("data-drop"))
    }

    // Where a drop at clientY lands: { zone } for the landing area / empty
    // space, or { row, before } for a gap between rows (reorder lists only).
    this.locate = (e) => {
      if (e.target.closest('[data-part="drop-zone"]')) return { zone: true }
      const row = e.target.closest('[data-part="item"]')
      if (!row || !el.hasAttribute("data-reorder")) return { zone: true }
      const box = row.getBoundingClientRect()
      return { row, before: e.clientY < box.top + box.height / 2 }
    }

    this.onDragStart = (e) => {
      const row = e.target.closest('[data-part="item"]')
      if (!row || !el.contains(row)) return
      const group = el.dataset.group
      let rows = [row]
      if (row.hasAttribute("data-selected")) {
        rows = [...document.querySelectorAll(`[phx-hook="LanternSortable"][data-group="${group}"] [data-part="item"][data-selected]`)]
      }
      sortableDrag = { group, from: el.dataset.key, ids: rows.map((r) => r.dataset.id) }
      rows.forEach((r) => r.setAttribute("data-dragging", ""))
      if (e.dataTransfer) {
        e.dataTransfer.effectAllowed = "move"
        e.dataTransfer.setData("text/plain", sortableDrag.ids.join(","))
      }
    }

    this.onDragOver = (e) => {
      if (!sortableDrag || sortableDrag.group !== el.dataset.group) return
      e.preventDefault()
      if (e.dataTransfer) e.dataTransfer.dropEffect = "move"
      clear()
      const spot = this.locate(e)
      if (spot.zone) el.setAttribute("data-drop-active", "")
      else spot.row.setAttribute("data-drop", spot.before ? "before" : "after")
    }

    this.onDragLeave = (e) => {
      if (!el.contains(e.relatedTarget)) clear()
    }

    this.onDrop = (e) => {
      if (!sortableDrag || sortableDrag.group !== el.dataset.group) return
      e.preventDefault()
      const spot = this.locate(e)
      let beforeId = null
      if (!spot.zone) {
        const list = items()
        const at = list.indexOf(spot.row) + (spot.before ? 0 : 1)
        // Skip the dragged rows themselves: "before me" means before the next row that stays.
        const next = list.slice(at).find((r) => !sortableDrag.ids.includes(r.dataset.id))
        beforeId = next ? next.dataset.id : null
      }
      const payload = { ids: sortableDrag.ids, from: sortableDrag.from, to: el.dataset.key, before_id: beforeId }
      const target = el.getAttribute("phx-target")
      if (target) this.pushEventTo(target, el.dataset.event, payload)
      else this.pushEvent(el.dataset.event, payload)
      clear()
    }

    this.onDragEnd = () => {
      sortableDrag = null
      document.querySelectorAll("[data-dragging]").forEach((n) => n.removeAttribute("data-dragging"))
      clear()
    }

    el.addEventListener("dragstart", this.onDragStart)
    el.addEventListener("dragover", this.onDragOver)
    el.addEventListener("dragleave", this.onDragLeave)
    el.addEventListener("drop", this.onDrop)
    el.addEventListener("dragend", this.onDragEnd)
  },

  destroyed() {
    if (!this.onDragStart) return
    this.el.removeEventListener("dragstart", this.onDragStart)
    this.el.removeEventListener("dragover", this.onDragOver)
    this.el.removeEventListener("dragleave", this.onDragLeave)
    this.el.removeEventListener("drop", this.onDrop)
    this.el.removeEventListener("dragend", this.onDragEnd)
  },
}

// APG treeview. Server owns current/expanded (aria-current, aria-expanded,
// hidden groups). The hook owns roving tabindex, aria-selected, typeahead,
// and keyboard. Expand/select are pushed; the hook does not flip hidden.
const LanternTree = {
  mounted() {
    this.search = ""
    this.searchTimer = 0
    this.onKeyDown = (e) => this.handleKey(e)
    this.onClick = (e) => this.handleClick(e)
    this.onFocusIn = (e) => this.handleFocusIn(e)
    this.el.addEventListener("keydown", this.onKeyDown)
    this.el.addEventListener("click", this.onClick)
    this.el.addEventListener("focusin", this.onFocusIn)
    this.syncTabindex()
  },

  updated() {
    this.syncTabindex({ restore: true })
  },

  destroyed() {
    clearTimeout(this.searchTimer)
    if (!this.onKeyDown) return
    this.el.removeEventListener("keydown", this.onKeyDown)
    this.el.removeEventListener("click", this.onClick)
    this.el.removeEventListener("focusin", this.onFocusIn)
  },

  itemFrom(el) {
    const item = el?.closest?.("[data-part=\"item\"]")
    return item && this.el.contains(item) ? item : null
  },

  allItems() {
    return [...this.el.querySelectorAll('[data-part="item"]')]
  },

  visibleItems() {
    return this.allItems().filter((el) => {
      if (el.getAttribute("aria-disabled") === "true") return false
      for (let node = el.parentElement; node && node !== this.el; node = node.parentElement) {
        if (node.matches?.("[data-part=\"group\"]") && node.hidden) return false
      }
      return true
    })
  },

  activeItem() {
    const items = this.visibleItems()
    const fromFocus = this.itemFrom(this.el.ownerDocument.activeElement)
    if (fromFocus && items.includes(fromFocus)) return fromFocus
    return items.find((el) => el.tabIndex === 0) || items[0] || null
  },

  parentOf(item) {
    const group = item.parentElement?.closest("[data-part=\"group\"]")
    if (!group || !this.el.contains(group)) return null
    return group.closest("[data-part=\"item\"]")
  },

  childrenOf(item) {
    const group = item.querySelector("[data-part=\"group\"]")
    if (!group) return []
    return [...group.children].filter((el) => el.matches?.("[data-part=\"item\"]"))
  },

  isExpanded(item) {
    return item.getAttribute("aria-expanded") === "true"
  },

  isParent(item) {
    return item.hasAttribute("aria-expanded")
  },

  focusItem(item, { silent } = {}) {
    if (!item) return
    for (const el of this.allItems()) {
      el.tabIndex = el === item ? 0 : -1
      el.setAttribute("aria-selected", el === item ? "true" : "false")
    }
    if (!silent) item.focus()
  },

  syncTabindex({ restore } = {}) {
    const items = this.visibleItems()
    if (items.length === 0) return
    // The server's tab stop for a tree with no current item; the items take over.
    this.el.removeAttribute("tabindex")
    const fromFocus = this.itemFrom(this.el.ownerDocument.activeElement)
    const focused = restore && items.includes(fromFocus) ? fromFocus : null
    const current = items.find((el) => el.getAttribute("aria-current") === "true")
    const existing = items.find((el) => el.tabIndex === 0)
    this.focusItem(focused || current || existing || items[0], {
      silent: !focused,
    })
    if (focused) focused.focus()
  },

  push(attr, payload) {
    const event = this.el.dataset[attr]
    if (!event) return
    let result
    try {
      result = this.pushEvent(event, payload)
    } catch (_) {
      return
    }
    if (typeof result?.then === "function") result.then(() => {}, () => {})
  },

  toggle(item, expanded) {
    if (!this.isParent(item)) return
    const next = expanded == null ? !this.isExpanded(item) : expanded
    this.push("onToggle", { id: item.dataset.id, expanded: next })
  },

  select(item) {
    if (!item || item.getAttribute("aria-disabled") === "true") return
    this.focusItem(item)
    this.push("onSelect", { id: item.dataset.id })
  },

  handleFocusIn(e) {
    const item = this.itemFrom(e.target)
    if (!item) return
    this.focusItem(item, { silent: true })
  },

  handleClick(e) {
    if (e.target.closest("[data-part=\"expander\"]")) {
      const item = e.target.closest("[data-part=\"item\"]")
      if (!item || !this.el.contains(item)) return
      e.preventDefault()
      this.focusItem(item)
      this.toggle(item)
      return
    }
    const row = e.target.closest("[data-part=\"row\"]")
    if (!row || !this.el.contains(row)) return
    const item = row.closest("[data-part=\"item\"]")
    if (!item || !this.el.contains(item)) return
    this.select(item)
  },

  handleKey(e) {
    if (e.defaultPrevented || e.metaKey || e.ctrlKey || e.altKey) return
    if (e.isComposing || e.key === "Process") return
    const tag = e.target?.tagName
    if (tag === "INPUT" || tag === "TEXTAREA" || tag === "SELECT" || e.target?.isContentEditable) return
    const item = this.activeItem()
    if (!item) return

    if (e.key === "ArrowDown") {
      e.preventDefault()
      this.move(1)
      return
    }
    if (e.key === "ArrowUp") {
      e.preventDefault()
      this.move(-1)
      return
    }
    if (e.key === "Home") {
      e.preventDefault()
      this.focusItem(this.visibleItems()[0])
      return
    }
    if (e.key === "End") {
      e.preventDefault()
      const items = this.visibleItems()
      this.focusItem(items[items.length - 1])
      return
    }
    if (e.key === "ArrowRight") {
      e.preventDefault()
      if (this.isParent(item) && !this.isExpanded(item)) this.toggle(item, true)
      else this.focusItem(this.childrenOf(item).find((child) => this.visibleItems().includes(child)) || item)
      return
    }
    if (e.key === "ArrowLeft") {
      e.preventDefault()
      if (this.isParent(item) && this.isExpanded(item)) this.toggle(item, false)
      else this.focusItem(this.parentOf(item) || item)
      return
    }
    if (e.key === "Enter" || e.key === " ") {
      e.preventDefault()
      this.select(item)
      return
    }
    if (e.key.length === 1 && e.key !== " ") this.typeahead(e.key)
  },

  move(step) {
    const items = this.visibleItems()
    const from = this.activeItem()
    const idx = Math.max(0, items.indexOf(from))
    const next = items[Math.max(0, Math.min(items.length - 1, idx + step))]
    this.focusItem(next)
  },

  typeahead(ch) {
    clearTimeout(this.searchTimer)
    this.search = (this.search || "") + ch
    this.searchTimer = setTimeout(() => {
      this.search = ""
    }, 500)
    const items = this.visibleItems()
    if (items.length === 0) return
    const from = this.activeItem()
    const start = (items.indexOf(from) + 1) % items.length
    const q = this.search.toLowerCase()
    const name = (el) => (el.dataset.label || "").trim().toLowerCase()
    for (let i = 0; i < items.length; i++) {
      const candidate = items[(start + i) % items.length]
      if (name(candidate).startsWith(q)) {
        this.focusItem(candidate)
        return
      }
    }
  },
}

// `LanternMoney` — `<.input type="money">`: groups the amount as the user types
// ("4,000" → "40,000") and keeps the caret next to the same digit. Every edit
// is reduced to its kept characters (digits + one decimal mark), each tagged
// with whether it sat before the caret; the caret goes back after the last
// tagged one once separators are re-inserted. The same rules as
// `LanternUI.Money.format/2`, so the server and the hook never disagree.
export function moneyEdit(text, caret, opts, { paste = false, cap = true } = {}) {
  const { separator, mark, decimals, maxDigits } = opts
  const whole = []
  const frac = []
  let markTok = null
  for (let i = 0; i < text.length; i++) {
    const ch = text[i]
    const tok = { ch, before: i < caret }
    if (ch >= "0" && ch <= "9") {
      if (markTok) {
        if (frac.length < decimals) frac.push(tok)
      } else if (!cap || !maxDigits || whole.length < maxDigits) whole.push(tok)
    } else if (ch === mark && !markTok) {
      // A pasted "$4,000.00" into a whole-dollar field drops the cents; a typed
      // "." there is just ignored.
      if (decimals > 0) markTok = tok
      else if (paste) break
    }
  }
  while (whole.length > 1 && whole[0].ch === "0") whole.shift()
  if (markTok && whole.length === 0) whole.push({ ch: "0", before: markTok.before })

  let value = ""
  let pos = 0
  whole.forEach((tok, i) => {
    if (i > 0 && (whole.length - i) % 3 === 0) value += separator
    value += tok.ch
    if (tok.before) pos = value.length
  })
  for (const tok of markTok ? [markTok, ...frac] : []) {
    value += tok.ch
    if (tok.before) pos = value.length
  }
  const raw = whole.map((t) => t.ch).join("") + (frac.length ? "." + frac.map((t) => t.ch).join("") : "")
  return { value, caret: pos, raw, whole: whole.length }
}

const LanternMoney = {
  mounted() {
    this.onBeforeInput = (e) => this.beforeInput(e)
    this.onInput = (e) => {
      if (!e.isComposing) this.reformat()
    }
    this.onPaste = (e) => this.paste(e)
    this.el.addEventListener("beforeinput", this.onBeforeInput)
    this.el.addEventListener("input", this.onInput)
    this.el.addEventListener("paste", this.onPaste)
    this.sync()
  },

  // LiveView never patches the value of the focused input, so a patch only
  // matters while the user is elsewhere (a reset, a value the server picked).
  updated() {
    if (document.activeElement !== this.el) this.sync()
    else this.mirror(this.edit(this.el.value, 0).raw)
  },

  destroyed() {
    this.el.removeEventListener("beforeinput", this.onBeforeInput)
    this.el.removeEventListener("input", this.onInput)
    this.el.removeEventListener("paste", this.onPaste)
  },

  opts() {
    const d = this.el.dataset
    return {
      separator: d.separator || ",",
      mark: d.decimalMark || ".",
      decimals: Number(d.decimals || 0),
      maxDigits: Number(d.maxDigits || 0),
    }
  },

  edit(text, caret, flags) {
    return moneyEdit(text, caret, this.opts(), flags)
  },

  sync() {
    const next = this.edit(this.el.value, 0)
    if (this.el.value !== next.value) this.el.value = next.value
    this.mirror(next.raw)
    this.last = next.value
  },

  mirror(raw) {
    const id = this.el.dataset.rawInput
    const hidden = id && document.getElementById(id)
    if (hidden) hidden.value = raw
  },

  apply(next) {
    this.el.value = next.value
    if (document.activeElement === this.el) this.el.setSelectionRange(next.caret, next.caret)
    this.mirror(next.raw)
    this.last = next.value
  },

  reformat() {
    const el = this.el
    const next = this.edit(el.value, el.selectionStart ?? el.value.length, { cap: false })
    const { maxDigits } = this.opts()
    if (maxDigits && next.whole > maxDigits && this.last != null) {
      // Over the limit: refuse the keystroke, like maxlength does, and put the
      // caret back where the insertion started.
      const inserted = el.value.length - this.last.length
      const at = Math.max(0, (el.selectionStart ?? 0) - inserted)
      this.apply({ ...this.edit(this.last, at), caret: at })
      return
    }
    this.apply(next)
  },

  // Backspace right after a separator deletes the digit before it (and Delete
  // right before one, the digit after); otherwise the browser removes the
  // separator, the reformat puts it back and the key looks dead.
  beforeInput(e) {
    const el = this.el
    const { separator } = this.opts()
    const start = el.selectionStart
    if (start == null || start !== el.selectionEnd) return
    const v = el.value
    let text = null
    let caret = start
    if (e.inputType === "deleteContentBackward" && start > 1 && v[start - 1] === separator) {
      text = v.slice(0, start - 2) + v.slice(start)
      caret = start - 2
    } else if (e.inputType === "deleteContentForward" && v[start] === separator) {
      text = v.slice(0, start) + v.slice(start + 2)
    }
    if (text === null) return
    e.preventDefault()
    this.apply(this.edit(text, caret))
    el.dispatchEvent(new Event("input", { bubbles: true }))
  },

  paste(e) {
    const pasted = e.clipboardData?.getData("text")
    if (pasted == null) return
    e.preventDefault()
    const el = this.el
    const start = el.selectionStart ?? el.value.length
    const end = el.selectionEnd ?? start
    // Clean the clipboard on its own first so "$4,000,000.00" loses its cents
    // in a whole-dollar field instead of becoming 400,000,000.
    const opts = this.opts()
    const clean = moneyEdit(pasted, 0, { ...opts, maxDigits: 0 }, { paste: true })
    const chunk = clean.value.split(opts.separator).join("")
    const text = el.value.slice(0, start) + chunk + el.value.slice(end)
    this.apply(this.edit(text, start + chunk.length))
    el.dispatchEvent(new Event("input", { bubbles: true }))
  },
}

export const Hooks = {
  ChartInteraction,
  LanternOverlay,
  LanternCalendar,
  LanternDatetimeField,
  LanternPicker,
  LanternModal,
  LanternCommand,
  LanternSheet,
  LanternDropdown,
  LanternMenubar,
  LanternTooltip,
  LanternToast,
  LanternSidebar,
  LanternActionBar,
  LanternSelect,
  LanternSwitch,
  LanternRadio,
  LanternSlider,
  LanternAutocomplete,
  LanternCollapse,
  LanternAccordion,
  LanternTableChrome,
  LanternRowClick,
  LanternMediaTile,
  LanternThumbnail,
  LanternTheme,
  LanternSortable,
  LanternTree,
  LanternMoney,
}
export {
  ChartInteraction,
  LanternOverlay,
  LanternCalendar,
  LanternDatetimeField,
  LanternPicker,
  LanternModal,
  LanternCommand,
  LanternSheet,
  LanternDropdown,
  LanternMenubar,
  LanternTooltip,
  LanternToast,
  LanternSidebar,
  LanternActionBar,
  LanternSelect,
  LanternSwitch,
  LanternRadio,
  LanternSlider,
  LanternAutocomplete,
  LanternCollapse,
  LanternAccordion,
  LanternTableChrome,
  LanternRowClick,
  LanternMediaTile,
  LanternThumbnail,
  LanternTheme,
  LanternSortable,
  LanternTree,
  LanternMoney,
}
export default Hooks

const LanternMessageScroller = {
  mounted() {
    this.viewport = this.el.querySelector('[data-part="viewport"]')
    this.content = this.el.querySelector('[data-part="content"]')
    this.button = this.el.querySelector('[data-part="jump-latest"]')
    this.following = this.el.dataset.follow === "true"
    this.reducedMotion = window.matchMedia?.("(prefers-reduced-motion: reduce)").matches ?? false
    this.atBottom = true
    this.updateState = () => {
      this.atBottom = this.viewport.scrollHeight - this.viewport.scrollTop - this.viewport.clientHeight <= 32
      this.el.dataset.scrollable = this.atBottom ? "false" : "true"
      this.button.dataset.active = String(!this.atBottom)
      this.button.setAttribute("aria-hidden", this.atBottom ? "true" : "false")
      this.button.setAttribute("tabindex", this.atBottom ? "-1" : "0")
      this.reportSeen()
    }
    // `on_seen`: tell the host the newest item the reader has actually seen —
    // only while the viewport is at the bottom, the page is visible and the
    // item itself is rendered and on screen, so a message appended while they
    // read history (or while the transcript is hidden) stays unseen until they
    // get to it. An id counts as reported only once the push succeeds; a
    // rejected push (LiveView disconnected) is retried on reconnect.
    this.lastSeen = null
    this.pendingSeen = null
    this.reportSeen = () => {
      const event = this.el.dataset.onSeen
      if (!event || !this.atBottom || document.visibilityState === "hidden") return
      const items = this.content.querySelectorAll('[data-part="item"][data-message-id]')
      const item = items[items.length - 1]
      const id = item?.dataset.messageId
      if (!id || id === this.lastSeen || id === this.pendingSeen || !this.inView(item)) return
      this.pendingSeen = id
      const settle = (ok) => {
        if (this.pendingSeen === id) this.pendingSeen = null
        if (ok) this.lastSeen = id
      }
      let result
      try {
        result = this.pushEvent(event, { message_id: id })
      } catch (_) {
        return settle(false)
      }
      if (typeof result?.then === "function") result.then(() => settle(true), () => settle(false))
      else settle(true)
    }
    this.onVisibility = () => this.reportSeen()
    document.addEventListener("visibilitychange", this.onVisibility)
    // A transcript revealed after being display:none (mobile list/thread,
    // collapsed panel) reports what is now in view.
    if (typeof IntersectionObserver === "function") {
      this.seenObserver = new IntersectionObserver((entries) => {
        if (entries.some((entry) => entry.isIntersecting)) this.reportSeen()
      })
      this.seenObserver.observe(this.viewport)
    }
    this.scroll = () => {
      this.updateState()
      if (this.atBottom) this.following = true
      else if (this.following) this.following = false
    }
    this.viewport.addEventListener("scroll", this.scroll)
    this._onRootClick = (event) => {
      if (!event.target.closest('[data-part="jump-latest"]')) return
      this.following = true
      this.scrollToBottom()
    }
    this.el.addEventListener("click", this._onRootClick)
    this.observer = new MutationObserver((records) => {
      const anchor = records.flatMap((record) => [...record.addedNodes]).flatMap((node) => {
        if (node.nodeType !== 1) return []
        return [node, ...(node.querySelectorAll?.('[data-scroll-anchor]') || [])]
      }).find((node) => node.hasAttribute?.("data-scroll-anchor"))
      const following = this.following
      if (anchor && following) {
        this.viewport.scrollTop = Math.max(0, (anchor.offsetTop || 0) - Number(this.el.dataset.peek || 40))
        this.updateState()
      } else if (following) this.scrollToBottom()
      else this.updateState()
    })
    this.observer.observe(this.content, { childList: true, subtree: true, characterData: true })
    this.resize = () => { if (this.following) this.scrollToBottom() }
    window.addEventListener("resize", this.resize)
    requestAnimationFrame(() => { if (this.following) this.scrollToBottom(); else this.updateState() })
  },
  // Rendered (no display:none / visibility:hidden / content-visibility up the
  // tree) and overlapping both the scroll viewport and the window.
  inView(item) {
    const visible = item.checkVisibility
      ? item.checkVisibility({ visibilityProperty: true, contentVisibilityAuto: true })
      : item.getClientRects().length > 0 && window.getComputedStyle(item).visibility !== "hidden"
    if (!visible) return false
    const rect = item.getBoundingClientRect()
    const port = this.viewport.getBoundingClientRect()
    const top = Math.max(port.top, 0)
    const bottom = Math.min(port.bottom, window.innerHeight)
    const left = Math.max(port.left, 0)
    const right = Math.min(port.right, window.innerWidth)
    return rect.bottom > top && rect.top < bottom && rect.right > left && rect.left < right
  },
  reconnected() {
    this.reportSeen()
  },
  scrollToBottom() {
    this.el.dataset.autoscrolling = "true"
    this.viewport.scrollTop = this.viewport.scrollHeight
    this.updateState()
    if (this.reducedMotion) this.el.removeAttribute("data-autoscrolling")
    else requestAnimationFrame(() => this.el.removeAttribute("data-autoscrolling"))
  },
  destroyed() {
    this.viewport?.removeEventListener("scroll", this.scroll)
    this.el.removeEventListener("click", this._onRootClick)
    this.observer?.disconnect()
    window.removeEventListener("resize", this.resize)
    document.removeEventListener("visibilitychange", this.onVisibility)
    this.seenObserver?.disconnect()
  },
}

Hooks.LanternMessageScroller = LanternMessageScroller
export { LanternMessageScroller }

// Right-hand inspector panel (#2861). Port of flicker's TicketPanel: the
// LiveView owns `open`; this hook remembers the viewer's last choice in
// localStorage and restores it on mount. With no stored choice the panel
// opens on a wide viewport (≥1280px) and stays closed below.
const LanternSidePanel = {
  storageKey() {
    return `lui-side-panel:${this.el.dataset.panelKey || this.el.id}`
  },

  readStored() {
    try {
      const stored = window.localStorage.getItem(this.storageKey())
      if (stored === "open") return true
      if (stored === "closed") return false
    } catch (_e) {}
    return null
  },

  writeStored(open) {
    try {
      window.localStorage.setItem(this.storageKey(), open ? "open" : "closed")
    } catch (_e) {}
  },

  isOpen() {
    return this.el.getAttribute("aria-pressed") === "true"
  },

  eventName() {
    return this.el.dataset.event || "set_panel"
  },

  persistEventName() {
    return this.el.dataset.persistEvent || "side_panel"
  },

  mounted() {
    let open = this.readStored()
    if (open === null) open = window.innerWidth >= 1280
    if (open !== this.isOpen()) this.pushEvent(this.eventName(), { open })
    this.handleEvent(this.persistEventName(), ({ open }) => this.writeStored(!!open))
  },

  updated() {
    this.writeStored(this.isOpen())
  },
}

Hooks.LanternSidePanel = LanternSidePanel
export { LanternSidePanel }

// Tabs / segmented control: Left/Right/Up/Down/Home/End move and activate.
// Legacy keyboard path, kept for `role="radiogroup"` lists (Zag's tab
// machine queries `role=tab`) and any other root without `data-zag`.
const LanternTabsLegacy = {
  mounted() {
    this.onKey = (event) => this.onKeydown(event)
    this.el.addEventListener("keydown", this.onKey)
  },

  destroyed() {
    this.el.removeEventListener("keydown", this.onKey)
  },

  segments() {
    return [...this.el.querySelectorAll('[data-part="segment"], [data-part="tab"]')].filter((el) => {
      if (el.disabled || el.getAttribute("aria-disabled") === "true") return false
      return true
    })
  },

  onKeydown(event) {
    const keys = ["ArrowLeft", "ArrowRight", "ArrowUp", "ArrowDown", "Home", "End"]
    if (!keys.includes(event.key)) return
    const segs = this.segments()
    if (segs.length === 0) return
    const current = segs.findIndex((el) => el === event.target || el.contains(event.target))
    if (current < 0) return
    event.preventDefault()
    let next = current
    if (event.key === "Home") next = 0
    else if (event.key === "End") next = segs.length - 1
    else if (event.key === "ArrowLeft" || event.key === "ArrowUp") {
      next = (current - 1 + segs.length) % segs.length
    } else {
      next = (current + 1) % segs.length
    }
    const el = segs[next]
    el.focus()
    el.click()
  },
}

// `LanternTabs` serves two implementations behind one public hook name.
// Roots carrying `data-zag` (hooked tablists) run the Zag tabs machine,
// loaded on demand; patch/navigate/URL stay the source of truth and the
// machine never intercepts activation. Radiogroup lists and anything else
// without `data-zag` stay on the legacy keyboard hook.
const LanternTabs = lazyZag(() => import("./zag/tabs.js").then((m) => m.LanternZagTabs), LanternTabsLegacy)

const LanternSegmented = LanternTabs

// Pager: Zag-driven (`@zag-js/pagination`, on-demand chunk). The `<nav>`
// root carries `data-zag`; the machine owns the page value, arrow-key
// navigation, and aria-current bookkeeping. Links keep their
// server-rendered patch hrefs and the machine never intercepts activation,
// so the URL stays the source of truth (controlled). No legacy path:
// every pager renders `data-zag`.
const LanternPagination = lazyZag(() => import("./zag/pagination.js").then((m) => m.LanternZagPagination))

if (typeof document !== "undefined") installBehaviours(document)
Hooks.LanternTabs = LanternTabs
Hooks.LanternSegmented = LanternSegmented
Hooks.LanternPagination = LanternPagination
export { LanternTabs, LanternSegmented, LanternPagination }

// Width is local UI state. Delegate through the root so patched parts keep working.
const LanternSplitPane = {
  mounted() {
    this.value = Number(this.el.dataset.size)
    this.loadWidth()
    this.onSplitKey = (event) => {
      if (event.target !== this.separator()) return
      const rtl = this.el.ownerDocument.defaultView.getComputedStyle(this.el).direction === "rtl"
      const step = event.shiftKey ? 10 : 1
      let next
      if (event.key === "Home") next = Number(this.el.dataset.min)
      else if (event.key === "End") next = Number(this.el.dataset.max)
      else if (event.key === "ArrowLeft") next = this.value + (rtl ? step : -step)
      else if (event.key === "ArrowRight") next = this.value + (rtl ? -step : step)
      else return
      event.preventDefault()
      this.setWidth(next, true)
    }
    this.onSplitDown = (event) => {
      if (event.target !== this.separator() || event.button !== 0 || event.isPrimary === false) return
      event.preventDefault()
      this.stopDrag()
      const separator = this.separator()
      separator.focus()
      const pointerId = event.pointerId
      separator.setPointerCapture?.(pointerId)
      const move = (e) => {
        if (e.pointerId !== pointerId) return
        const rect = this.el.getBoundingClientRect()
        const available = rect.width - separator.getBoundingClientRect().width
        if (available <= 0) return
        const rtl = this.el.ownerDocument.defaultView.getComputedStyle(this.el).direction === "rtl"
        const distance = rtl ? rect.right - e.clientX : e.clientX - rect.left
        this.setWidth(distance / available * 100)
      }
      const end = (e) => {
        if (e.pointerId !== pointerId) return
        this.saveWidth()
        this.stopDrag()
      }
      separator.addEventListener("pointermove", move)
      separator.addEventListener("pointerup", end)
      separator.addEventListener("pointercancel", end)
      separator.addEventListener("lostpointercapture", end)
      this.dragCleanup = () => {
        separator.removeEventListener("pointermove", move)
        separator.removeEventListener("pointerup", end)
        separator.removeEventListener("pointercancel", end)
        separator.removeEventListener("lostpointercapture", end)
        if (separator.hasPointerCapture?.(pointerId)) separator.releasePointerCapture(pointerId)
      }
    }
    this.el.addEventListener("keydown", this.onSplitKey)
    this.el.addEventListener("pointerdown", this.onSplitDown)
  },
  separator() { return this.el.querySelector(':scope > [data-part="separator"]') },
  loadWidth() {
    this.storageKey = this.el.dataset.storageKey
    this.value = Number(this.el.dataset.size)
    if (this.storageKey) {
      try {
        const stored = this.el.ownerDocument.defaultView.localStorage.getItem(`lui-split-pane:${this.storageKey}`)
        if (stored !== null && stored.trim() !== "" && Number.isFinite(Number(stored))) this.value = Number(stored)
      } catch (_) { /* Storage may be blocked. Resizing still works. */ }
    }
    this.setWidth(this.value)
  },
  setWidth(value, persist = false) {
    this.value = Math.round(Math.max(Number(this.el.dataset.min), Math.min(Number(this.el.dataset.max), value)) * 100) / 100
    this.el.querySelector(':scope > [data-part="primary"]')?.style.setProperty("--lantern-split-size", String(this.value / 100))
    this.separator()?.setAttribute("aria-valuenow", String(this.value))
    if (persist) this.saveWidth()
  },
  saveWidth() {
    if (!this.storageKey) return
    try { this.el.ownerDocument.defaultView.localStorage.setItem(`lui-split-pane:${this.storageKey}`, String(this.value)) } catch (_) {}
  },
  stopDrag() { this.dragCleanup?.(); this.dragCleanup = null },
  beforeUpdate() { this.stopDrag() },
  updated() {
    if (this.storageKey !== this.el.dataset.storageKey) this.loadWidth()
    else this.setWidth(this.value)
  },
  destroyed() {
    this.stopDrag()
    this.el.removeEventListener("keydown", this.onSplitKey)
    this.el.removeEventListener("pointerdown", this.onSplitDown)
  },
}
Hooks.LanternSplitPane = LanternSplitPane
export { LanternSplitPane }
