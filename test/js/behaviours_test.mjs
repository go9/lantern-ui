import assert from "node:assert/strict"
import test from "node:test"
import { JSDOM } from "jsdom"

import { hooks, keydown, patchLayoutGaps, sleep } from "./helpers/dom.mjs"

const { installBehaviours } = hooks

function withDoc(html) {
  const dom = new JSDOM(`<!doctype html><html><body>${html}</body></html>`, {
    pretendToBeVisual: true,
    url: "https://lantern.test/",
  })
  patchLayoutGaps(dom.window)
  const previous = { document: globalThis.document, window: globalThis.window }
  globalThis.document = dom.window.document
  globalThis.window = dom.window
  installBehaviours(dom.window.document)
  return {
    window: dom.window,
    document: dom.window.document,
    unmount() {
      globalThis.document = previous.document
      globalThis.window = previous.window
      dom.window.close()
    },
  }
}

test("list nav: j/k, arrows, Home/End, Enter clicks the row link", async () => {
  const ctx = withDoc(`
    <ul data-lantern-list-nav>
      <li data-lantern-list-item><a href="#one">One</a></li>
      <li data-lantern-list-item><a href="#two">Two</a></li>
      <li data-lantern-list-item><a href="#three">Three</a></li>
    </ul>
  `)
  try {
    const items = [...ctx.document.querySelectorAll("[data-lantern-list-item]")]
    assert.equal(items[0].tabIndex, 0)
    assert.equal(items[1].tabIndex, -1)
    items[0].focus()

    keydown(items[0], "j")
    assert.equal(ctx.document.activeElement, items[1])
    keydown(items[1], "ArrowDown")
    assert.equal(ctx.document.activeElement, items[2])
    keydown(items[2], "k")
    assert.equal(ctx.document.activeElement, items[1])
    keydown(items[1], "Home")
    assert.equal(ctx.document.activeElement, items[0])
    keydown(items[0], "End")
    assert.equal(ctx.document.activeElement, items[2])

    let clicked = null
    items[2].querySelector("a").addEventListener("click", (e) => {
      e.preventDefault()
      clicked = e.currentTarget.getAttribute("href")
    })
    keydown(items[2], "Enter")
    assert.equal(clicked, "#three")
  } finally {
    ctx.unmount()
  }
})

test("list nav: the row that people are on stays the tab stop when the server draws it again", () => {
  const ctx = withDoc(`
    <ul data-lantern-list-nav>
      <li data-lantern-list-item tabindex="-1">One</li>
      <li data-lantern-list-item tabindex="-1">Two</li>
    </ul>
  `)
  try {
    const items = [...ctx.document.querySelectorAll("[data-lantern-list-item]")]
    items[0].focus()
    keydown(items[0], "j")
    items[1].setAttribute("tabindex", "-1") // what a patch does
    ctx.window.dispatchEvent(new ctx.window.Event("phx:page-loading-stop"))
    assert.deepEqual(items.map((item) => item.tabIndex), [-1, 0])
  } finally {
    ctx.unmount()
  }
})

test("list nav: from anywhere on the page with data-lantern-list-nav=page", () => {
  const ctx = withDoc(`
    <button id="out">Out</button><input id="field">
    <ul data-lantern-list-nav="page">
      <li data-lantern-list-item><a href="#one">One</a><button>Star</button></li>
      <li data-lantern-list-item><a href="#two">Two</a></li>
    </ul>`)
  try {
    const [out, field] = ["out", "field"].map((id) => ctx.document.getElementById(id))
    const items = [...ctx.document.querySelectorAll("[data-lantern-list-item]")]
    const active = () => ctx.document.activeElement
    out.focus()
    keydown(out, "ArrowDown")
    assert.equal(active(), out) // arrows belong to what has focus
    keydown(out, "j")
    assert.equal(active(), items[0])
    keydown(items[0], "j")
    out.focus()
    keydown(out, "k")
    assert.equal(active(), items[1])
    field.focus()
    keydown(field, "j")
    assert.equal(active(), field)

    let opened = false
    items[0].querySelector("a").addEventListener("click", () => (opened = true))
    keydown(items[0].querySelector("button"), "Enter")
    assert.equal(opened, false)
  } finally {
    ctx.unmount()
  }
})

