// The menubar hook, in a DOM shaped like `menubar/1`. Keys: WAI-ARIA APG, menubar pattern.
import assert from "node:assert/strict"
import { afterEach, test } from "node:test"

import { hooks, keydown, mountHook, sleep } from "./helpers/dom.mjs"

let ctx
afterEach(async () => {
  await sleep(20) // floating-ui places the menu after the event
  ctx.unmount()
})

const menu = (id, items, attrs = "") => `
  <div>
    <button id="${id}" data-part="trigger" role="menuitem" aria-controls="${id}-menu" aria-expanded="false" ${attrs}>${id}</button>
    <div id="${id}-menu" data-part="menu" role="menu" hidden>
      ${items.map((item) => `<button id="${item}" role="menuitem" tabindex="-1">${item}</button>`).join("")}
    </div>
  </div>`

function mount(help = "") {
  const html = menu("file", ["new", "open"]) + menu("edit", ["undo", "redo"]) + menu("help", ["about"], help)
  ctx = mountHook(hooks.LanternMenubar, `<div id="bar" role="menubar">${html}</div>`, { rootId: "bar" })
  return ctx
}

const focused = () => ctx.document.activeElement.id
const press = (...keys) => keys.map((key) => (keydown(ctx.document.activeElement, key), focused()))
const isOpen = (id) => !ctx.document.getElementById(`${id}-menu`).hidden
const tabStops = () => [...ctx.el.querySelectorAll('[data-part="trigger"]:enabled')].filter((t) => t.tabIndex === 0).map((t) => t.id)

test("the arrows, Home and End go through the row, around the ends", () => {
  mount()
  assert.deepEqual(tabStops(), ["file"])
  ctx.document.getElementById("file").focus()
  assert.deepEqual(press("ArrowRight", "End", "ArrowRight", "ArrowLeft", "Home"), ["edit", "help", "file", "help", "file"])
  assert.deepEqual(tabStops(), ["file"])
})

test("the arrows, Home and End go through an open menu, and Escape goes back to the row", () => {
  mount()
  ctx.document.getElementById("file").focus()
  assert.deepEqual(press("ArrowDown", "ArrowDown", "ArrowDown", "End", "Home", "ArrowUp"), ["new", "open", "new", "open", "new", "open"])
  assert.equal(isOpen("file"), true)
  assert.equal(ctx.document.getElementById("file").getAttribute("aria-expanded"), "true")
  assert.deepEqual(press("Escape"), ["file"])
  assert.equal(isOpen("file"), false)
  assert.deepEqual(press("ArrowUp"), ["open"])
})

test("left and right in an open menu open the next one", () => {
  mount()
  ctx.document.getElementById("file").focus()
  assert.deepEqual(press("ArrowDown", "ArrowRight"), ["new", "undo"])
  assert.deepEqual([isOpen("file"), isOpen("edit")], [false, true])
  press("Tab")
  assert.equal(isOpen("edit"), false)
})

test("choosing an item closes the menu and goes back to the row", () => {
  mount()
  ctx.document.getElementById("edit").click()
  assert.equal(focused(), "undo")
  ctx.document.getElementById("redo").click()
  assert.equal(isOpen("edit"), false)
  assert.equal(focused(), "edit")
})

test("an open menu stays open over a patch, and there is always one tab stop", () => {
  mount("disabled")
  ctx.document.getElementById("edit").click()
  ctx.document.getElementById("help").disabled = false
  ctx.hook.updated()
  assert.equal(isOpen("edit"), true)
  assert.deepEqual(tabStops(), ["edit"])

  // The one with the tab stop goes: another must take it, or Tab passes the row by.
  ctx.document.getElementById("edit").disabled = true
  ctx.hook.updated()
  assert.deepEqual(tabStops(), ["file"])
})
