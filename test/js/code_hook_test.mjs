import assert from "node:assert/strict"
import { afterEach, mock, test } from "node:test"
import { mountHook } from "./helpers/dom.mjs"
import { LanternCode } from "../../assets/js/hooks/code.js"

let ctx, sent
afterEach(() => {
  ctx.unmount()
  mock.timers.reset()
})

const settle = () => new Promise((resolve) => setImmediate(resolve))
const field = () => ctx.document.getElementById("code")
const form = () => ctx.document.querySelector("form")
const at = () => ctx.document.querySelector(".boxes").style.getPropertyValue("--lui-at")

function mount() {
  mock.timers.enable({ apis: ["setTimeout"] })
  ctx = mountHook(LanternCode, `<form><div class="boxes"></div><input id="code"><button></button></form>`, { rootId: "code" })
  sent = []
  form().requestSubmit = () => sent.push(field().value)
}
// What a key, a paste or the phone's suggestion leaves in the field.
function write(value, caret = value.length) {
  field().value = value
  field().setSelectionRange(caret, caret)
  field().dispatchEvent(new ctx.window.Event("input", { bubbles: true }))
  mock.timers.tick(0)
}
async function answer(wrong) {
  form().classList.add("phx-submit-loading")
  await settle()
  field().toggleAttribute("aria-invalid", wrong)
  if (wrong) field().setAttribute("aria-invalid", "true")
  form().classList.remove("phx-submit-loading")
  await settle()
}

test("the last digit sends the form, once", () => {
  mount()
  for (const value of ["4", "48", "482", "4829", "48291"]) write(value)
  assert.deepEqual(sent, [])
  write("482913")
  assert.deepEqual(sent, ["482913"])
  write("4829137")
  field().dispatchEvent(new ctx.window.Event("input"))
  mock.timers.tick(0)
  assert.equal(field().value, "482913")
  assert.deepEqual(sent, ["482913"])
})

test("the form is sent after LiveView has seen the last digit", () => {
  mount()
  form().addEventListener("input", () => sent.push("change"))
  write("482913")
  assert.deepEqual(sent, ["change", "482913"])
})

test("a pasted code may have spaces, a dash or words around it", () => {
  mount()
  write(" 482-913\n")
  write("")
  write("Your code: 482 914")
  assert.deepEqual(sent, ["482913", "482914"])
})

test("what is no digit falls out, and the caret stays where people write", () => {
  mount()
  write("4x82", 2)
  assert.equal(field().value, "482")
  assert.equal(field().selectionStart, 1)
})

test("a code that people correct is sent again", () => {
  mount()
  write("482913")
  write("48291")
  write("482913")
  assert.deepEqual(sent, ["482913", "482913"])
})

test("after a wrong code the next digit starts a new one, and the same code can be sent again", async () => {
  mount()
  write("111111")
  await answer(true)
  assert.equal(ctx.document.activeElement, field())
  assert.deepEqual([field().selectionStart, field().selectionEnd], [0, 6])
  write("111111")
  assert.deepEqual(sent, ["111111", "111111"])
})

test("after a right code the field stays as it is", async () => {
  mount()
  write("482913")
  await answer(false)
  assert.deepEqual([field().selectionStart, field().selectionEnd], [6, 6])
  assert.notEqual(ctx.document.activeElement, field())
})

test("the ring follows the caret, and stays in the last box", () => {
  mount()
  assert.equal(at(), "0")
  write("48")
  assert.equal(at(), "2")
  field().setSelectionRange(1, 1)
  ctx.document.dispatchEvent(new ctx.window.Event("selectionchange"))
  assert.equal(at(), "1")
  write("482913")
  assert.equal(at(), "5")
  field().setSelectionRange(0, 0)
  field().dispatchEvent(new ctx.window.Event("focus"))
  field().setSelectionRange(3, 3)
  mock.timers.tick(0)
  assert.equal(at(), "3")
})

test("nothing is left after it goes", () => {
  mount()
  ctx.hook.destroyed()
  write("482 913")
  assert.equal(field().value, "482 913")
  assert.deepEqual(sent, [])
})
