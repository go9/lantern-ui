import assert from "node:assert/strict"
import { afterEach, test } from "node:test"
import { mountHook, press } from "./helpers/dom.mjs"
import { LanternFileUpload } from "../../assets/js/hooks/file_upload.js"

let ctx, input, added
afterEach(() => ctx.unmount())

// jsdom has no DataTransfer, and does not let a file input take plain lists.
function mount() {
  ctx = mountHook(LanternFileUpload, `<div phx-hook="LanternFileUpload" phx-drop-target="up"><label><input type="file" id="up"></label>
    <ul><li><button data-retry="a.txt:3:7">Try again</button></li></ul></div>`)
  globalThis.Event = ctx.window.Event
  globalThis.File = ctx.window.File
  globalThis.DataTransfer = class {
    files = []
    items = { add: (file) => this.files.push(file) }
  }
  input = ctx.el.querySelector("input")
  added = []
  let files = []
  Object.defineProperty(input, "files", { get: () => files, set: (list) => (files = list) })
  input.addEventListener("input", () => added.push(files.map((f) => f.name).join()))
}
const file = (name) => new File(["abc"], name, { lastModified: 7 })
const send = (type, target, prop, data) => {
  const event = new ctx.window.Event(type, { bubbles: true, cancelable: true })
  target.dispatchEvent(Object.assign(event, { [prop]: data }))
  return event
}
const paste = (target, files, types = ["Files"]) => send("paste", target, "clipboardData", { files, types })

test("pasted files go in, pasted text stays text", () => {
  mount()
  assert.ok(paste(document.body, [file("a.txt")]).defaultPrevented)
  assert.deepEqual(added, ["a.txt"])

  const field = document.body.appendChild(document.createElement("textarea"))
  assert.ok(!paste(field, [file("sheet.png")], ["text/plain", "Files"]).defaultPrevented)
  assert.ok(!paste(field, [], ["text/plain"]).defaultPrevented)
  input.disabled = true
  assert.ok(!paste(document.body, [file("b.txt")]).defaultPrevented)
  assert.deepEqual(added, ["a.txt"])
  field.remove()
})

test("a dropped file can be tried again, as a new file, after its row went away", () => {
  mount()
  const first = file("a.txt")
  send("drop", ctx.el.querySelector("label"), "dataTransfer", { files: [first] })
  ctx.el.querySelector("button").click()
  ctx.hook.updated()
  assert.deepEqual(added, [])
  ctx.el.querySelector("li").remove()
  ctx.hook.updated()
  assert.deepEqual(added, ["a.txt"])
  assert.notEqual(input.files[0], first)
  assert.equal(input.files[0].lastModified, 7)
})

test("the focus goes to the area when a row goes away", () => {
  mount()
  const button = ctx.el.querySelector("button")
  button.focus()
  button.click()
  button.closest("li").remove()
  ctx.hook.updated()
  assert.equal(document.activeElement, input)
})

test("Enter on “Try again” and on the area's own input", () => {
  mount()
  const picked = []
  input.addEventListener("click", () => picked.push("dialog"))
  press(input, "Enter")
  press(input, " ")
  assert.deepEqual(picked, ["dialog", "dialog"])

  send("drop", ctx.el.querySelector("label"), "dataTransfer", { files: [file("a.txt")] })
  press(ctx.el.querySelector("button"), "Enter")
  ctx.el.querySelector("li").remove()
  ctx.hook.updated()
  assert.deepEqual(added, ["a.txt"])
})

test("a picture pasted in a text field of another form is not uploaded", () => {
  mount()
  const form = document.body.appendChild(document.createElement("form"))
  const other = document.body.appendChild(document.createElement("textarea"))
  form.innerHTML = "<textarea></textarea>"
  form.append(ctx.el)
  assert.ok(!paste(other, [file("shot.png")]).defaultPrevented)
  assert.deepEqual(added, [])
  assert.ok(paste(form.firstChild, [file("shot.png")]).defaultPrevented)
  assert.deepEqual(added, ["shot.png"])
})
