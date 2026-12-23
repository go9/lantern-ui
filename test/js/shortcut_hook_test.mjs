import assert from "node:assert/strict"
import { afterEach, test } from "node:test"
import { mountHook } from "./helpers/dom.mjs"
import { claimEscape } from "../../assets/js/layer.js"
import { LanternShortcut } from "../../assets/js/hooks/shortcut.js"

let ctx, pressed
afterEach(() => ctx.unmount())

function mount(key, html = "") {
  ctx = mountHook(LanternShortcut, `<button hidden data-key="${key}"></button>${html}`)
  pressed = 0
  ctx.el.addEventListener("click", () => pressed++)
}
function press(key, { on = ctx.document.body, ...init } = {}) {
  const event = new ctx.window.KeyboardEvent("keydown", { key, bubbles: true, cancelable: true, composed: true, ...init })
  on.dispatchEvent(event)
  return event
}

test("its key presses it, and no other key does", () => {
  mount("c")
  assert.ok(press("c").defaultPrevented)
  press("C") // Caps Lock
  assert.equal(pressed, 2)
  press("x")
  press("C", { shiftKey: true })
  for (const modifier of ["metaKey", "ctrlKey", "altKey", "repeat", "isComposing"]) press("c", { [modifier]: true })
  assert.equal(pressed, 2)
  ctx.hook.destroyed()
  press("c")
  assert.equal(pressed, 2)
})

test("a key that needs Shift", () => {
  mount("?")
  press("?", { shiftKey: true })
  assert.equal(pressed, 1)
})

test("not while people type", () => {
  mount("c", `<input><input type="checkbox"><textarea></textarea><select></select>
    <div contenteditable="true"><b>x</b></div><div role="textbox"></div><button class="b"></button>`)
  for (const el of ctx.document.querySelectorAll("input:not([type]), textarea, select, b, [role]")) press("c", { on: el })
  assert.equal(pressed, 0)
  for (const el of ctx.document.querySelectorAll("[type=checkbox], .b")) press("c", { on: el })
  assert.equal(pressed, 2)
})

test("not under a dialog or a menu, but in it", () => {
  mount("c", `<div id="menu"></div><div aria-modal="true" id="modal"></div>`)
  press("c")
  assert.equal(pressed, 0)
  const modal = ctx.document.getElementById("modal")
  modal.append(ctx.el)
  press("c")
  assert.equal(pressed, 1)
  claimEscape(ctx.document.getElementById("menu"))
  press("c")
  assert.equal(pressed, 1)
})

test("the first of two shortcuts wins", () => {
  mount("c")
  ctx.document.body.addEventListener("keydown", (e) => e.preventDefault())
  press("c")
  assert.equal(pressed, 0)
})

test("not in a layer that is closed", () => {
  mount("c", `<div id="modal" hidden><div aria-modal="true"></div></div>`)
  const modal = ctx.document.getElementById("modal")
  modal.firstElementChild.append(ctx.el)
  press("c")
  assert.equal(pressed, 0)
  modal.hidden = false
  press("c")
  assert.equal(pressed, 1)
})

test("Enter and Space belong to the button or link that has the focus", () => {
  mount("Enter", `<button class="b"></button><a href="/x">x</a><div role="tab" tabindex="0"></div><main tabindex="-1"></main>`)
  for (const el of ctx.document.querySelectorAll(".b, a, [role]")) assert.ok(!press("Enter", { on: el }).defaultPrevented)
  assert.equal(pressed, 0)
  press("Enter", { on: ctx.document.querySelector("main") })
  press("Enter")
  assert.equal(pressed, 2)
})
