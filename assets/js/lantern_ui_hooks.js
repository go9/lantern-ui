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

import { claimEscape, enterLayer, isComposing, leaveLayer, raiseToasts, topLayer } from "./layer.js"
import { showOpenTab } from "./show_open_tab.js"
import { installBehaviours } from "./behaviours.js"
import { lazyHook, send } from "./lazy.js"
import { LanternSecretDialog } from "./secret_dialog.js"

export { installBehaviours }

const ChartInteraction = lazyHook(() => import("./hooks/charts.js").then((m) => m.ChartInteraction))

// ── Runtime core ──────────────────────────────────────────────────────────
//
// Shared substrate for LanternUI's interactive components (popover, dropdown,
// select, date picker). Three pieces:
//
//   position(anchor, floating, opts) — @floating-ui/dom flip+shift placement, on demand
//   trapFocus(container)             — dialog-style focus containment
//   onDismiss(el, cb)                — Escape / outside-click dismissal
//
// Component hooks compose these; nothing here touches LiveView state. All
// motion respects prefers-reduced-motion via the --lantern-duration token.

// Panels that match their trigger's width (searchable select, autocomplete):
// live-tracks the trigger, but never wider than the room on screen.
const TRIGGER_WIDTH = "min(var(--reference-width, 0px), var(--available-width, 100vw))"

// The placement code loads with the first component that floats something, and not with every page.
const floating = () => import("./floating.js")

function position(...args) {
  return floating().then((m) => m.position(...args))
}

