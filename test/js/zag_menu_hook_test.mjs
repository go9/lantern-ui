// Behavioural tests for the Zag-driven menus (`assets/js/zag/menu.js`),
// serving `dropdown/1` (`LanternDropdown`).
//
// Fixtures mirror the HEEx output: `data-zag` roots, Zag anatomy
// (`data-scope="menu"` + `data-part`), `role="menu"`, `lui-*` styling
// untouched. Covers: click toggle, item-click close, arrow-key nav,
// controlled mode, patch-does-not-reset, set-open events, and the menu
// component's stable trigger/content ids.

import assert from "node:assert/strict"
import { afterEach, test } from "node:test"

import { mountZag, sleep, waitFor } from "./helpers/zag_mount.mjs"

const { LanternZagDropdown } = await import("../../assets/js/zag/menu.js")

const mounts = []
afterEach(() => {
  mounts.splice(0).forEach((m) => m.unmount())
})

function dropdownFixture({ id = "row-actions", mode = "client", open = false, extraRoot = "" } = {}) {
  const binding =
    mode === "controlled" ? `data-controlled data-value="${open}"` : `data-default-value="${open}"`
  return `
  <div id="${id}" data-zag ${binding}
    data-placement="bottom-end" ${extraRoot}>
    <div data-scope="menu" data-part="trigger" class="lui-dropdown-trigger">
      <button type="button" aria-haspopup="menu" aria-expanded="false">Actions</button>
    </div>
    <div data-scope="menu" data-part="positioner">
      <div data-scope="menu" data-part="content" class="lui-dropdown-menu" role="menu" hidden>
        <button type="button" role="menuitem" tabindex="-1">Download</button>
        <a role="menuitem" tabindex="-1" href="/preview">Preview</a>
        <div role="separator"></div>
        <button type="button" role="menuitem" tabindex="-1" disabled>Delete</button>
      </div>
    </div>
  </div>`
}

function mountDropdown(html, opts = {}) {
  const ctx = mountZag(LanternZagDropdown, html, {
    rootId: "row-actions",
    componentKey: "__lanternDropdown",
    clientEvent: "menu-toggled",
    ...opts,
  })
  mounts.push(ctx)
  return ctx
}

const content = (el) => el.querySelector('[data-part="content"]')
const openMenu = (el) => el.querySelector('[data-part="trigger"] button, [data-part="trigger"]').click()

const press = ({ el, window }, key) =>
  content(el).dispatchEvent(new window.KeyboardEvent("keydown", { key, bubbles: true, cancelable: true }))

test("dropdown: clicking the trigger toggles; item click closes", async () => {
  const { el, component } = mountDropdown(dropdownFixture())
  await sleep()

  assert.equal(component().api.open, false)

  openMenu(el)
  await waitFor(() => component().api.open === true)
  assert.equal(content(el).hidden, false)
  assert.equal(content(el).getAttribute("role"), "menu")
  // The toggle's expanded state is delegate-owned too.
  assert.equal(el.querySelector("[aria-haspopup]").getAttribute("aria-expanded"), "true")

  el.querySelector('[role="menuitem"]').click()
  await waitFor(() => component().api.open === false)
  assert.equal(content(el).hidden, true)
  assert.equal(el.querySelector("[aria-haspopup]").getAttribute("aria-expanded"), "false")
})

test("dropdown: ArrowDown on the focused trigger opens on the first item", async () => {
  const { el, component, window } = mountDropdown(dropdownFixture())
  await sleep()

  // Real browsers focus before keys: focus moves idle -> closed, where
  // ARROW_DOWN opens.
  el.querySelector('[data-part="trigger"] button').focus()
  const trigger = el.querySelector('[data-part="trigger"]')
  trigger.dispatchEvent(new window.KeyboardEvent("keydown", { key: "ArrowDown", bubbles: true }))
  await waitFor(() => component().api.open === true)
  assert.equal(content(el).hidden, false)
})

