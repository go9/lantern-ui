import assert from "node:assert/strict"
import { afterEach, beforeEach, test } from "node:test"
import { keydown, mountHook } from "./helpers/dom.mjs"
import { LanternRowTree } from "../../assets/js/hooks/row_tree.js"

let ctx
const row = (id, depth, parent, open) => `<tr data-depth="${depth}" data-row="${id}" tabindex="-1" data-lantern-list-item><td>
  ${parent ? `<button data-part="tree-toggle" ${open ? "data-open" : ""} aria-expanded="${!!open}"></button>` : ""}<a href="#">${id}</a></td></tr>`
const html = `<div id="t-tree" data-lantern-list-nav><table><tbody>
  ${row(1, 0, true, true)}${row(2, 1, true)}${row(3, 2)}${row(4, 1)}${row(5, 0)}</tbody></table></div>`

// Keeps what the browser remembers from one test to the next out.
beforeEach(() => {
  const kept = new Map()
  Object.defineProperty(globalThis, "localStorage", {
    configurable: true, writable: true,
    value: { getItem: (key) => kept.get(key) ?? null, setItem: (key, value) => kept.set(key, value) },
  })
  ctx = mountHook(LanternRowTree, html)
})
afterEach(() => ctx.unmount())

const tr = (id) => ctx.el.querySelector(`[data-row="${id}"]`)
const seen = () => [...ctx.el.querySelectorAll("tr:not([hidden])")].map((one) => one.dataset.row).join("")
const press = (id, key) => { tr(id).focus(); keydown(tr(id), key) }

test("starts as the server says, and a press opens and closes", () => {
  assert.equal(seen(), "1245")
  tr(2).querySelector("button").click()
  assert.equal(seen(), "12345")
  tr(1).querySelector("button").click()
  assert.equal(seen(), "15")
})

test("remembers it over a patch and a reload, also inside a closed row", () => {
  tr(2).querySelector("button").click()
  tr(1).querySelector("button").click()
  for (const one of ctx.el.querySelectorAll("tr")) one.hidden = false
  ctx.hook.updated()
  assert.equal(seen(), "15")
  ctx.hook.mounted()
  tr(1).querySelector("button").click()
  assert.ok(tr(1))
  assert.equal(JSON.parse(localStorage.getItem("lui-rows:t-tree"))[2], true)
})

test("right opens, then goes to the first row below; left closes, then goes to the parent", () => {
  press(2, "ArrowRight")
  assert.equal(seen(), "12345")
  press(2, "ArrowRight")
  assert.equal(ctx.document.activeElement, tr(3))
  press(3, "ArrowRight")
  assert.equal(ctx.document.activeElement, tr(3))
  press(3, "ArrowLeft")
  assert.equal(ctx.document.activeElement, tr(2))
  press(2, "ArrowLeft")
  assert.equal(seen(), "1245")
  press(4, "ArrowLeft")
  assert.equal(ctx.document.activeElement, tr(1))
})

test("the arrows of a control in a row are its own", () => {
  const link = tr(1).querySelector("a")
  link.focus()
  assert.equal(keydown(link, "ArrowLeft").defaultPrevented, false)
  assert.equal(seen(), "1245")
})