// Keeps `panel` attached to `anchor` while open: top layer (never clipped by
// an ancestor), re-placed on scroll of any ancestor, resize, and layout shift
// (including LiveView patches that move the trigger). Returns the cleanup.
function trackPosition(anchor, panel, opts) {
  let stop
  let closed = false
  enterLayer(panel)
  floating().then((m) => {
    if (!closed) stop = m.autoUpdate(anchor, panel, () => m.position(anchor, panel, opts))
  })
  return () => {
    closed = true
    stop?.()
    leaveLayer(panel)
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
  const items = visibleFocusable(container)
  ;(target || items.find((el) => el.hasAttribute("autofocus")) || items[0])?.focus()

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
    floating()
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
const LanternOverlay = lazyHook(() => import("./zag/popover.js").then((m) => m.LanternZagPopover), LanternOverlayLegacy)

// The date scripts load with the first calendar or date field of a page.
const LanternCalendar = lazyHook(() => import("./hooks/dates.js").then((m) => m.LanternCalendar))
const LanternDatetimeField = lazyHook(() => import("./hooks/dates.js").then((m) => m.LanternDatetimeField))
const LanternPicker = lazyHook(() => floating() && import("./hooks/dates.js").then((m) => m.LanternPicker).then((hook) => ({ ...hook, ...runtime })))

// App-shell sidebar. Two independent states:
//
//   data-collapsed — desktop icon rail, persisted per element id in
//     localStorage. Without a choice a window from 769 to 1023px starts with it. Below
//     769px it is never set: the drawer has room for everything. Triggered by the sidebar's own collapse control
//     ([data-part="sidebar-collapse"]) — deliberately NOT the generic
//     [data-part="toggle"], which other components (date picker, dropdown)
//     use inside the shell.
//     With data-bars there are two bars and one of them is always a strip: the
//     first while data-collapsed is set, else the second. The button is on the strip.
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
//   nav disclosures — what a person opens stays open on the next page, through
//     sessionStorage, with the scroll position. With data-storage-key it is
//     kept per key in localStorage (`lui-nav:<key>`), where only "true" and
//     "false" are trusted.
//
// The drawer attribute is re-asserted in updated() because a LiveView patch
// re-renders the root without it. Attributes on other elements go through the
// hook's sticky `js()` commands where LiveView provides them, so patches keep
// them too.
const MOBILE_NAV_MQ = "(min-width: 769px)"
const RAIL_MQ = "(min-width: 769px) and (max-width: 1023px)"
const DRAWER_MQ = "(max-width: 768px)"
const NAV_STATE_PREFIX = "lui-nav:"
const TOPS = ["top", "secondTop"]

// Read a key, write it, or (value null) remove it. Storage can be blocked.
function stored(key, value, area = "localStorage") {
  try {
    const storage = globalThis[area]
    if (value === undefined) return storage.getItem(key)
    if (value === null) storage.removeItem(key)
    else storage.setItem(key, value)
  } catch (_) {}
  return null
}

function storedJson(key, area) {
  try {
    return JSON.parse(stored(key, undefined, area))
  } catch (_) {
    return null
  }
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

// The smallest thing in `el` that is at or below `edge`, a height in the window.
function thingAt(el, edge) {
  for (let next = el; next; ) {
    el = next
    next = [...el.children].find((child) => child.getBoundingClientRect().bottom > edge && !/sticky|fixed/.test(getComputedStyle(child).position))
  }
  return el
}

const LanternSidebar = {
  key() {
    return `lui-sidebar:${this.el.id}`
  },

  mounted() {
    this.navOpen = false
    this.serverCollapsed = this.el.dataset.defaultCollapsed
    this.rail = window.matchMedia(RAIL_MQ)
    this.drawer = window.matchMedia(DRAWER_MQ)
    this.syncTablesFromDOM()

    this.pageKey = `lui-sidebar-page:${this.el.id}`
    this.page = { top: 0, open: {}, ...storedJson(this.pageKey, "sessionStorage") }
    this.restoreDisclosures(true)
    // On a full page load the inline script was here first, and kept `nav.top` since.
    this.navs().forEach((nav, i) => (nav.scrollTop = nav.top ?? this.page[TOPS[i]] ?? 0))
    this.showActive()
    this.onLeave = () => {
      this.navs().forEach((nav, i) => (this.page[TOPS[i]] = nav.scrollTop))
      stored(this.pageKey, JSON.stringify(this.page), "sessionStorage")
    }

    this.onClick = (e) => {
      if (e.target.closest('[data-part="sidebar-collapse"]')) {
        // Only a person's own toggle animates; a page load never slides.
        this.el.setAttribute("data-animate", "")
        this.setCollapsed(!this.el.hasAttribute("data-collapsed"))
        return this.swapped()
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
        if (!this.folded(disclosure)) {
          this.el.setAttribute("data-animate", "")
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

      // The button of a switcher opens its popup here; what people choose in it closes the drawer.
      const item = e.target.closest(".lui-nav-item, .lui-chat-list-new")
      if (item?.closest('[data-part="sidebar"]') && !item.matches(".lui-chat-list-more") && !item.closest('[data-part="trigger"]')) this.setNav(false)
    }

    this.showSidebarTooltip = (target) => {
      if (!target || !this.el.contains(target)) return
      // The rail hides labels; an open sidebar only needs one for a cut-off label.
      const label = target.querySelector(".lui-nav-item-label")
      const collapsed = this.folded(target)
      if (!collapsed && !(label?.scrollWidth > label?.clientWidth)) return
      this.hideFocusTooltip()
      const tooltip = document.createElement("div")
      tooltip.className = "lui-sidebar-tooltip"
      tooltip.setAttribute("role", "tooltip")
      tooltip.textContent = (collapsed && target.dataset.tooltip) || label?.textContent
      const more = collapsed && target.querySelector(".lui-nav-item-subtitle")
      if (more) tooltip.append(Object.assign(document.createElement("small"), { textContent: more.textContent }))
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
      const target = e.target.closest("[data-tooltip], .lui-nav-item")
      if (!target || target === this.focusTooltipTarget) return
      this.showSidebarTooltip(target)
    }
    this.onPointerOut = (e) => {
      const target = e.target.closest("[data-tooltip], .lui-nav-item")
      if (target && target === this.focusTooltipTarget && !target.contains(e.relatedTarget)) this.hideFocusTooltip()
    }
    this.onFocusIn = (e) => {
      if (this.pendingFocus && e.target !== this.pendingFocus.button) this.pendingFocus = null
      const target = e.target.closest("[data-tooltip], .lui-nav-item")
      if (!target || !target.matches(":focus-visible")) return
      this.showSidebarTooltip(target)
    }
    this.onFocusOut = (e) => {
      if (e.target === this.focusTooltipTarget || this.focusTooltipTarget?.contains(e.target)) this.hideFocusTooltip()
    }

    this.onTableExpand = (e) => {
      const { tableId, expanded } = e.detail || {}
      if (!tableId) return
      if (expanded) this.tables.add(tableId)
      else this.tables.delete(tableId)
      this.syncCollapsed()
    }

    // Capture phase: a menu inside the drawer has not closed itself yet, so
    // its open state still says this Escape belongs to it.
    this.onKey = (e) => {
      if (e.key !== "Escape" || e.defaultPrevented || !this.navOpen || otherLayerOpen(this.el)) return
      this.setNav(false)
    }

    this.onHotkey = (e) => {
      const pressed = (e.metaKey || e.ctrlKey) && !e.altKey && !e.shiftKey && e.key.toLowerCase() === this.el.dataset.toggleKey
      if (!pressed || e.defaultPrevented) return
      e.preventDefault()
      if (this.mq.matches) this.el.querySelector('[data-part="sidebar-collapse"]')?.click()
      else this.setNav(!this.navOpen)
    }
    this.mq = window.matchMedia(MOBILE_NAV_MQ)
    this.onMq = () => this.mq.matches && this.setNav(false)
    // A phone that unfolds or turns: rows get another height, and from 769px main scrolls instead of the
    // page. What was at the top when people stopped scrolling comes back there.
    let place, timer, settling, width = document.documentElement.clientWidth
    const main = this.el.querySelector(".lui-app-main")
    const bar = () => (this.el.querySelector(".lui-appbar")?.offsetHeight ?? 0) + 8
    this.onScroll = ({ target }) => {
      if (settling) return // that is the window, not the person
      const page = target === document
      if (!main || !(page || target === main || target.parentElement?.matches(".lui-datatable-fill"))) return
      clearTimeout(timer)
      timer = setTimeout(() => {
        const top = page ? window.scrollY : target.scrollTop
        place = top > 0 ? thingAt(page ? main : target, page ? bar() : target.getBoundingClientRect().top) : null
      }, 100)
    }
    const back = () => {
      if (!place?.isConnected) return
      // A column can be hidden at the new width: then its row.
      while (!place.getClientRects().length && place !== main) place = place.parentElement
      place.scrollIntoView()
      window.scrollBy(0, -bar())
    }
    this.onResize = () => {
      const now = document.documentElement.clientWidth
      if (now === width) return
      width = now
      clearTimeout(timer)
      clearTimeout(settling)
      settling = setTimeout(() => {
        back()
        settling = setTimeout(() => (settling = null), 100) // its own scroll event comes a frame later
      }, 300)
      back()
    }
    this.listeners = [
      [this.el, "click", this.onClick],
      [document, "keydown", this.onHotkey],
      [this.el, "pointerover", this.onPointerOver],
      [this.el, "pointerout", this.onPointerOut],
      [this.el, "focusin", this.onFocusIn],
      [this.el, "focusout", this.onFocusOut],
      [this.el, "lantern:table-expand", this.onTableExpand],
      [document, "keydown", this.onKey, true],
      [window, "pagehide", this.onLeave],
      [document, "scroll", this.onScroll, { capture: true, passive: true }],
      [window, "resize", this.onResize],
      [this.mq, "change", this.onMq],
      [this.rail, "change", () => this.syncCollapsed()],
      [this.drawer, "change", () => this.syncCollapsed()],
    ]
    for (const [target, ...listener] of this.listeners) target.addEventListener(...listener)
  },

  // A person's click. While a table is expanded that choice is for this visit only.
  setCollapsed(collapsed) {
    this.choice = collapsed
    if (!this.expanded) stored(this.key(), String(collapsed))
    this.syncCollapsed()
  },

  // Is the bar around `el` a strip now?
  folded(el) {
    return !this.drawer.matches && this.el.hasAttribute("data-collapsed") !== !!el.closest('[data-part="second-sidebar"]')
  },

  // Two bars: the button that was pressed is gone, and the rows have another height.
  swapped() {
    if (!this.el.hasAttribute("data-bars")) return
    this.hideFocusTooltip()
    // The strip has no field, and would show only what was found.
    if (!this.el.hasAttribute("data-collapsed")) this.el.querySelector(".lui-chat-list[data-searching] [type=reset]")?.click()
    const at = document.activeElement
    if (this.el.contains(at) && !at.getClientRects().length) {
      const button = [...this.el.querySelectorAll('[data-part="sidebar-collapse"]')].find((el) => el.getClientRects().length)
      button?.focus()
    }
    for (const nav of this.navs()) nav.active = null
    this.showActive()
  },

  // An expanded table folds the sidebar, until the person opens it again.
  syncCollapsed() {
    const button = this.el.querySelector('[data-part="sidebar-collapse"]')
    // Two bars are as wide either way, so there a table changes nothing.
    const expanded = this.tables.size > 0 && !this.el.hasAttribute("data-bars")
    if (expanded && !this.expanded) this.choice = null
    this.expanded = expanded
    // No button (collapsible={false}): the server's `collapsed` decides.
    const kept = (button && (stored(this.key()) || (this.rail.matches && "true"))) || this.el.dataset.defaultCollapsed
    const collapsed = !this.drawer.matches && (this.choice ?? (expanded || kept === "true"))
    this.el.toggleAttribute("data-collapsed", collapsed)
    this.el.toggleAttribute("data-table-expand", expanded)
    this.el.toggleAttribute("data-table-expand-sidebar-open", expanded && !collapsed)
    if (button?.hasAttribute("aria-pressed")) this.stickyAttr(button, "aria-pressed", String(collapsed))
  },

  syncTablesFromDOM() {
    const tables = this.el.querySelectorAll('[data-expandable="true"][data-expanded="true"][data-table-id]')
    this.tables = new Set([...tables].map((table) => table.dataset.tableId))
    this.syncCollapsed()
  },

  setNav(open) {
    if (this.navOpen === open) return
    this.navOpen = open
    this.el.toggleAttribute("data-nav-open", open)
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
    const toggle = this.el.querySelector('[data-part="sidebar-toggle"]')
    if (toggle) this.stickyAttr(toggle, "aria-expanded", String(open))
    const sidebar = this.el.querySelector('[data-part="sidebar"]')
    if (sidebar) {
      this.stickyAttr(sidebar, "role", open ? "dialog" : this.el.hasAttribute("data-bars") ? "group" : null)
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

  navs() {
    return this.el.querySelectorAll(".lui-app-nav, .lui-chat-list-body")
  },

  // Scroll each nav to the current page's item, when that is another one and out of sight.
  showActive() {
    for (const nav of this.navs()) {
      // On the rail the items of a group are not there; the group itself is.
      const active = [...nav.querySelectorAll(".lui-nav-item-active")]
        .filter((el) => el.getBoundingClientRect().height).pop()
      if (active === nav.active) continue
      nav.active = active
      if (!active) continue
      const item = active.getBoundingClientRect()
      const view = nav.getBoundingClientRect()
      if (item.top < view.top || item.bottom > view.bottom) {
        nav.scrollTop += item.top - view.top - (view.height - item.height) / 2
      }
    }
  },

  // `page.open[key]` is [what the server said, whether it is open]. When the server
  // says something else, that wins. Only going to another page never closes a group:
  // the list would jump under the pointer.
  restoreDisclosures(mounting = false) {
    this.el.querySelectorAll('[data-part="nav-disclosure"]').forEach((btn, i) => {
      const { storageKey, defaultExpanded } = btn.dataset
      const server = defaultExpanded === "true"
      const own = btn.__lanternNavKey
      const key =
        storageKey ||
        btn.getAttribute("aria-controls") ||
        own ||
        `${i}:${btn.getAttribute("aria-label") || btn.querySelector(".lui-nav-item-label")?.textContent}`
      const known = this.page.open[key]
      if (own === key && known?.[0] === server) return
      btn.__lanternNavKey = key

      const choice = storageKey ? { true: true, false: false }[stored(NAV_STATE_PREFIX + key)] : null
      let open = choice ?? known?.[1] ?? server
      if (known && known[0] !== server && (server || !mounting)) {
        open = server
        if (storageKey) stored(NAV_STATE_PREFIX + key, null)
      }
      this.page.open[key] = [server, open]
      if (btn.getAttribute("aria-expanded") === String(open)) return
      this.stickyAttr(btn, "aria-expanded", String(open))
      this.stickyAttr(btn, "data-expanded", open ? "" : null)
    })
  },

  persistDisclosure(btn, open) {
    this.page.open[btn.__lanternNavKey] = [btn.dataset.defaultExpanded === "true", open]
    if (btn.dataset.storageKey) stored(NAV_STATE_PREFIX + btn.dataset.storageKey, String(open))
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

  hideFocusTooltip() {
    this.focusTooltip?.remove()
    this.focusTooltip = null
    this.focusTooltipTarget?.removeAttribute("aria-describedby")
    this.focusTooltipTarget = null
  },

  updated() {
    // `collapsed` changed on the server: that wins over what the person chose.
    const { defaultCollapsed } = this.el.dataset
    if (defaultCollapsed !== this.serverCollapsed) {
      this.serverCollapsed = defaultCollapsed
      this.choice = defaultCollapsed === "true"
    }
    this.syncTablesFromDOM()
    this.el.toggleAttribute("data-nav-open", this.navOpen)
    if (this.navOpen) this.applyModal(true)
    this.restoreDisclosures()
    this.showActive()
    this.recoverFocus()
  },

  destroyed() {
    if (!this.listeners) return
    this.onLeave()
    for (const [target, ...listener] of this.listeners) target.removeEventListener(...listener)
    this.hideFocusTooltip()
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

const LanternRelativeTime = lazyHook(() => import("./hooks/relative_time.js").then((m) => m.LanternRelativeTime))
// diagram/1: the app gives the function that turns the text into an SVG, and loads its library in it.
let diagramRenderer = null
export const setDiagramRenderer = (render) => {
  diagramRenderer = render
}
let diagramHook
const LanternDiagram = lazyHook(async () => {
  if (!diagramHook) {
    const { LanternDiagram } = await import("./hooks/diagram.js")
    diagramHook = { ...LanternDiagram, renderer: () => diagramRenderer }
  }
  return diagramHook
})
const LanternCopy = lazyHook(() => import("./hooks/copy_button.js").then((m) => m.LanternCopy))
const LanternSecret = lazyHook(() => import("./hooks/copy_button.js").then((m) => m.LanternSecret))
const LanternSidePanel = lazyHook(() => import("./hooks/side_panel.js").then((m) => m.LanternSidePanel))
const LanternRowTree = lazyHook(() => import("./hooks/row_tree.js").then((m) => m.LanternRowTree))
const LanternEditable = lazyHook(() => import("./hooks/editable.js").then((m) => m.LanternEditable))
const LanternConfirm = lazyHook(() => import("./hooks/confirm.js").then((m) => m.LanternConfirm))
const LanternInlineForm = lazyHook(() => import("./hooks/inline_form.js").then((m) => m.LanternInlineForm))
const LanternEnvInput = lazyHook(() => import("./hooks/env_input.js").then((m) => m.LanternEnvInput))
const LanternTags = lazyHook(() => import("./hooks/tags_input.js").then((m) => m.LanternTags))
const LanternBoard = lazyHook(() => import("./hooks/board.js").then((m) => m.LanternBoard))
const LanternFileUpload = lazyHook(() => import("./hooks/file_upload.js").then((m) => m.LanternFileUpload))
// An uploader for LiveView, not a hook: `new LiveSocket(…, { uploaders: { LanternPut } })`.
export const LanternPut = (entries, onViewError) => import("./hooks/file_upload.js").then((m) => m.put(entries, onViewError))
const LanternFilterBar = lazyHook(() => import("./hooks/filter_bar.js").then((m) => m.LanternFilterBar))
const LanternGantt = lazyHook(() => import("./hooks/gantt.js").then((m) => m.LanternGantt))
const LanternTimeStrip = lazyHook(() => import("./hooks/time_strip.js").then((m) => m.LanternTimeStrip))
// browser_storage/1: sends the kept value to the page, and keeps what the page says.
const LanternBrowserStorage = {
  mounted() {
    this.handleEvent("lantern:store", ({ key, value }) => {
      if (key === this.el.dataset.key) stored(`lantern:store:${key}`, value === null ? null : JSON.stringify(value))
    })
    this.load()
  },

  // A new process on the server knows nothing of it.
  reconnected() {
    this.load()
  },

  load() {
    const { key, onLoad } = this.el.dataset
    const value = storedJson(`lantern:store:${key}`)
    if (value !== null) this.pushEventTo(this.el, onLoad, { key, value })
  },
}

const LanternShortcut = lazyHook(() => import("./hooks/shortcut.js").then((m) => m.LanternShortcut))

// Only a script can set the third state of a checkbox.
const LanternCheckbox = {
  mounted() {
    this.updated()
  },
  updated() {
    this.el.indeterminate = "indeterminate" in this.el.dataset
  },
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
    floating()
    this.open = false
    this.active = null // value of the marked option, so that it survives a patch
    this.typed = false // after typing the first result is marked, until people move the mark
    this.search = null // the search that is waiting for its answer
    this.labels = new Map() // of every option seen: the chosen one may leave the list
    this.capture()

    // On the root, which outlives a patch of the parts.
    this.el.addEventListener("click", (e) => {
      const item = e.target.closest('[data-part="item"]')
      if (item) this.enabled(item) && this.choose(item.dataset.value)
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

  enabled(item) {
    return item.getAttribute("aria-disabled") !== "true"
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
    const enabled = visible.filter(this.enabled)
    let active = enabled.find((item) => item.dataset.value === this.active)
    if (this.typed) {
      // These may still be the old options. Then only a match counts.
      const old = this.old === this.list()
      active = this.search ? null : enabled.find((item) => !old || matches(item))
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
      send(this, event, { query }, () => {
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
      const items = this.visible().filter(this.enabled)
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

const LanternSelect = lazyHook(() => import("./zag/select.js").then((m) => m.LanternZagSelect))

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
      if (target.matches('[data-part="column-toggle"]')) this.saveColumn(target)
    })
    this.el.addEventListener("click", ({ target }) => {
      this.chip = target.closest(".lui-dt-chips a") ?? this.chip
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
    const chosen = this.chosenColumns()
    toggles.forEach((toggle) => { toggle.checked = chosen[toggle.dataset.column] ?? toggle.defaultChecked })
    this.hideColumns(toggles)
  },

  // What people chose, by column: `{ status: false }`. It once was a list of the hidden ones.
  chosenColumns() {
    try {
      const saved = JSON.parse(localStorage.getItem(this.columnsKey())) || {}
      return Array.isArray(saved) ? Object.fromEntries(saved.map((column) => [column, false])) : saved
    } catch (_) { return {} }
  },

  saveColumn({ dataset, checked }) {
    try { localStorage.setItem(this.columnsKey(), JSON.stringify({ ...this.chosenColumns(), [dataset.column]: checked })) } catch (_) {}
    this.hideColumns(this.all('[data-part="column-toggle"]'))
  },

  hideColumns(toggles) {
    if (!document.adoptedStyleSheets) return
    const others = [...document.adoptedStyleSheets].filter((sheet) => sheet !== this.sheet)
    // The CSS hides a column that starts hidden, so for that one it is the other way round.
    const changed = toggles.filter((toggle) => !toggle.checked || !toggle.defaultChecked)
    this.sheet = changed.length ? new CSSStyleSheet() : null
    const rows = `#${CSS.escape(this.el.dataset.tableId)} > .lui-table-wrap > .lui-table > * > tr`
    changed.forEach(({ dataset, checked }) => this.sheet.insertRule(
      `${rows} > :nth-child(${Number(dataset.cell)}):not([colspan]) { ${checked ? "--lui-dt-shown: table-cell" : "display: none"} }`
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
    // The chip that was pressed is gone, and its focus too.
    if (this.chip && !this.chip.isConnected) {
      if (document.activeElement === document.body) this.el.querySelector(".lui-dt-chips a, :is(.lui-dt-filters, .lui-dt-picker) button")?.focus()
      this.chip = null
    }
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
    this.config = storedJson(this.key)
    this.apply()
    this.applyPreset()

    this.onSet = (e) => this.set(e.detail)
    window.addEventListener("lantern:set-theme", this.onSet)
    this.handleEvent("lantern:set-theme", (config) => this.set(config))
  },

  set(config) {
    this.config = !config || config.reset ? null : { ...this.config, ...config }
    stored(this.key, this.config && JSON.stringify(this.config))
    this.apply()
  },

  apply() {
    const html = document.documentElement
    const { light, dark, radius, density } = this.config || {}
    const map = (values) => ({ ...values, ...(radius && { radius }) })
    setThemeOverrides(this.config && map(light), map(dark))

    if (density) html.setAttribute("data-lantern-density", density)
    else html.removeAttribute("data-lantern-density")
    // For what draws with the colours, such as diagram/1.
    window.dispatchEvent(new Event("lantern:theme"))
  },

  updated() {
    this.applyPreset()
  },

  // Built-in preset from `<Theme.theme preset="...">`: a data attribute on
  // <html> that the preset scope in lantern_ui_theme.css keys off. Independent
  // of persisted overrides; a nil preset removes only the value it set, so
  // attributes written by hand stay.
  applyPreset(preset = this.el.dataset.preset) {
    const html = document.documentElement
    if (!preset && !this.preset) return
    this.preset = preset
    // "shadcn-app" = the shadcn theme plus its dense app overlay.
    const [theme, overlay] = preset === "shadcn-app" ? ["shadcn", "app"] : [preset, null]
    if (theme) html.setAttribute("data-lantern-theme", theme)
    else html.removeAttribute("data-lantern-theme")
    if (overlay) html.setAttribute("data-lantern-preset", overlay)
    else html.removeAttribute("data-lantern-preset")
  },

  destroyed() {
    window.removeEventListener("lantern:set-theme", this.onSet)
    // A live navigation takes this down before the next page is there: wait for
    // that one, so the colours do not flash.
    const clear = () => {
      if (!document.querySelector('[phx-hook="LanternTheme"][data-preset]')) this.applyPreset("")
    }
    if (this.el.isConnected) window.addEventListener("phx:page-loading-stop", clear, { once: true })
    else clear()
  },
}

export const runtime = { position, trackPosition, trapFocus, onDismiss, installBehaviours }

// `LanternUI.open/2` and `close/2`, from the page or from the server.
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
// dialog markup — stays on the legacy hook, so `LanternUI.open/close` keep working there.
const LanternModal = lazyHook(() => import("./zag/dialog.js").then((m) => m.LanternZagDialog), LanternModalLegacy)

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
    this.page = !!this.el.querySelector('[data-part="page"]')
    this.capture()

    this.el.addEventListener("click", (e) => {
      const item = e.target.closest('[data-part="item"]')
      if (item && !item.disabled) this.select(item, e.metaKey || e.ctrlKey)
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
    const part = this.el.querySelector('[data-part="page"]')
    const page = !!part
    if (this.open && page !== this.page) {
      const first = part?.querySelector("[autofocus]") || part?.querySelector("textarea, input, button, a")
      ;(first || this.input).focus()
    } else if (focused && this.open) this.input.focus()
    this.page = page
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
      send(this, event, { query: this.input.value.trim() }, () => {
        if (this.waiting !== search) return // a newer one is on its way, or the palette is closed
        this.waiting = null
        this.searchTimer = onAnswer(this, this.list.textContent, () => this.moved || this.mark())
      })
    }
    delay ? (this.searchTimer = setTimeout(push, delay)) : push()
  },

  select(item, mod) {
    // An item carrying its own phx-click is already handled by LiveView —
    // pushing on_select too would fire the consumer's handler twice.
    const event = this.el.dataset.onSelect
    if (event && !item.hasAttribute("phx-click")) {
      send(this, event, { value: item.dataset.value ?? null, ...(mod && { mod }) })
    }
    if (this.el.dataset.closeOnSelect != null && item.dataset.keepOpen == null) this.hide()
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
    if (!this.open || this.page || isComposing(e)) return
    const { onTab } = this.el.dataset
    const query = this.input.value.trim()
    if (e.key === "Tab" && !e.shiftKey && onTab && query && e.target === this.input) {
      e.preventDefault()
      // A search that still waits goes first: its answer could undo that of this event.
      if (this.waiting) this.search(0)
      return send(this, onTab, { query })
    }
    if (!items.length) return
    const last = items.length - 1
    const at = this.activeIndex
    const to = { ArrowDown: at < last ? at + 1 : 0, ArrowUp: at > 0 ? at - 1 : last, Home: 0, End: last }[e.key]
    if (to !== undefined) {
      this.moved = true
      this.setActive(to)
    } else if (e.key === "Enter" && items[at]) {
      // A real click, so that an item's own phx-click runs too.
      const { metaKey, ctrlKey } = e
      items[at].dispatchEvent(new MouseEvent("click", { bubbles: true, cancelable: true, metaKey, ctrlKey }))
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
const LanternSheet = lazyHook(() => import("./zag/sheet.js").then((m) => m.LanternZagSheet))

// ── Dropdown menu ────────────────────────────────────────────────────────────
//
// Zag-driven (`@zag-js/menu`, on-demand chunk).
// The hook root carries `data-zag`; the machine owns open state, arrow-key /
// Home/End navigation, typeahead, and positioning. Any `[role="menuitem"]`
// click still closes. No legacy path: every dropdown renders `data-zag`.
const LanternDropdown = lazyHook(() => import("./zag/menu.js").then((m) => m.LanternZagDropdown))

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
    floating()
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
const LanternTooltip = lazyHook(() => import("./zag/tooltip.js").then((m) => m.LanternZagTooltip))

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

  // LiveView calls these. A page that people leave disconnects too, hence the second.
  disconnected() {
    if (this.offline || !this.el.dataset.offline) return
    this.offline = this.setTimer(() => {
      this.offlineToast = this.add({ kind: "error", message: this.el.dataset.offline, duration: 0 })
    }, 1000)
  },

  reconnected() {
    this.clearTimer(this.offline)
    this.remove(this.offlineToast)
    this.offline = this.offlineToast = null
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
    return toast
  },

  closeButton() {
    const close = document.createElement("button")
    close.type = "button"
    close.className = "lui-toast-close"
    close.dataset.part = "close"
    close.setAttribute("aria-label", this.el.dataset.close || "Close")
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
    // An empty stack stays below a dialog that opens. Its first toast must show above it.
    if (toasts.length && !this.raised) raiseToasts()
    this.raised = toasts.length > 0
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
const LanternAccordion = lazyHook(() => import("./zag/accordion.js").then((m) => m.LanternZagAccordion))

// Hides a closed notice of an action bar, also on the next visit.
const LanternActionBar = {
  mounted() {
    this.el.addEventListener("click", (e) => {
      if (!e.target.closest("[data-part=dismiss]")) return
      this.closed = this.el.dataset.dismissalKey // For a browser that keeps nothing.
      stored(`lantern:notice:${this.closed}`, "dismissed")
      this.updated()
    })
    this.updated()
  },
  updated() {
    const key = this.el.dataset.dismissalKey
    if (key === this.closed || stored(`lantern:notice:${key}`) === "dismissed") this.el.hidden = true
  },
}


// The larger image of a thumbnail, on hover and focus. An image that does not load leaves the
// icon and has no larger one.
const LanternThumbnail = {
  mounted() {
    floating()
    this.el.addEventListener("mouseenter", () => this.show())
    this.el.addEventListener("mouseleave", () => this.hide())
    this.el.addEventListener("focus", () => this.show())
    this.el.addEventListener("blur", () => this.hide())
    this.el.addEventListener("keydown", (e) => e.key === "Escape" && this.hide())
    // Capture: `error` does not bubble, and a patch may replace the <img>.
    this.el.addEventListener("error", () => this.fail(), true)
    const img = this.img()
    if (img.complete && img.naturalWidth === 0) this.fail()
  },
  updated() {
    const src = this.img().src
    this.el.toggleAttribute("data-broken", src === this.broken)
    if (this.preview) this.preview.firstChild.src = src
  },
  destroyed() { this.hide() },
  img() { return this.el.querySelector("img") },
  fail() {
    this.broken = this.img().src
    this.el.setAttribute("data-broken", "")
    this.hide()
  },
  show() {
    if (this.preview || this.el.hasAttribute("data-broken")) return
    this.preview = document.createElement("div")
    this.preview.className = "lui-thumbnail-preview"
    this.preview.dataset.scope = "tooltip" // Escape still closes the dialog around it.
    this.preview.setAttribute("aria-hidden", "true")
    this.preview.append(Object.assign(document.createElement("img"), { src: this.img().src, alt: "" }))
    document.body.append(this.preview)
    this.untrack = trackPosition(this.el, this.preview, { placement: "right-start" })
  },
  hide() {
    if (!this.preview) return
    this.untrack()
    this.preview.remove()
    this.preview = null
  },
}

// Moves items within and between lists: see hooks/sortable.js, loaded when a page has a list.
const LanternSortable = lazyHook(() => import("./hooks/sortable.js").then((m) => m.LanternSortable))

const LanternSave = lazyHook(() => import("./hooks/save.js").then((m) => m.LanternSave))
const LanternCode = lazyHook(() => import("./hooks/code.js").then((m) => m.LanternCode))
const LanternCarousel = lazyHook(() => import("./hooks/carousel.js").then((m) => m.LanternCarousel))
const LanternGallery = lazyHook(() => import("./hooks/gallery.js").then((m) => m.LanternGallery))
const LanternTilt = lazyHook(() => import("./hooks/tilt.js").then((m) => m.LanternTilt))
const LanternToc = lazyHook(() => import("./hooks/toc.js").then((m) => m.LanternToc))

// Follows new lines and copies them: see hooks/log_view.js, loaded for `follow` or `copy`.
const LanternLogView = lazyHook(() => import("./hooks/log_view.js").then((m) => m.LogView))

// APG treeview. Server owns current/expanded (aria-current, aria-expanded,
// hidden groups). The hook owns roving tabindex, aria-selected, typeahead,
// and keyboard. Expand/select are pushed; the hook does not flip hidden.
const OWN_CONTROL = "a, button, input, select, textarea, label, [popover]"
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
    // The server owns what is open, so it hears what the reader left another way.
    for (const [id, expanded] of Object.entries(this.kept())) {
      const item = this.allItems().find((el) => el.dataset.id === id)
      if (item && this.isParent(item) && this.isExpanded(item) !== expanded) this.push("onToggle", { id, expanded })
    }
  },

  kept() {
    const { remember } = this.el.dataset
    return (remember && storedJson(`lui-tree:${remember}`)) || {}
  },

  // The focused item and its parents: a patch may hide or remove the item.
  beforeUpdate() {
    this.path = []
    for (let item = this.itemFrom(document.activeElement); item; item = this.parentOf(item)) this.path.push(item.id)
  },

  updated() {
    const items = this.visibleItems()
    const id = this.path?.find((id) => items.some((item) => item.id === id))
    this.syncTabindex({ focus: items.find((item) => item.id === id) })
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

  syncTabindex({ focus } = {}) {
    const items = this.visibleItems()
    if (items.length === 0) return
    // The server's tab stop for a tree with no current item; the items take over.
    this.el.removeAttribute("tabindex")
    const current = items.find((el) => el.getAttribute("aria-current") === "true")
    const existing = items.find((el) => el.tabIndex === 0)
    // A button inside the item keeps the focus it has.
    const inside = focus && this.itemFrom(document.activeElement) === focus
    this.focusItem(focus || current || existing || items[0], { silent: !focus || inside })
  },

  push(attr, payload) {
    const event = this.el.dataset[attr]
    if (!event) return
    let result
    try {
      result = send(this, event, payload)
    } catch (_) {
      return
    }
    if (typeof result?.then === "function") result.then(() => {}, () => {})
  },

  toggle(item, expanded) {
    if (!this.isParent(item)) return
    const next = expanded == null ? !this.isExpanded(item) : expanded
    const { id } = item.dataset
    const { remember } = this.el.dataset
    if (remember) stored(`lui-tree:${remember}`, JSON.stringify({ ...this.kept(), [id]: next }))
    this.push("onToggle", { id, expanded: next })
  },

  check(item) {
    if (item.getAttribute("aria-disabled") === "true") return
    this.focusItem(item)
    this.push("onCheck", { id: item.dataset.id, checked: item.getAttribute("aria-checked") !== "true" })
  },

  select(item) {
    if (!item || item.getAttribute("aria-disabled") === "true") return
    this.focusItem(item)
    if (this.el.dataset.onSelect) this.push("onSelect", { id: item.dataset.id })
    else this.toggle(item)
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
    if (e.target.closest("[data-part=\"check\"]")) return this.check(item)
    // A link, a button or a field in the row does its own work.
    const own = e.target.closest(OWN_CONTROL)
    if (own && row.contains(own)) return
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
      if (e.target !== item && e.target.closest(OWN_CONTROL)) return
      e.preventDefault()
      const link = item.querySelector(':scope > [data-part="row"] a[data-part="label"]')
      if (e.key === " " && item.hasAttribute("aria-checked")) this.check(item)
      else if (link && item.getAttribute("aria-disabled") !== "true") link.click()
      else this.select(item)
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

// The form controls load with the first one on a page; until then they are the browser's own.
const LanternMoney = lazyHook(() => import("./hooks/forms.js").then((m) => m.LanternMoney))
const LanternSlider = lazyHook(() => import("./hooks/forms.js").then((m) => m.LanternSlider))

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
  LanternSlider,
  LanternAutocomplete,
  LanternCollapse,
  LanternAccordion,
  LanternTableChrome,
  LanternRowClick,
  LanternEditable,
  LanternRowTree,
  LanternSidePanel,
  LanternTheme,
  LanternSortable,
  LanternThumbnail,
  LanternLogView,
  LanternSave,
  LanternCode,
  LanternCarousel,
  LanternGallery,
  LanternTilt,
  LanternToc,
  LanternTree,
  LanternMoney,
  LanternRelativeTime,
  LanternDiagram,
  LanternCopy,
  LanternSecret,
  LanternSecretDialog,
  LanternConfirm,
  LanternInlineForm,
  LanternShortcut,
  LanternBrowserStorage,
  LanternEnvInput,
  LanternTags,
  LanternCheckbox,
  LanternBoard,
  LanternFileUpload,
  LanternFilterBar,
  LanternGantt,
  LanternTimeStrip,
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
  LanternSlider,
  LanternAutocomplete,
  LanternCollapse,
  LanternAccordion,
  LanternTableChrome,
  LanternRowClick,
  LanternEditable,
  LanternRowTree,
  LanternSidePanel,
  LanternTheme,
  LanternSortable,
  LanternThumbnail,
  LanternLogView,
  LanternSave,
  LanternCode,
  LanternCarousel,
  LanternGallery,
  LanternTilt,
  LanternToc,
  LanternTree,
  LanternMoney,
  LanternRelativeTime,
  LanternDiagram,
  LanternCopy,
  LanternSecret,
  LanternSecretDialog,
  LanternConfirm,
  LanternInlineForm,
  LanternShortcut,
  LanternBrowserStorage,
  LanternEnvInput,
  LanternTags,
  LanternCheckbox,
  LanternBoard,
  LanternFileUpload,
  LanternFilterBar,
  LanternGantt,
  LanternTimeStrip,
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
        result = send(this, event, { message_id: id })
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
      // Where the hook scrolled to is no longer the end when the view got smaller since: no reader left it.
      else if (this.viewport.scrollTop !== this.top) this.following = false
    }
    this.viewport.addEventListener("scroll", this.scroll)
    this._onRootClick = (event) => {
      if (event.target.closest('[data-part="earlier"]')) this.following = false
      if (!event.target.closest('[data-part="jump-latest"]')) return
      // The button hides at the bottom; keep keyboard focus on the transcript.
      if (document.activeElement === this.button) this.viewport.focus({ preventScroll: true })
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
    // Also the first look, and the moment a dialog shows a transcript that had no size yet.
    this.sizes = new ResizeObserver(() => { if (this.following) this.scrollToBottom(); else this.updateState() })
    this.sizes.observe(this.viewport)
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
  // A reader who is not at the end keeps their place, whatever comes in above it.
  beforeUpdate() {
    this.held = null
    if (this.following) return
    const { top } = this.viewport.getBoundingClientRect()
    const item = [...this.content.querySelectorAll('[data-part="item"]')].find((el) => el.getBoundingClientRect().bottom > top)
    if (item) this.held = { item, top: item.getBoundingClientRect().top }
  },
  // A server patch resets the root's and the button's state.
  updated() {
    const { held } = this
    const moved = () => held.item.getBoundingClientRect().top - held.top
    if (held?.item.isConnected && moved()) {
      // Items out of sight have a guessed height until they were drawn once.
      this.content.dataset.measure = ""
      this.viewport.scrollTop += moved()
      requestAnimationFrame(() => requestAnimationFrame(() => delete this.content.dataset.measure))
    }
    this.updateState()
  },
  reconnected() {
    this.reportSeen()
  },
  scrollToBottom() {
    this.el.dataset.autoscrolling = "true"
    this.viewport.scrollTop = this.viewport.scrollHeight
    this.top = this.viewport.scrollTop
    this.updateState()
    if (this.reducedMotion) this.el.removeAttribute("data-autoscrolling")
    else requestAnimationFrame(() => this.el.removeAttribute("data-autoscrolling"))
  },
  destroyed() {
    this.viewport?.removeEventListener("scroll", this.scroll)
    this.el.removeEventListener("click", this._onRootClick)
    this.observer?.disconnect()
    this.sizes?.disconnect()
    document.removeEventListener("visibilitychange", this.onVisibility)
    this.seenObserver?.disconnect()
  },
}

Hooks.LanternMessageScroller = LanternMessageScroller
export { LanternMessageScroller }

// Tabs / segmented control: Left/Right/Up/Down/Home/End move and activate.
// Legacy keyboard path, kept for `role="radiogroup"` lists (Zag's tab
// machine queries `role=tab`) and any other root without `data-zag`.
const LanternTabsLegacy = {
  mounted() {
    this.onKey = (event) => this.onKeydown(event)
    this.el.addEventListener("keydown", this.onKey)
    this.updated()
  },

  updated() {
    if (this.shown === this.el.dataset.activeTab) return
    this.shown = this.el.dataset.activeTab
    showOpenTab(this.el)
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
const LanternTabs = lazyHook(() => import("./zag/tabs.js").then((m) => m.LanternZagTabs), LanternTabsLegacy)


if (typeof document !== "undefined") installBehaviours(document)
Hooks.LanternTabs = LanternTabs
export { LanternTabs }

// Width is local UI state. Delegate through the root so patched parts keep working.
const LanternSplitPane = {
  mounted() {
    this.loadWidth()
    this.onSplitKey = (event) => {
      if (event.target !== this.separator()) return
      const rtl = this.rtl()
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
        const rtl = this.rtl()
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
  rtl() { return window.getComputedStyle(this.el).direction === "rtl" },
  separator() { return this.el.querySelector(':scope > [data-part="separator"]') },
  loadWidth() {
    this.size = this.el.dataset.size
    this.storageKey = this.el.dataset.storageKey
    const width = this.storageKey && stored(`lui-split-pane:${this.storageKey}`)
    this.setWidth(Number(width) || Number(this.size))
  },
  setWidth(value, persist = false) {
    this.value = Math.round(Math.max(Number(this.el.dataset.min), Math.min(Number(this.el.dataset.max), value)) * 100) / 100
    this.el.querySelector(':scope > [data-part="primary"]')?.style.setProperty("--lantern-split-size", String(this.value / 100))
    this.separator()?.setAttribute("aria-valuenow", String(this.value))
    if (persist) this.saveWidth()
  },
  saveWidth() {
    if (this.storageKey) stored(`lui-split-pane:${this.storageKey}`, String(this.value))
  },
  stopDrag() { this.dragCleanup?.(); this.dragCleanup = null },
  beforeUpdate() { this.stopDrag() },
  updated() {
    const { size, storageKey } = this.el.dataset
    if (storageKey !== this.storageKey) return this.loadWidth()
    // Another `size` from the server wins over the width a person chose.
    this.setWidth(size === this.size ? this.value : Number(size), size !== this.size)
    this.size = size
  },
  destroyed() {
    this.stopDrag()
    this.el.removeEventListener("keydown", this.onSplitKey)
    this.el.removeEventListener("pointerdown", this.onSplitDown)
  },
}
Hooks.LanternSplitPane = LanternSplitPane
export { LanternSplitPane }

// Canvas of boxes and lines: gestures, on demand. The server renders the picture.
const LanternFlowCanvas = lazyHook(() => import("./hooks/flow_canvas.js").then((m) => m.LanternFlowCanvas))
Hooks.LanternFlowCanvas = LanternFlowCanvas
export { LanternFlowCanvas }