test("dropdown: arrows move highlight across enabled items only", async () => {
  const { el, component, window } = mountDropdown(dropdownFixture())
  await sleep()

  openMenu(el)
  await waitFor(() => component().api.open === true)

  const menu = content(el)
  menu.dispatchEvent(new window.KeyboardEvent("keydown", { key: "ArrowDown", bubbles: true }))
  await sleep()
  menu.dispatchEvent(new window.KeyboardEvent("keydown", { key: "ArrowDown", bubbles: true }))
  await sleep()

  // Download -> Preview; the disabled Delete is skipped by Zag's DOM query.
  const highlighted = menu.querySelector('[data-highlighted]')
  assert.ok(highlighted, "an item is highlighted")
  assert.equal(highlighted.textContent, "Preview")
  void component
})

test("dropdown: an unrelated patch does not reset open state", async () => {
  const ctx = mountDropdown(dropdownFixture())
  const { el, component } = ctx
  await sleep()

  openMenu(el)
  await waitFor(() => component().api.open === true)

  ctx.patch((root) => root.setAttribute("data-placement", "top-start"))
  await sleep()

  assert.equal(component().api.open, true)
  assert.equal(content(el).hidden, false)
})

test("dropdown: server set-open is id-scoped", async () => {
  const { component, serverPush } = mountDropdown(dropdownFixture())
  await sleep()

  serverPush("lantern:menu:set-open", { id: "nope", open: true })
  await sleep(30)
  assert.equal(component().api.open, false)

  serverPush("lantern:menu:set-open", { id: "row-actions", open: true })
  await waitFor(() => component().api.open === true)

  // In client mode a server close applies (no strict truth to defend).
  serverPush("lantern:menu:set-open", { id: "row-actions", open: false })
  await waitFor(() => component().api.open === false)
})

test("dropdown: custom toggle slot keeps menu-button ARIA off the role-less wrapper", async () => {
  const html = `
  <div id="custom-dd" data-zag data-default-value="false" data-placement="bottom-start">
    <div data-scope="menu" data-part="trigger"><button type="button">Actions</button></div>
    <div data-scope="menu" data-part="positioner">
      <div data-scope="menu" data-part="content" hidden role="menu">
        <button type="button" role="menuitem" tabindex="-1">New</button>
      </div>
    </div>
  </div>`
  const ctx = mountZag(LanternZagDropdown, html, { rootId: "custom-dd", componentKey: "__lanternDropdown" })
  mounts.push(ctx)
  const { el, component } = ctx
  await sleep()

  el.querySelector("button").click()
  await waitFor(() => component().api.open === true)

  const wrapper = el.querySelector('[data-part="trigger"]')
  for (const name of ["aria-haspopup", "aria-expanded", "aria-controls"]) {
    assert.equal(wrapper.hasAttribute(name), false, `${name} on the wrapper div`)
  }
  const button = wrapper.querySelector("button")
  assert.equal(button.getAttribute("aria-haspopup"), "menu")
  assert.equal(button.getAttribute("aria-expanded"), "true")
  assert.ok(button.getAttribute("aria-controls"))
})

test("dropdown: an icon button in a tooltip gets the menu-button ARIA, not the tooltip", async () => {
  const html = dropdownFixture().replace(
    /<button type="button" aria-haspopup.*?<\/button>/,
    '<span data-scope="tooltip" data-part="trigger" tabindex="0"><button type="button" aria-label="More">x</button></span>'
  )
  const { el } = mountDropdown(html)
  await sleep()

  const button = el.querySelector("[aria-label=More]")
  assert.equal(button.getAttribute("aria-haspopup"), "menu")
  assert.equal(button.getAttribute("aria-expanded"), "false")
  assert.equal(button.parentElement.hasAttribute("aria-haspopup"), false)
})

test("dropdown: Escape returns focus to the trigger control, not <body>", async () => {
  const { el, component, window } = mountDropdown(dropdownFixture())
  await sleep()

  const button = el.querySelector('[data-part="trigger"] button')
  button.focus()
  openMenu(el)
  await waitFor(() => component().api.open === true)
  await sleep() // Zag focuses the menu a frame after it opens
  content(el).querySelector('[role="menuitem"]').focus()

  content(el).dispatchEvent(new window.KeyboardEvent("keydown", { key: "Escape", bubbles: true }))
  await waitFor(() => component().api.open === false)
  await sleep(150)
  assert.equal(window.document.activeElement, button)
})

