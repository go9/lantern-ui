import assert from "node:assert/strict"
import { afterEach, beforeEach, test } from "node:test"
import { keydown, mountHook, type } from "./helpers/dom.mjs"
import { LanternEditable } from "../../assets/js/hooks/editable.js"

let ctx, sent, answer
const settle = () => new Promise((resolve) => setImmediate(resolve))
const input = () => ctx.el.querySelector("input")
const button = () => ctx.el.querySelector("button")
const editing = () => !input().hidden && ctx.el.querySelector("h1").hidden
const focused = () => ctx.document.activeElement

beforeEach(() => {
  ctx = mountHook(LanternEditable, `<div data-event="rename"><h1 data-part="text"><button data-part="edit">Old</button></h1>
    <input class="lui-editable-input" value="Old" phx-value-id="7" hidden required></div>`)
  ctx.document.hasFocus = () => true
  sent = []
  answer = () => {}
  ctx.hook.pushEvent = async (event, payload) => (sent.push([event, payload]), answer())
  button().click()
})
afterEach(() => ctx.unmount())

test("a press opens the field with the text selected", () => {
  assert.ok(editing())
  assert.equal(focused(), input())
  assert.equal(input().selectionEnd, 3)
})

test("Enter saves once, closes, and gives the focus back", async () => {
  type(input(), "New")
  keydown(input(), "Enter")
  input().dispatchEvent(new ctx.window.FocusEvent("focusout", { bubbles: true }))
  await settle()
  assert.deepEqual(sent, [["rename", { value: "New", was: "Old", id: "7" }]])
  assert.ok(!editing())
  assert.equal(focused(), button())
})

test("leaving the field saves, and does not take the focus back", async () => {
  type(input(), "New")
  input().blur()
  await settle()
  assert.equal(sent.length, 1)
  assert.ok(!editing())
  assert.notEqual(focused(), button())
})

test("Escape puts the old text back, for the next time too", () => {
  type(input(), "New")
  const event = keydown(input(), "Escape")
  assert.ok(event.defaultPrevented)
  assert.ok(!editing())
  button().click()
  assert.equal(input().value, "Old")
  assert.deepEqual(sent, [])
})

test("the same text is not sent, and an empty required one stays open", () => {
  keydown(input(), "Enter")
  assert.ok(!editing())
  button().click()
  type(input(), "")
  keydown(input(), "Enter")
  assert.ok(editing())
  assert.deepEqual(sent, [])
})

for (const [why, reply] of [
  ["the server gives an error", () => { ctx.el.dataset.error = "" }],
  ["there is no connection", () => { throw new Error("offline") }],
]) {
  test(`stays open with the text when ${why}`, async () => {
    answer = reply
    type(input(), "New")
    keydown(input(), "Enter")
    await settle()
    assert.ok(editing())
    assert.equal(input().value, "New")
    keydown(input(), "Enter") // the same text again, to try once more
    await settle()
    assert.equal(sent.length, 2)
  })
}

test("a patch while people type leaves the field open", () => {
  input().hidden = true
  ctx.hook.updated()
  assert.ok(editing())
})

test("the text that somebody else saved meanwhile is not the one it opened with", async () => {
  input().setAttribute("value", "Theirs")
  type(input(), "Mine")
  keydown(input(), "Enter")
  await settle()
  assert.deepEqual([sent[0][1].value, sent[0][1].was], ["Mine", "Old"])
})

test("open_dialog opens it, from the page and from the server", () => {
  keydown(input(), "Escape")
  ctx.serverPush("lantern:dialog:open", { id: "other" })
  assert.ok(!editing())
  ctx.serverPush("lantern:dialog:open", { id: ctx.el.id })
  assert.ok(editing())
  type(input(), "New")
  ctx.el.dispatchEvent(new ctx.window.CustomEvent("lantern:dialog:open"))
  assert.equal(input().value, "New")
})
