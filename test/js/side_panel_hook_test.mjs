import assert from "node:assert/strict"
import { afterEach, test } from "node:test"
import { mountHook, sleep } from "./helpers/dom.mjs"
import { claimEscape, leaveLayer } from "../../assets/js/layer.js"
import { LanternSidePanel } from "../../assets/js/hooks/side_panel.js"

let ctx, ran, $
afterEach(() => ctx.unmount())

function mount({ open = false, rows = true } = {}) {
  const list = rows ? `<table><tr id="a" class="lui-tr" data-lantern-list-item tabindex="-1"></tr><tr id="b" class="lui-tr" data-lantern-list-item tabindex="-1"></tr></table>` : ""
  ctx = mountHook(
    LanternSidePanel,
    `<main>${list}<a id="page" href="#" aria-current="page"></a><button id="toggle"></button><input id="search">
     <aside id="panel" tabindex="-1" data-on-close="close" ${open ? "" : "hidden"}><button id="in"></button><input id="field"></aside></main>`,
    { rootId: "panel" },
  )
  ran = []
  ctx.hook.liveSocket = { execJS: (el, js) => ran.push(js) }
  $ = (id) => ctx.document.getElementById(id)
}
// What a patch does: the open row is marked, the panel shows it.
function show(row) {
  for (const el of ctx.document.querySelectorAll("tr")) el.removeAttribute("aria-current")
  if (row) $(row).setAttribute("aria-current", "true")
  $("panel").hidden = !row
  ctx.hook.updated()
}
async function escape(on = ctx.document.body, more) {
  const event = new ctx.window.KeyboardEvent("keydown", { key: "Escape", bubbles: true, cancelable: true, composed: true, ...more })
  on.dispatchEvent(event)
  await sleep(1)
}
const focused = () => ctx.document.activeElement.id

test("it takes the focus when it opens and gives it back to the row", () => {
  mount()
  $("a").focus()
  show("a")
  assert.equal(focused(), "panel")
  $("in").focus()
  show(null)
  assert.equal(focused(), "a")
})

test("while it is open the focus stays in the list, and the last row gets it back", () => {
  mount()
  $("a").focus()
  show("a")
  $("b").focus()
  show("b")
  assert.equal(focused(), "b")
  $("in").focus()
  show(null)
  assert.equal(focused(), "b")
})

test("an address that opens it takes no focus, and closing still finds the row", () => {
  mount({ open: true })
  assert.equal(focused(), "")
  show("b")
  $("in").focus()
  show(null)
  assert.equal(focused(), "b")
})

test("the row is gone, or never was in the list: the list gets the focus, or what is left", () => {
  mount()
  $("b").focus()
  show("b")
  $("b").remove()
  show(null)
  assert.equal(focused(), "a")
  ctx.unmount()
  mount({ open: true })
  $("in").focus()
  show(null)
  assert.equal(focused(), "a")
  for (const row of ctx.document.querySelectorAll("tr")) row.remove()
  $("panel").hidden = false
  ctx.hook.updated()
  show(null)
  assert.equal(focused(), "page")
})

test("without a list the focus goes back to the button, and stays where people took it", () => {
  mount({ rows: false })
  $("toggle").focus()
  $("panel").hidden = false
  ctx.hook.updated()
  assert.equal(focused(), "panel")
  $("panel").hidden = true
  ctx.hook.updated()
  assert.equal(focused(), "toggle")
  $("panel").hidden = false
  ctx.hook.updated()
  $("search").focus()
  $("panel").hidden = true
  ctx.hook.updated()
  assert.equal(focused(), "search")
})

test("Escape closes it from the panel and from the list, not when it is closed or in a field", async () => {
  mount()
  await escape()
  assert.deepEqual(ran, [])
  show("a")
  await escape($("in"))
  await escape($("a"))
  assert.deepEqual(ran, ["close", "close"])
  await escape($("field"))
  await escape($("search"))
  await escape($("in"), { isComposing: true })
  assert.equal(ran.length, 2)
  ctx.hook.destroyed()
  await escape($("in"))
  assert.equal(ran.length, 2)
})

test("an Escape that closes a menu, or that something in it used, leaves the panel open", async () => {
  mount()
  show("a")
  const menu = $("panel").appendChild(ctx.document.createElement("div"))
  claimEscape(menu)
  const close = () => leaveLayer(menu)
  ctx.document.addEventListener("keydown", close, { once: true })
  await escape($("in"))
  assert.deepEqual(ran, [])
  $("in").addEventListener("keydown", (e) => e.preventDefault(), { once: true })
  await escape($("in"))
  assert.deepEqual(ran, [])
  // A tooltip stops the key, but is not what people close.
  $("in").addEventListener("keydown", (e) => e.stopPropagation(), { once: true })
  await escape($("in"))
  assert.deepEqual(ran, ["close"])
})