test("dropdown: an item the server enables is enabled for the machine too", async () => {
  const ctx = mountDropdown(dropdownFixture())
  await sleep()
  const item = [...ctx.el.querySelectorAll('[role="menuitem"]')].at(-1)
  assert.equal(item.hasAttribute("data-disabled"), true)

  ctx.patch(() => (item.disabled = false))
  await sleep()
  assert.equal(item.hasAttribute("data-disabled"), false)
  assert.equal(item.hasAttribute("aria-disabled"), false)
})

// LiveView finds an item by the id the server gave it, and empties one it cannot find.
test("dropdown: an item keeps its own id, and is the active one by that id", async () => {
  const html = dropdownFixture().replace('<a role="menuitem"', '<a id="preview" role="menuitem"')
  const ctx = mountDropdown(html)
  await sleep()
  openMenu(ctx.el)
  await waitFor(() => ctx.component().api.open === true)
  const link = ctx.el.querySelector("a")
  for (let i = 0; i < 2; i++) press(ctx, "ArrowDown")
  await waitFor(() => link.hasAttribute("data-highlighted"))
  assert.equal(link.id, "preview")
  assert.equal(content(ctx.el).getAttribute("aria-activedescendant"), "preview")

  let clicks = 0
  link.addEventListener("click", (event) => event.preventDefault() ?? clicks++)
  press(ctx, "Enter")
  await waitFor(() => ctx.component().api.open === false)
  assert.equal(clicks, 1)
})

// WAI-ARIA APG, menu button pattern.
test("dropdown: Home, End, the arrows, a letter and Enter", async () => {
  const ctx = mountDropdown(dropdownFixture())
  await sleep()
  const marked = () => content(ctx.el).querySelector("[data-highlighted]")?.textContent
  openMenu(ctx.el)
  await waitFor(() => ctx.component().api.open === true)
  // Delete is disabled, so Preview is the last one.
  for (const [key, text] of [["End", "Preview"], ["Home", "Download"], ["ArrowDown", "Preview"], ["ArrowUp", "Download"], ["p", "Preview"]]) {
    press(ctx, key)
    await waitFor(() => marked() === text).catch(() => assert.fail(`${key}: ${marked()}, not ${text}`))
  }
  press(ctx, "Home")
  let clicks = 0
  content(ctx.el).querySelector("button").addEventListener("click", () => clicks++)
  await waitFor(() => marked() === "Download")
  press(ctx, "Enter")
  await waitFor(() => ctx.component().api.open === false)
  assert.equal(clicks, 1)
})

test("dropdown: checks every item's visibility before writing item attributes", async () => {
  const ctx = mountDropdown(dropdownFixture())
  await sleep()
  const menu = ctx.component()
  const items = menu.items()
  const read = globalThis.getComputedStyle
  const seen = new Set()
  globalThis.getComputedStyle = (el, ...rest) => {
    if (items.includes(el)) seen.add(el)
    return read(el, ...rest)
  }
  const spread = menu.spreadProps
  menu.spreadProps = function (item, props) {
    assert.equal(seen.size, items.length)
    return spread.call(this, item, props)
  }
  try {
    menu.applyItemProps()
    assert.equal(seen.size, 3)
  } finally {
    globalThis.getComputedStyle = read
    menu.spreadProps = spread
  }
})

test("dropdown: the arrows skip an item that is hidden", async () => {
  const html = dropdownFixture().replace('tabindex="-1">Download', 'tabindex="-1" style="display: none">Download')
  const ctx = mountDropdown(html)
  await sleep()
  openMenu(ctx.el)
  await waitFor(() => ctx.component().api.open)
  press(ctx, "ArrowDown")
  await waitFor(() => ctx.el.querySelector("[data-highlighted]"))
  assert.equal(ctx.el.querySelector("[data-highlighted]").textContent, "Preview")
  // A link too, and only while it is hidden.
  const link = ctx.el.querySelector("a[role=menuitem]")
  ctx.patch(() => (link.style.display = "none"))
  assert.equal(link.hasAttribute("data-disabled"), true)
  ctx.patch(() => (link.style.display = ""))
  assert.equal(link.hasAttribute("data-disabled"), false)
})
