// LanternAgentFineTuneCard: what the server hears, and what a patch may not touch.
import assert from "node:assert/strict"
import { test } from "node:test"
import { mountHook } from "./helpers/dom.mjs"
import hooks from "../../priv/static/lantern_ui_agent.js"

const HTML = `<form>
  <label data-value="324"><span class="lui-agent-tune-scrub">W</span><input type="number" name="width" value="324" min="40" max="999"></label>
  <label data-value="1.0"><span class="lui-agent-tune-scrub">Speed</span><input type="number" name="speed" value="1.0" min="0.5" max="2" step="0.1"></label>
  <input type="radio" name="layout" value="row" checked><input type="radio" name="layout" value="grid">
</form>`

const card = (fn) => async () => {
  const h = mountHook(hooks.LanternAgentFineTuneCard, HTML)
  const { window, el, hook } = h
  window.HTMLElement.prototype.setPointerCapture = () => {}
  const [width, speed] = el.querySelectorAll("[type=number]")
  const heard = []
  window.addEventListener("input", (e) => heard.push(e.target.value))
  const mouse = (target, type, x = 0) => target.dispatchEvent(new window.MouseEvent(type, { bubbles: true, cancelable: true, clientX: x }))
  const type = (input, value) => {
    input.value = value
    input.dispatchEvent(new window.Event("input", { bubbles: true }))
  }
  const change = (input) => input.dispatchEvent(new window.Event("change", { bubbles: true }))
  try {
    await fn({ window, el, hook, width, speed, heard, mouse, type, change, handle: (input) => input.previousElementSibling })
  } finally {
    h.unmount()
  }
}

test("dragging a name moves its number one step for two pixels, and stays inside the limits", card(async (c) => {
  c.mouse(c.handle(c.width), "pointerdown", 100)
  c.mouse(c.el, "pointermove", 120)
  assert.equal(c.width.value, "334")
  assert.deepEqual(c.heard, [], "not one event for every pixel")
  c.mouse(c.el, "pointermove", 5000)
  c.mouse(c.el, "pointerup", 5000)
  assert.deepEqual(c.heard, ["999"])
  const click = !c.mouse(c.handle(c.width), "click")
  assert.ok(click, "the drag must not end as a click on the label")
  c.mouse(c.el, "pointermove", 0)
  assert.equal(c.width.value, "999", "the drag is over")
}))

test("a drag that goes on is heard along the way", card(async (c) => {
  c.mouse(c.handle(c.speed), "pointerdown", 0)
  c.mouse(c.el, "pointermove", 6)
  await new Promise((resolve) => setTimeout(resolve, 80))
  assert.deepEqual(c.heard, ["1.3"])
}))

test("a click on a name that did not drag reaches the field", card(async (c) => {
  c.mouse(c.handle(c.width), "pointerdown", 10)
  c.mouse(c.el, "pointerup", 10)
  assert.ok(c.mouse(c.handle(c.width), "click"))
  assert.deepEqual(c.heard, [])
}))

test("a patch leaves the number under the pointer alone", card(async (c) => {
  c.mouse(c.handle(c.width), "pointerdown", 0)
  c.mouse(c.el, "pointermove", 20)
  c.width.value = "280"
  c.hook.updated()
  assert.equal(c.width.value, "334")
}))

test("the server hears whole numbers only, and the field corrects itself at the end", card(async (c) => {
  c.type(c.width, "3")
  c.type(c.width, "")
  assert.deepEqual(c.heard, [])
  c.type(c.width, "350")
  assert.deepEqual(c.heard, ["350"])
  c.type(c.width, "3")
  c.change(c.width)
  assert.deepEqual(c.heard, ["350", "40"])
  c.type(c.width, "")
  c.change(c.width)
  assert.equal(c.width.value, "324", "an empty field takes the number the server has")
}))

test("Shift and an arrow is ten steps", card(async (c) => {
  const press = (key, shiftKey) => c.speed.dispatchEvent(new c.window.KeyboardEvent("keydown", { key, shiftKey, bubbles: true, cancelable: true }))
  assert.equal(press("ArrowUp", true), false)
  assert.equal(c.speed.value, "2.0")
  press("ArrowDown", true)
  assert.equal(c.speed.value, "1.0")
  assert.deepEqual(c.heard, ["2.0", "1.0"])
  assert.equal(press("ArrowUp", false), true, "one step is the browser's")
}))

test("a field left without an edit shows what the server has by now", card(async (c) => {
  const leave = () => c.width.dispatchEvent(new c.window.Event("focusout", { bubbles: true }))
  c.width.parentElement.dataset.value = "280"
  leave()
  assert.equal(c.width.value, "280")
  c.type(c.width, "300")
  leave()
  assert.equal(c.width.value, "300", "an edit on its way stays")
  c.width.parentElement.dataset.value = "290"
  c.hook.updated()
  leave()
  assert.equal(c.width.value, "290")
}))

test("a clicked radio button follows the server again after a patch", card(async (c) => {
  const [row, grid] = c.el.querySelectorAll("[type=radio]")
  grid.checked = true
  c.hook.updated()
  assert.ok(row.checked)
}))

test("Shift and the down arrow is ten steps back, and a plain arrow is the browser's", card(async (c) => {
  const press = (key, shiftKey) => c.width.dispatchEvent(new c.window.KeyboardEvent("keydown", { key, shiftKey, bubbles: true, cancelable: true }))
  assert.equal(press("ArrowDown", true), false)
  assert.deepEqual(c.heard, ["314"])
  assert.equal(press("ArrowDown", false), true)
  assert.equal(press("Enter", false), true, "the form sends it")
}))

test("a number nobody knows stays empty, and can be dragged from its lowest", card(async (c) => {
  c.width.value = ""
  delete c.width.closest("label").dataset.value
  c.change(c.width)
  assert.equal(c.width.value, "")
  assert.deepEqual(c.heard, [])
  c.mouse(c.handle(c.width), "pointerdown", 0)
  c.mouse(c.el, "pointermove", 2)
  assert.equal(c.width.value, "40")
}))
