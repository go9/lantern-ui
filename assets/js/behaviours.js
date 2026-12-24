// Library behaviours consumers opt into with data attributes — no page-local
// hook. `installBehaviours(document)` is idempotent per document.

import { keyIsFree } from "./layer.js"

const PERSIST_PREFIX = "lantern:persist:"

function listItems(list) {
  return [...list.querySelectorAll("[data-lantern-list-item]")].filter(
    (el) => !el.hidden && el.offsetParent !== null,
  )
}

export function roveList(list, target) {
  const items = listItems(list)
  if (items.length === 0) return
  for (const item of items) item.tabIndex = item === target ? 0 : -1
  target?.focus()
}

function openListItem(item) {
  const link = item.matches("a[href]") ? item : item.querySelector(".lui-row-link, .lui-row-main") || item.querySelector("a[href]")
  if (link) {
    link.click()
    return
  }
  item.click()
}

function onListNavKey(e) {
  const list =
    e.target.closest?.("[data-lantern-list-nav]") || document.querySelector('[data-lantern-list-nav="page"]')
  if (!list || !keyIsFree(e, list)) return

  const items = listItems(list)
  if (items.length === 0) return
  const current = items.find((item) => item === e.target || item.contains(e.target))
  let next = null
  if (!current) {
    // From elsewhere on the page only the letters count, and the first one returns to the row people left.
    if (e.key === "j" || e.key === "k") next = items.find((item) => item.tabIndex === 0) || items[0]
  } else if (e.key === "Enter") {
    if (current !== e.target) return
    e.preventDefault()
    openListItem(current)
    return
  } else if (e.key === "j" || e.key === "ArrowDown") next = items[Math.min(items.indexOf(current) + 1, items.length - 1)]
  else if (e.key === "k" || e.key === "ArrowUp") next = items[Math.max(items.indexOf(current) - 1, 0)]
  else if (e.key === "Home") next = items[0]
  else if (e.key === "End") next = items[items.length - 1]

  if (next && next !== current) {
    e.preventDefault()
    roveList(list, next)
  }
}

function initList(list) {
  const items = listItems(list)
  const current =
    items.find((item) => item === list.ownerDocument.activeElement) || items.find((item) => item.tabIndex === 0) || items[0]
  for (const item of items) {
    item.tabIndex = item === current ? 0 : -1
    // The row is the tab stop, and Enter opens the link in it.
    const link = item.querySelector(".lui-row-link")
    if (link) link.tabIndex = -1
  }
}

function storage(root) {
  try {
    const view = root?.ownerDocument?.defaultView || (typeof window !== "undefined" ? window : null)
    return view?.localStorage ?? null
  } catch {
    return null
  }
}

export function readPersist(root, key) {
  try {
    return storage(root)?.getItem(PERSIST_PREFIX + key) ?? null
  } catch {
    return null
  }
}

export function writePersist(root, key, value) {
  try {
    storage(root)?.setItem(PERSIST_PREFIX + key, value)
  } catch {
    /* quota / private mode */
  }
}

function persistRoot(el) {
  return el.closest("[data-lantern-persist]") || el
}

function isPersistedOpen(root) {
  if (root.tagName === "DETAILS") return root.open
  if (root.getAttribute("aria-expanded") === "true") return true
  const toggle = root.querySelector("[data-lantern-persist-toggle], [aria-expanded]")
  if (toggle?.getAttribute("aria-expanded") === "true") return true
  return root.dataset.open === "true" || root.hasAttribute("open")
}

function setPersistedOpen(root, open) {
  if (root.tagName === "DETAILS") {
    root.open = open
    return
  }
  const toggle =
    root.matches("[data-lantern-persist-toggle]")
      ? root
      : root.querySelector("[data-lantern-persist-toggle], [aria-expanded]")
  const panel = root.querySelector("[data-lantern-persist-panel]")
  root.dataset.open = open ? "true" : "false"
  if (open) root.setAttribute("open", "")
  else root.removeAttribute("open")
  if (toggle) toggle.setAttribute("aria-expanded", String(open))
  if (panel) panel.hidden = !open
}

function restorePersist(root) {
  const key = root.getAttribute("data-lantern-persist")
  if (!key) return
  const stored = readPersist(root, key)
  if (stored === "open") setPersistedOpen(root, true)
  if (stored === "closed") setPersistedOpen(root, false)
}

let applying = false

function restoreAll(doc) {
  if (applying || !doc) return
  applying = true
  try {
    doc.querySelectorAll("[data-lantern-persist]").forEach(restorePersist)
    doc.querySelectorAll("[data-lantern-list-nav]").forEach(initList)
    doc.querySelectorAll("[data-lantern-draft]").forEach(restoreDraft)
  } finally {
    applying = false
  }
}