test("persist: details open state round-trips through localStorage", async () => {
  const ctx = withDoc(`<div id="host"></div>`)
  try {
    ctx.document.getElementById("host").innerHTML =
      `<details data-lantern-persist="demo:box"><summary>Box</summary><p>Hi</p></details>`
    await sleep(10)
    const details = ctx.document.querySelector("details")
    assert.equal(details.open, false)
    details.querySelector("summary").click()
    assert.equal(ctx.window.localStorage.getItem("lantern:persist:demo:box"), "open")

    // LiveView joins and strips `open`, which is not what the reader did.
    details.open = false
    details.dispatchEvent(new ctx.window.Event("toggle"))
    assert.equal(ctx.window.localStorage.getItem("lantern:persist:demo:box"), "open")
    ctx.window.dispatchEvent(new ctx.window.Event("phx:page-loading-stop"))
    assert.equal(details.open, true)

    details.remove()
    ctx.document.getElementById("host").innerHTML =
      `<details data-lantern-persist="demo:box"><summary>Box</summary><p>Hi</p></details>`
    await sleep(10)
    assert.equal(ctx.document.querySelector("details").open, true)
  } finally {
    ctx.unmount()
  }
})

test("persist: toggle button writes closed and restore survives a storage throw", async () => {
  const ctx = withDoc(`
    <div data-lantern-persist="demo:side" data-open="true">
      <button type="button" data-lantern-persist-toggle aria-expanded="true">Toggle</button>
      <div data-lantern-persist-panel>Panel</div>
    </div>
  `)
  try {
    const root = ctx.document.querySelector("[data-lantern-persist]")
    const toggle = ctx.document.querySelector("[data-lantern-persist-toggle]")
    const panel = ctx.document.querySelector("[data-lantern-persist-panel]")
    assert.equal(root.dataset.open, "true")
    toggle.click()
    assert.equal(root.dataset.open, "false")
    assert.equal(toggle.getAttribute("aria-expanded"), "false")
    assert.equal(panel.hidden, true)
    assert.equal(ctx.window.localStorage.getItem("lantern:persist:demo:side"), "closed")

    ctx.window.localStorage.setItem = () => {
      throw new Error("quota")
    }
    toggle.click()
    assert.equal(root.dataset.open, "true")
  } finally {
    ctx.unmount()
  }
})

test("j/k in an input inside the list do not move focus", () => {
  const ctx = withDoc(`
    <div data-lantern-list-nav>
      <div data-lantern-list-item><input value="x" /></div>
      <div data-lantern-list-item>Other</div>
    </div>
  `)
  try {
    const items = [...ctx.document.querySelectorAll("[data-lantern-list-item]")]
    const input = items[0].querySelector("input")
    input.focus()
    keydown(input, "j")
    assert.equal(ctx.document.activeElement, input)
  } finally {
    ctx.unmount()
  }
})

test("split bundle shares floating-ui in one chunk, on demand, and keeps the public import surface", async () => {
  const { readFile, readdir } = await import("node:fs/promises")
  const bundle = await readFile(new URL("../../priv/static/lantern_ui_hooks.js", import.meta.url), "utf8")
  const zagEntries = ["select", "tooltip", "popover", "dialog", "sheet", "menu", "accordion", "tabs"]
  const zagSources = await Promise.all(
    zagEntries.map((name) =>
      readFile(new URL(`../../priv/static/zag/${name}.js`, import.meta.url), "utf8")
    )
  )
  const source = await readFile(new URL("../../assets/js/floating.js", import.meta.url), "utf8")
  const chunks = await readdir(new URL("../../priv/static/chunks/", import.meta.url))

  // Source still reaches floating-ui through the npm package…
  assert.match(source, /from "@floating-ui\/dom"/)
  // …but no committed entry inlines it: all import the shared chunk(s).
  assert.doesNotMatch(bundle, /from "@floating-ui\/dom"/)
  for (const zag of zagSources) {
    assert.doesNotMatch(zag, /from "@floating-ui\/dom"/)
    assert.match(zag, /from\s*"\.\.\/chunks\/[^"]+"/)
  }
  assert.match(bundle, /from\s*"\.\/chunks\/[^"]+"/)
  // Exactly one chunk carries floating-ui, however many code-split chunks the
  // Zag entries share.
  const shared = []
  for (const chunk of chunks) {
    const text = await readFile(new URL(`../../priv/static/chunks/${chunk}`, import.meta.url), "utf8")
    if (/getClippingRect|computePosition/.test(text)) shared.push(chunk)
  }
  assert.equal(shared.length, 1)
  assert.ok(!bundle.includes(shared[0]), "the first load has no floating-ui")
  // Every Zag entry stays dynamically imported (on demand, never in main).
  for (const name of zagEntries) {
    assert.match(bundle, new RegExp(`import\\("\\./zag/${name}\\.js"\\)`))
  }
  assert.doesNotMatch(bundle, /(?<!\.)LanternZagSelect|@zag-js\/select/) // reading it off the lazy chunk is fine
  // Public surface unchanged.
  assert.match(bundle, /export\s*\{[^}]*\bHooks\b/)
  assert.match(bundle, /export\s*\{[^}]*installBehaviours/)
})

