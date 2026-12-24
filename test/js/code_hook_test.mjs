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
  ctx.document.execCommand = (_command, _ui, text) => put(text, "command")
}
const place = () => [field().selectionStart, field().selectionEnd]
// What the browser does with a text: it asks, puts it in, and says so. Its `insertText` command does the same.
function put(text, inputType = "insertText") {
  const event = (type, init) => field().dispatchEvent(Object.assign(new ctx.window.Event(type, { bubbles: true, cancelable: true }), init))
  if (inputType !== "command" && !event("beforeinput", { inputType, data: text })) return
  field().setRangeText(text, ...place(), "end")
  event("input", { inputType })
}
function press(key) {
  const down = new ctx.window.KeyboardEvent("keydown", { key, bubbles: true, cancelable: true })
  if (!field().dispatchEvent(down)) return
  const [from, to] = place()
  if (/^.$/.test(key)) put(key)
  if (key === "ArrowLeft") field().setSelectionRange(from - 1, from - 1)
  if (key === "Backspace") {
    field().setRangeText("", from === to ? from - 1 : from, to, "end")
    field().dispatchEvent(new ctx.window.Event("input", { bubbles: true }))
  }
  if (key === "Enter") form().requestSubmit()
  ctx.document.dispatchEvent(new ctx.window.Event("selectionchange"))
  mock.timers.tick(0)
}
const type = (keys) => [...keys].forEach(press)
const paste = (text) => {
  put(text, "insertFromPaste")
  mock.timers.tick(0)
}
const code = () => field().value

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
  type("48291")
  assert.deepEqual(sent, [])
  type("3")
  assert.deepEqual(sent, ["482913"])
  type("7")
  field().dispatchEvent(new ctx.window.Event("input"))
  mock.timers.tick(0)
  assert.equal(code(), "482913")
  assert.deepEqual(sent, ["482913"])
})

test("the form is sent after LiveView has seen the last digit", () => {
  mount()
  form().addEventListener("input", () => code() === "482913" && sent.push("change"))
  type("482913")
  assert.deepEqual(sent, ["change", "482913"])
})

test("keys do what they do in a plain field, and what is no digit does not get in", () => {
  mount()
  type("4x8 2")
  assert.equal(code(), "482")
  press("ArrowLeft")
  assert.deepEqual([at(), ...place()], ["2", 2, 2])
  press("Backspace")
  assert.deepEqual([code(), at()], ["42", "1"])
  type("a9")
  assert.deepEqual([code(), at()], ["492", "2"])
  press("Enter")
  assert.deepEqual(sent, ["492"])
})

test("in a full field a digit takes the place of the one at the caret", () => {
  mount()
  type("482973")
  field().setSelectionRange(4, 4)
  type("1")
  assert.deepEqual([code(), ...place()], ["482913", 5, 5])
  assert.deepEqual(sent, ["482973", "482913"])
})

test("a pasted code may have spaces, a dash or a sentence around it, and takes the place of what was there", () => {
  mount()
  for (const text of [" 482-913\n", "Your code: 482 914", "Account 1234: 482915 is valid for 10 minutes", "４８２９１６"]) paste(text)
  assert.deepEqual(sent, ["482913", "482914", "482915", "482916"])
  paste("no code here")
  assert.equal(code(), "482916")
})

test("a suggestion comes without a question before it", () => {
  mount()
  field().value = "482 913"
  field().dispatchEvent(new ctx.window.Event("input", { bubbles: true }))
  mock.timers.tick(0)
  assert.deepEqual(sent, ["482913"])
})

test("Undo sends nothing", () => {
  mount()
  type("482913")
  press("Backspace")
  field().value = "482913"
  field().dispatchEvent(Object.assign(new ctx.window.Event("input"), { inputType: "historyUndo" }))
  mock.timers.tick(0)
  assert.deepEqual(sent, ["482913"])
})

test("a code that people correct is sent again", () => {
  mount()
  type("482913")
  press("Backspace")
  type("3")
  assert.deepEqual(sent, ["482913", "482913"])
})

test("after a wrong code the next digit starts a new one, and the same code can be sent again", async () => {
  mount()
  type("111111")
  ctx.document.querySelector("button").focus()
  await answer(true)
  ctx.document.querySelector("button").focus() // LiveView gives it back to what was pressed
  mock.timers.tick(0)
  assert.equal(ctx.document.activeElement, field())
  assert.deepEqual(place(), [0, 6])
  type("111111")
  assert.deepEqual(sent, ["111111", "111111"])
})

test("after a right code the field stays as it is", async () => {
  mount()
  type("482913")
  await answer(false)
  mock.timers.tick(0)
  assert.deepEqual(place(), [6, 6])
  assert.notEqual(ctx.document.activeElement, field())
})

test("the ring follows the caret, and stays in the last box", () => {
  mount()
  assert.equal(at(), "0")
  type("48")
  assert.equal(at(), "2")
  type("2913")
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
  paste("482 913")
  assert.equal(code(), "482 913")
  assert.deepEqual(sent, [])
})
