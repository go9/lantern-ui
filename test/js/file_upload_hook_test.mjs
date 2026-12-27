import assert from "node:assert/strict"
import { afterEach, test } from "node:test"
import { mountHook, press } from "./helpers/dom.mjs"
import { LanternFileUpload, put } from "../../assets/js/hooks/file_upload.js"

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

test("LanternPut sends the file to the signed address, and says when it failed or was cancelled", () => {
  mount()
  const sent = []
  globalThis.XMLHttpRequest = class {
    upload = {}
    headers = {}
    constructor() { sent.push(this) }
    open(...to) { this.to = to }
    setRequestHeader(name, value) { this.headers[name] = value }
    send(file) { this.file = file }
    abort() { this.aborted = true }
  }
  globalThis.location = ctx.window.location
  const said = []
  const { error } = console
  console.error = (text) => said.push(text)

  const log = []
  let cancelled = false
  const entry = {
    file: file("a.txt"),
    meta: { url: "https://files.example.com/a?signed", headers: { "content-type": "text/plain" } },
    progress: (n) => log.push(n),
    error: (reason) => log.push(reason),
    isCancelled: () => cancelled,
  }
  let gone
  put([entry], (callback) => (gone = callback))
  const [request] = sent
  assert.deepEqual(request.to, ["PUT", entry.meta.url])
  assert.deepEqual(request.headers, entry.meta.headers)
  assert.equal(request.file, entry.file)

  request.upload.onprogress({ loaded: 1, total: 2 })
  request.upload.onprogress({ loaded: 2, total: 2 })
  request.status = 200
  request.onload()
  request.status = 403
  request.onload()
  request.onerror()
  assert.deepEqual(log, [50, 99, 100, "refused", "blocked"])
  assert.match(said[0], /a\.txt with status 403/)
  assert.match(said[1], /files\.example\.com.*CORS/)

  cancelled = true
  request.upload.onprogress({ loaded: 1, total: 2 })
  assert.ok(request.aborted)
  request.aborted = false
  gone()
  assert.ok(request.aborted)
  console.error = error
  delete globalThis.XMLHttpRequest
  delete globalThis.location
})

test("a file in a row of a table can be tried again, and the focus stays in the area", () => {
  mount()
  input.hidden = true
  ctx.el.tabIndex = -1
  ctx.el.querySelector("ul").outerHTML = `<table><tr class="lui-tr-upload"><td><button data-retry="a.txt:3:7">Try again</button></td></tr></table>`
  send("drop", ctx.el.querySelector("label"), "dataTransfer", { files: [file("a.txt")] })
  const button = ctx.el.querySelector("button")
  button.focus()
  button.click()
  ctx.el.querySelector("tr").remove()
  ctx.hook.updated()
  assert.deepEqual(added, ["a.txt"])
  assert.equal(document.activeElement, ctx.el)
})

test("the focus also stays when the file of the focused button is there", () => {
  mount()
  ctx.el.querySelector("button").focus()
  ctx.hook.beforeUpdate()
  ctx.el.querySelector("li").remove()
  ctx.hook.updated()
  assert.equal(document.activeElement, input)
  assert.deepEqual(added, [])
})