test("a draft comes back after a reload, and clear_field forgets it", () => {
  const html = `<form><textarea id="reply" data-lantern-draft="r-1"></textarea></form>`
  const first = withDoc(html)
  const typed = first.document.getElementById("reply")
  typed.value = "Half a"
  typed.dispatchEvent(new first.window.Event("input", { bubbles: true }))
  const kept = first.window.localStorage.getItem("lantern:persist:draft:r-1")
  assert.equal(kept, "Half a")
  // The same page again: only what is kept in the browser is there.
  typed.form.innerHTML = typed.outerHTML
  const field = first.document.getElementById("reply")
  let heard = 0
  field.addEventListener("input", () => heard++)
  first.window.dispatchEvent(new first.window.Event("phx:page-loading-stop"))
  assert.equal(field.value, "Half a")
  assert.equal(heard, 1)
  first.window.dispatchEvent(new first.window.CustomEvent("phx:lantern:clear-field", { detail: { id: "reply" } }))
  assert.equal(field.value, "")
  first.window.dispatchEvent(new first.window.Event("phx:page-loading-stop"))
  assert.equal(field.value, "")
  first.unmount()
})

test("reset_field puts a refused choice back to what the page says", () => {
  const ctx = withDoc(`<input type="checkbox" id="on" checked><input id="name" value="Old">
    <select id="role"><option>A</option><option selected>B</option></select>`)
  const [on, name, role] = ["on", "name", "role"].map((id) => ctx.document.getElementById(id))
  on.checked = false
  name.value = "New"
  role.value = "A"
  for (const id of ["on", "name", "role", "gone"]) {
    ctx.window.dispatchEvent(new ctx.window.CustomEvent("phx:lantern:reset-field", { detail: { id } }))
  }
  assert.deepEqual([on.checked, name.value, role.value], [true, "Old", "B"])
  ctx.unmount()
})

test("the select of a settings page presses the link of the same place", () => {
  const ctx = withDoc(`<div class="lui-settings-page"><nav><a class="lui-settings-nav-item">A</a><a class="lui-settings-nav-item">B</a></nav>
    <select data-lantern-settings-nav><option>A</option><optgroup label="G"><option>B</option></optgroup></select></div>`)
  const pressed = []
  ctx.document.querySelectorAll("a").forEach((a) => a.addEventListener("click", () => pressed.push(a.textContent)))
  const select = ctx.document.querySelector("select")
  select.selectedIndex = 1
  select.dispatchEvent(new ctx.window.Event("change", { bubbles: true }))
  assert.deepEqual(pressed, ["B"])
  ctx.unmount()
})

// The browser half, with real locks, is `late` in test/qa/patch.mjs.
test("what comes into the page runs its ignore_attrs again, and nothing else", async () => {
  const ctx = withDoc(`<main></main>`)
  const ran = []
  globalThis.liveSocket = { execJS: (el, js) => ran.push([el.id, JSON.parse(js)]) }
  try {
    const ignore = ["ignore_attrs", { attrs: ["open"] }]
    const add = (id, commands) => `<details id="${id}" phx-mounted='${JSON.stringify(commands)}'></details>`
    ctx.document.querySelector("main").innerHTML =
      `<section>${add("a", [ignore])}${add("b", [["show", {}], ignore])}${add("c", [["show", {}]])}</section>`
    await sleep()
    assert.deepEqual(ran, [["a", [ignore]], ["b", [ignore]]])

    delete globalThis.liveSocket // an app may keep it to itself
    ctx.document.querySelector("main").innerHTML = add("d", [ignore])
    await sleep()
    assert.equal(ran.length, 2)
  } finally {
    delete globalThis.liveSocket
    ctx.unmount()
  }
})

test("clear_draft forgets the draft and leaves the text", () => {
  const ctx = withDoc(`<textarea id="text" data-lantern-draft="t-1">Old</textarea>`)
  const field = ctx.document.getElementById("text")
  field.value = "New"
  field.dispatchEvent(new ctx.window.Event("input", { bubbles: true }))
  ctx.window.dispatchEvent(new ctx.window.CustomEvent("phx:lantern:clear-draft", { detail: { id: "text" } }))
  assert.equal(field.value, "New")
  // Nothing comes back over what the server says later.
  field.value = field.defaultValue
  ctx.window.dispatchEvent(new ctx.window.Event("phx:page-loading-stop"))
  assert.equal(field.value, "Old")
  ctx.unmount()
})

test("a row of a list is one tab stop, not two", () => {
  const ctx = withDoc(`<table data-lantern-list-nav>
    <tr data-lantern-list-item><td><a class="lui-row-link" href="#a"></a><a id="own" href="#b">Own</a></td></tr></table>`)
  assert.equal(ctx.document.querySelector("tr").tabIndex, 0)
  assert.equal(ctx.document.querySelector(".lui-row-link").tabIndex, -1)
  assert.equal(ctx.document.getElementById("own").tabIndex, 0)
  ctx.unmount()
})
