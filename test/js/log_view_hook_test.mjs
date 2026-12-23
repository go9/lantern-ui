// log_view/1 and timeline/1 under the real LiveView client.
import assert from "node:assert/strict"
import { afterEach, beforeEach, test } from "node:test"

import { live } from "./helpers/live.mjs"

const { LanternLogView } = await import(new URL("../../priv/static/lantern_ui_hooks.js", import.meta.url))
const OWNED = `phx-mounted='[["ignore_attrs",{"attrs":["open"]}]]'`

let page, lines, follow, sizes, copied

const line = ({ id, text, severity = "neutral" }) =>
  `<li id="${id}" class="lui-log-line" data-severity="${severity}"><details class="lui-log-line-details" ${OWNED}>
     <summary class="lui-log-line-row"><time>12:00</time><span class="lui-log-line-body">${text}</span><span class="lui-log-line-body" data-markup>
       <b>a</b>
       link
     </span></summary>
     <div class="lui-log-line-detail"><pre>trace of ${text}</pre></div>
   </details></li>`

const open = async () => {
  page = await live({
    hooks: { LanternLogView },
    render: () => [[
      `<div id="log" phx-hook="LanternLogView" ${follow ? "data-follow" : ""}>
        <button data-part="copy"><span role="status" data-copied="Copied" data-refused="Could not copy">Copy</span></button>
        <ol data-part="lines">`,
      lines.map(line).join(""),
      "</ol></div>",
    ]],
  })
  // jsdom has no layout: 100 pixels show, and every line is 40 high.
  const view = page.document.querySelector("#log")
  view.height = 100
  Object.defineProperty(view, "clientHeight", { get: () => view.height })
  Object.defineProperty(view, "scrollHeight", { get: () => (view.height ? 40 * view.querySelectorAll("li").length : 0) })
  await page.settle()
  sizes()
  return view
}

beforeEach(() => {
  follow = true
  lines = ["one", "two", "three", "four"].map((text) => ({ id: text, text }))
  globalThis.ResizeObserver = class {
    constructor(callback) { sizes = callback }
    observe() {}
    disconnect() { sizes = () => {} }
  }
  copied = null
  const clipboard = { writeText: async (text) => { copied = text } }
  Object.defineProperty(globalThis, "navigator", { value: { clipboard }, configurable: true })
})

afterEach(async () => {
  await page?.close()
  delete globalThis.ResizeObserver
})

const add = (text) => {
  lines = [...lines, { id: text, text }]
  return page.patch()
}

test("what people opened stays open, at the same line, whatever the server changes", async () => {
  await open()
  const details = () => page.document.querySelector("#two details")
  details().open = true
  await add("five")
  assert.equal(details().open, true)
  lines = [{ id: "zero", text: "zero" }, ...lines]
  await page.patch()
  assert.equal(details().open, true)
  lines = lines.map((entry) => ({ ...entry, severity: "error" }))
  await page.patch()
  assert.equal(details().open, true)
  assert.equal(page.document.querySelectorAll("details[open]").length, 1)

  details().open = false
  await add("six")
  assert.equal(details().open, false)
})

test("follow starts at the last line and stays with new ones", async () => {
  const view = await open()
  assert.equal(view.scrollTop, 160)
  view.scrollTop = 60
  await add("five")
  assert.equal(view.scrollTop, 200)
})

test("follow leaves people who scrolled up where they are", async () => {
  const view = await open()
  view.scrollTop = 10
  await add("five")
  assert.equal(view.scrollTop, 10)
  view.height = 90
  sizes()
  assert.equal(view.scrollTop, 10)
})

test("a view that shows later, or gets another height, is at its last line", async () => {
  const view = await open()
  view.height = 0
  sizes()
  view.scrollTop = 0
  view.height = 100
  sizes()
  assert.equal(view.scrollTop, 160)
  view.scrollTop = 60
  view.height = 50
  sizes()
  assert.equal(view.scrollTop, 160)
})

test("without follow nothing scrolls", async () => {
  follow = false
  const view = await open()
  view.scrollTop = 60
  await add("five")
  assert.equal(view.scrollTop, 60)
})

test("copy takes every line with its details, and says so", async () => {
  lines = lines.slice(0, 2)
  await open()
  const button = page.document.querySelector("[data-part=copy]")
  button.click()
  await page.settle()
  assert.equal(copied, "12:00 one a link\ntrace of one\n12:00 two a link\ntrace of two")
  assert.equal(button.textContent, "Copied")
})

test("a browser that refuses the clipboard gets the lines selected instead", async () => {
  Object.defineProperty(globalThis, "navigator", { value: {}, configurable: true })
  await open()
  let selected
  globalThis.getSelection = () => ({ selectAllChildren: (element) => { selected = element } })
  const button = page.document.querySelector("[data-part=copy]")
  button.click()
  await page.settle()
  assert.equal(selected.dataset.part, "lines")
  assert.equal(button.textContent, "Could not copy")
})

test("a lost connection raises nothing", async () => {
  await open()
  const error = console.error
  const errors = []
  console.error = (...args) => errors.push(args)
  await assert.doesNotReject(page.drop())
  console.error = error
  assert.deepEqual(errors.filter(([first]) => first instanceof Error), [])
})

test("turning follow on goes to the end", async () => {
  follow = false
  page = await live({
    hooks: { LanternLogView },
    render: () => [["<div>", `<div id="log" phx-hook="LanternLogView" ${follow ? "data-follow" : ""}><ol data-part="lines"></ol></div>`, "</div>"]],
  })
  const view = page.document.querySelector("#log")
  Object.defineProperty(view, "clientHeight", { value: 100 })
  Object.defineProperty(view, "scrollHeight", { value: 400 })
  await page.settle()
  sizes()
  assert.equal(view.scrollTop, 0)
  follow = true
  await page.patch()
  assert.equal(view.scrollTop, 400)
})
