import assert from "node:assert/strict"
import { afterEach, mock, test } from "node:test"
import { mountHook } from "./helpers/dom.mjs"
import { LanternSave } from "../../assets/js/hooks/save.js"

let ctx
afterEach(() => {
  ctx.unmount()
  mock.timers.reset()
})

const settle = () => new Promise((resolve) => setImmediate(resolve))
const button = () => ctx.document.getElementById("save")
const form = () => ctx.document.querySelector("form")
const state = () => button().dataset.state ?? ""
const heard = () => ctx.document.getElementById("save-status").textContent

function mount(html = (button) => `<form><input name="q">${button}</form>`) {
  mock.timers.enable({ apis: ["setTimeout"] })
  ctx = mountHook(LanternSave, html(`<button id="save" data-saved="false">
    <span class="lui-btn-answer"><span>Save</span><span></span><span> Saved </span></span></button>
    <span id="save-status"></span>`), { rootId: "save" })
}

// What LiveView does: it turns the button off, and the answer is in the page before the class goes.
async function submit(submitter = button()) {
  const event = new ctx.window.Event("submit")
  event.submitter = submitter
  form().dispatchEvent(event)
  await submitting()
}
async function submitting() {
  form().classList.add("phx-submit-loading")
  button().disabled = true
  await settle()
}
async function answer(saved) {
  button().dataset.saved = String(saved)
  form().classList.remove("phx-submit-loading")
  button().disabled = false
  await settle()
}

test("waits, says saved for two seconds, and is itself again", async () => {
  mount()
  assert.equal(state(), "")
  await submit()
  assert.equal(state(), "busy")
  assert.equal(heard(), "")
  await answer(true)
  assert.equal(state(), "saved")
  assert.equal(heard(), "Saved")
  mock.timers.tick(1999)
  assert.equal(state(), "saved")
  mock.timers.tick(1)
  assert.equal(state(), "")
  assert.equal(heard(), "")
})

test("what is not saved gives the text back at once, without a word", async () => {
  mount()
  await submit()
  await answer(false)
  assert.equal(state(), "")
  assert.equal(heard(), "")
})

test("a second save answers again, with the same `saved`", async () => {
  mount()
  for (const _ of [1, 2]) {
    await submit()
    await answer(true)
    assert.equal(heard(), "Saved")
    mock.timers.tick(2000)
  }
})

test("a `saved` that changes without a press says nothing", async () => {
  mount()
  button().dataset.saved = "true"
  form().classList.add("phx-change-loading")
  await settle()
  form().classList.remove("phx-change-loading")
  await settle()
  ctx.hook.updated()
  assert.equal(state(), "")
})

// A browser turns Enter and Space on a button into a click, when nothing holds the key back.
function key(name) {
  const send = (type) => button().dispatchEvent(new ctx.window.KeyboardEvent(type, { key: name, bubbles: true, cancelable: true }))
  if (send("keydown") && send("keyup")) button().click()
}

test("while it waits it keeps the focus, and Enter, Space or a press do nothing", async () => {
  mount()
  let sent = 0
  form().addEventListener("submit", (e) => { sent++; e.preventDefault() })
  button().focus()
  key("Enter")
  assert.equal(sent, 1)
  button().blur() // LiveView does this too
  await submitting()
  assert.equal(button().disabled, false)
  assert.equal(ctx.document.activeElement, button())
  for (const press of [() => key("Enter"), () => key(" "), () => button().click()]) press()
  assert.equal(sent, 1)
  await answer(true)
  key(" ")
  assert.equal(sent, 2)
})

test("another button of the form gets no answer here", async () => {
  mount((button) => `<form><input name="q">${button}<button id="other"></button></form>`)
  await submit(ctx.document.getElementById("other"))
  assert.equal(state(), "")
  await answer(true)
  assert.equal(state(), "")
  assert.equal(heard(), "")
  await submit(null) // form.requestSubmit() from a script
  await answer(true)
  assert.equal(state(), "saved")
})

test("a patch does not end the answer", async () => {
  mount()
  await submit()
  delete button().dataset.state
  ctx.hook.updated()
  assert.equal(state(), "busy")
  await answer(true)
  delete button().dataset.state
  ctx.hook.updated()
  assert.equal(state(), "saved")
})

test("writing on brings the text back", async () => {
  mount()
  await submit()
  await answer(true)
  ctx.document.querySelector("input").dispatchEvent(new ctx.window.Event("input", { bubbles: true }))
  assert.equal(state(), "")
})

test("a lost connection is not an answer, whatever was saved before", async () => {
  mount()
  button().dataset.saved = "true"
  await submit()
  ctx.hook.disconnected()
  await answer(true)
  assert.equal(state(), "")
  await submit()
  await answer(true)
  assert.equal(state(), "saved")
})

test("a button with phx-click, outside a form", async () => {
  mount((button) => `<div>${button}</div>`)
  button().classList.add("phx-click-loading")
  await settle()
  assert.equal(state(), "busy")
  button().dataset.saved = "true"
  button().classList.remove("phx-click-loading")
  await settle()
  assert.equal(state(), "saved")
})

test("nothing is left after it goes", async () => {
  mount()
  await submit()
  await answer(true)
  ctx.hook.destroyed()
  await submit()
  assert.equal(state(), "saved")
  mock.timers.tick(2000)
  assert.equal(state(), "saved")
})