// `color_input`: the text posts, and the picker beside it, which has no name, follows and fills it.
function onColor(e) {
  const { target, type } = e
  if (target.matches?.(".lui-color-swatch")) {
    e.stopPropagation()
    target.nextElementSibling.value = target.value
    target.nextElementSibling.dispatchEvent(new Event(type, { bubbles: true }))
  } else if (target.matches?.(".lui-color-hex")) {
    target.previousElementSibling.value = target.value.replace(/^#(.)(.)(.)$/, "#$1$1$2$2$3$3")
  }
}

export function installBehaviours(doc = typeof document === "undefined" ? null : document) {
  if (!doc?.documentElement) return
  if (doc.documentElement.dataset.lanternBehaviours === "1") {
    restoreAll(doc)
    return
  }
  doc.documentElement.dataset.lanternBehaviours = "1"
  doc.addEventListener("keydown", onListNavKey, true)
  doc.addEventListener("click", onPersistClick)
  doc.addEventListener("input", onColor)
  doc.addEventListener("input", onDraft)
  doc.defaultView?.addEventListener("phx:lantern:clear-field", ({ detail }) => clearField(doc.getElementById(detail.id)))
  doc.defaultView?.addEventListener("phx:lantern:clear-draft", ({ detail }) => clearDraft(doc.getElementById(detail.id)))
  doc.defaultView?.addEventListener("phx:lantern:reset-field", ({ detail }) => resetField(doc.getElementById(detail.id)))
  doc.addEventListener("change", onColor)
  doc.addEventListener("change", onSettingsNav)
  restoreAll(doc)
  // Joining puts `open` back the way the server sent it.
  doc.defaultView?.addEventListener("phx:page-loading-stop", () => restoreAll(doc))
  const Observer = doc.defaultView?.MutationObserver
  if (!Observer) return
  let timer = 0
  const mo = new Observer((records) => {
    for (const { addedNodes } of records) for (const node of addedNodes) shieldAdded(node)
    clearTimeout(timer)
    timer = setTimeout(() => restoreAll(doc), 0)
  })
  mo.observe(doc.documentElement, { childList: true, subtree: true })
}

// `JS.ignore_attributes` in `phx-mounted` keeps what the browser sets through a patch. LiveView runs
// it once, and in vain when the element comes while a parent is locked: it is in a copy then, outside
// the page. So these commands, and no others, run again on the element that reaches the page.
const SHIELDED = '[phx-mounted*="ignore_attrs"]'

export function runShield(el, liveSocket) {
  if (!liveSocket || !el.matches(SHIELDED)) return
  const commands = JSON.parse(el.getAttribute("phx-mounted")).filter(([name]) => name === "ignore_attrs")
  liveSocket.execJS(el, JSON.stringify(commands))
}

function shieldAdded(node) {
  const { liveSocket } = globalThis // as `mix phx.new` sets it
  if (!liveSocket || !node.isConnected || !node.querySelectorAll) return
  for (const el of [node, ...node.querySelectorAll(SHIELDED)]) runShield(el, liveSocket)
}

// What people typed in a field with a `draft`, until `LanternUI.clear_field`.
export const draftKey = (field) => `draft:${field.dataset.lanternDraft}`

function onDraft({ target }) {
  if (target.matches?.("[data-lantern-draft]")) writePersist(target, draftKey(target), target.value)
}

function restoreDraft(field) {
  const draft = readPersist(field, draftKey(field))
  // Only over what the server sent. What people typed since then stays.
  if (!draft || field.value !== field.defaultValue || draft === field.value) return
  field.value = draft
  field.dispatchEvent(new field.ownerDocument.defaultView.Event("input", { bubbles: true }))
}

function clearField(field) {
  if (!field) return
  field.value = ""
  clearDraft(field)
}

function clearDraft(field) {
  if (field?.dataset.lanternDraft) writePersist(field, draftKey(field), "")
}

// `LanternUI.reset_field`. The `select` component does it in its hook.
function resetField(field) {
  if (!field?.matches("input, textarea, select")) return
  if (field.matches("select")) for (const option of field.options) option.selected = option.defaultSelected
  else if (field.matches("[type=checkbox], [type=radio]")) field.checked = field.defaultChecked
  else field.value = field.defaultValue
}

// The areas of a settings page as one select, for a phone: it presses the link of the same place.
function onSettingsNav(e) {
  if (!e.target.matches?.("[data-lantern-settings-nav]")) return
  const links = e.target.closest(".lui-settings-page").querySelectorAll(".lui-settings-nav-item")
  links[e.target.selectedIndex]?.click()
}

// Only what a person does counts: a patch opens and closes a `<details>` too.
function onPersistClick(e) {
  const toggle = e.target.closest("[data-lantern-persist-toggle], details[data-lantern-persist] > summary")
  if (!toggle || e.defaultPrevented) return
  const root = persistRoot(toggle)
  const key = root.getAttribute("data-lantern-persist")
  if (!key) return
  const next = !isPersistedOpen(root)
  if (root.tagName !== "DETAILS") setPersistedOpen(root, next)
  writePersist(root, key, next ? "open" : "closed")
}
