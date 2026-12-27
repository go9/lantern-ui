// Behaviour of the select (`assets/js/zag/select.js`) against jsdom fixtures shaped like the HEEx
// of `select/1`. The committed bundle loads this module with a dynamic import, which the shared
// `helpers/dom.mjs` harness cannot resolve, so the source is imported here.

import assert from "node:assert/strict"
import { afterEach, describe, test } from "node:test"
import { JSDOM } from "jsdom"

const { LanternZagSelect } = await import("../../assets/js/zag/select.js")

const mounts = []
afterEach(() => {
  mounts.splice(0).reverse().forEach((m) => m.unmount()) // each puts back the globals it found
})

const OPTIONS = [["Active", "active"], ["Archived", "archived"]]

/** `options` are `[label, value, keywords, disabled]`. `root` holds extra attributes of the hook root. */
function fixture({ options = OPTIONS, value = ["active"], root = "", trigger = "", multiple = false, search = false, clearable = false } = {}) {
  const chosen = (v) => value.includes(v)
  const text = options.find(([, v]) => chosen(v))?.[0]
  const items = options
    .map(([label, v, keywords, off]) => `<div id="select:status-select:option:${v}" class="lui-select-option" role="option"
      data-scope="select" data-part="item" data-value="${v}" ${keywords ? `data-keywords="${keywords}"` : ""} ${off ? "data-off" : ""}
      aria-selected="${chosen(v)}">${label}</div>`)
    .join("")
  return `
  <div id="status-select" class="lui-select" data-zag data-value='${JSON.stringify(value)}' data-trigger-id="status"
    ${multiple ? "data-multiple" : ""} ${root}>
    <div data-scope="select" data-part="root">
      <select class="lui-sr-only" data-scope="select" data-part="hidden-select" aria-hidden="true" tabindex="-1"
        name="status${multiple ? '[]" multiple' : '"'}>
        ${multiple ? "" : '<option value=""></option>'}
        ${options.map(([label, v]) => `<option value="${v}" ${chosen(v) ? "selected" : ""}>${label}</option>`).join("")}
      </select>
      <button type="button" id="status" data-scope="select" data-part="trigger" ${trigger}
        aria-haspopup="${search ? "dialog" : "listbox"}" aria-expanded="false">
        <span class="lui-select-value" data-placeholder="Select…" ${text ? "" : "data-empty"}>${text ?? "Select…"}</span>
      </button>
      ${clearable ? `<button type="button" data-scope="select" data-part="clear-trigger" tabindex="-1" ${text ? "" : "hidden"}></button>` : ""}
      <div data-scope="select" data-part="positioner" popover="manual">
        <div data-scope="select" data-part="content" role="${search ? "dialog" : "listbox"}" aria-label="Status" hidden tabindex="-1">
          ${search ? '<div><input type="text" data-part="search-input" role="combobox"></div>' : ""}
          <div id="status-select-list" ${search ? 'role="listbox"' : ""}>${items}</div>
          ${search ? '<p class="lui-select-noresults" role="status" hidden>No results</p>' : ""}
        </div>
      </div>
    </div>
  </div>`
}

function mount(html) {
  const dom = new JSDOM(`<!doctype html><html><body>${html}</body></html>`, {
    pretendToBeVisual: true,
    url: "https://lantern.test/",
  })
  const { window } = dom
  const previous = {}
  for (const key of [
    "document",
    "window",
    "Element",
    "HTMLElement",
    "Node",
    "Event",
    "CustomEvent",
    "KeyboardEvent",
    "CSS",
    "getComputedStyle",
  ]) {
    previous[key] = globalThis[key]
    if (window[key] !== undefined) globalThis[key] = window[key]
  }
  globalThis.requestAnimationFrame = window.requestAnimationFrame.bind(window)
  globalThis.cancelAnimationFrame = window.cancelAnimationFrame.bind(window)
  globalThis.MutationObserver = window.MutationObserver
  // jsdom implements neither; Zag calls both during open/select.
  window.HTMLElement.prototype.scrollIntoView = function scrollIntoView() {}
  window.Element.prototype.scrollTo = function scrollTo() {}
  // Zag focuses the first tab stop that has a size, and jsdom has no sizes.
  window.Element.prototype.getClientRects = () => [{}]
  if (globalThis.ResizeObserver === undefined) {
    globalThis.ResizeObserver = class {
      observe() {}
      unobserve() {}
      disconnect() {}
    }
  }

  const el = window.document.getElementById("status-select")
  const pushEvent = []
  const serverEvents = new Map()
  const clientEvents = []
  el.addEventListener("select-picked", (e) => clientEvents.push(e))

  const hook = Object.create(LanternZagSelect)
  Object.assign(hook, {
    el,
    pushEvent: (event, payload) => pushEvent.push({ event, payload }),
    handleEvent: (event, callback) => serverEvents.set(event, callback),
  })
  hook.mounted()

  const context = {
    hook,
    window,
    document: window.document,
    el,
    pushEvent,
    clientEvents,
    component: () => el.__lanternSelect,
    serverPush: (event, payload) => serverEvents.get(event)?.(payload),
    /** Simulate a LiveView patch touching root attrs, then run the callback. */
    patch(patchFn) {
      hook.beforeUpdate()
      patchFn(el)
      hook.updated()
    },
    unmount() {
      hook.destroyed?.()
      for (const key of Object.keys(previous)) globalThis[key] = previous[key]
      delete globalThis.requestAnimationFrame
      delete globalThis.cancelAnimationFrame
      delete globalThis.MutationObserver
      window.close()
    },
  }
  mounts.push(context)
  return context
}

const sleep = (ms = 20) => new Promise((resolve) => setTimeout(resolve, ms))
const part = (el, name) => el.querySelector(`[data-part="${name}"]`)
const option = (el, value) => el.querySelector(`[data-part="item"][data-value="${value}"]`)
const text = (el) => part(el, "trigger").textContent.trim()
const isOpen = (el) => !part(el, "content").hidden
const chosen = (el) => el.__lanternSelect.api.value
const marked = (el) => [...el.querySelectorAll("[data-highlighted]:not([hidden])")].map((o) => o.dataset.value)

async function start(options, wrap = (html) => html) {
  const ctx = mount(wrap(fixture(options)))
  await sleep()
  return ctx
}

async function open(el) {
  part(el, "trigger").click()
  await sleep()
  assert.ok(isOpen(el))
}

async function pick(el, value) {
  if (!isOpen(el)) await open(el)
  option(el, value).click()
  await sleep()
}

/** A key is its name, or an object with more about the event. Tells whether the browser may act on it. */
async function press(ctx, target, ...keys) {
  let allowed
  for (const key of keys) {
    const init = typeof key === "string" ? { key } : key
    allowed = target.dispatchEvent(new ctx.window.KeyboardEvent("keydown", { bubbles: true, cancelable: true, ...init }))
    await sleep()
  }
  return allowed
}

/** Records what the form would send, at each change. */
function record({ document, window }, name = "status") {
  const form = document.querySelector("form")
  const sent = () => new window.FormData(form).getAll(name)
  const changes = []
  form.addEventListener("change", () => changes.push(sent()))
  return { changes, sent }
}

const inForm = (html) => `<form>${html}</form>`

describe("choosing", () => {
  test("a click sets the button text, the form value and the marked option, and closes", async () => {
    const { el } = await start()
    await pick(el, "archived")

    assert.deepEqual(chosen(el), ["archived"])
    assert.equal(text(el), "Archived")
    assert.equal(part(el, "hidden-select").value, "archived")
    assert.equal(option(el, "archived").getAttribute("aria-selected"), "true")
    assert.equal(option(el, "active").getAttribute("aria-selected"), "false")
    assert.equal(isOpen(el), false)
  })

  test("an option with an empty value can be chosen", async () => {
    const { el } = await start({ options: [["All", ""], ["Active", "active"]] })
    await pick(el, "")
    assert.equal(text(el), "All")
    assert.equal(part(el, "hidden-select").value, "")
    assert.equal(part(el, "trigger").querySelector("[data-empty]"), null)
  })

  test("a form gets one change with the new value, with and without a starting value", async () => {
    for (const value of [[], ["active"]]) {
      const ctx = await start({ value }, inForm)
      const { changes, sent } = record(ctx)
      await pick(ctx.el, "archived")
      assert.deepEqual(changes, [["archived"]])

      ctx.el.__lanternSelect.api.clearValue()
      await sleep()
      assert.deepEqual(sent(), [""])
      assert.equal(changes.length, 2)
      assert.equal(text(ctx.el), "Select…")
    }
  })

  // LiveView 1.1 throws on an event whose target has no form, such as the form itself.
  for (const [place, wrap] of [
    ["in it", (html) => `<form phx-change="x">${html}</form>`],
    ["outside of it", (html) => `<form id="f" phx-change="x"></form>${html.replaceAll(/name="status[^"]*"/g, '$& form="f"')}`],
  ])
    for (const multiple of [false, true])
      test(`a form with phx-change gets one event, from a ${multiple ? "multiple " : ""}select ${place}, with the new value`, async () => {
        const { el, window } = await start({ value: ["active"], multiple }, wrap)
        const name = multiple ? "status[]" : "status"
        const seen = []
        for (const type of ["input", "change"])
          window.addEventListener(type, ({ target }) => seen.push([type, target.name, target.form && new window.FormData(target.form).getAll(name)]))
        await pick(el, "archived")
        assert.deepEqual(seen, [["change", name, multiple ? ["active", "archived"] : ["archived"]]])
        el.__lanternSelect.api.clearValue()
        await sleep()
        assert.deepEqual(seen.slice(1), [["change", name, multiple ? [] : [""]]])
      })

  test("multiple keeps the list open, names the picks while they fit, and sends them", async () => {
    const ctx = await start({ value: [], multiple: true }, inForm)
    const { changes } = record(ctx, "status[]")
    await pick(ctx.el, "archived")
    assert.equal(text(ctx.el), "Archived")
    await pick(ctx.el, "active")

    assert.deepEqual(changes, [["archived"], ["active", "archived"]])
    assert.equal(text(ctx.el), "Active, Archived")
    assert.ok(isOpen(ctx.el))

    Object.defineProperty(ctx.el.querySelector(".lui-select-value"), "scrollWidth", { value: 300 })
    ctx.patch(() => {})
    assert.equal(text(ctx.el), "2 selected")
  })

  test("a press leaves the text on the button in place, or Safari sends no click", async () => {
    for (const value of [[], ["active"], ["active", "archived"]]) {
      const { el } = await start({ value, multiple: true })
      const label = el.querySelector(".lui-select-value")
      const [node] = label.childNodes
      el.__lanternSelect.render()
      assert.equal(label.childNodes.length, 1)
      assert.equal(label.firstChild, node)
    }
  })

  test("names are measured again when the select gets its size, as in a modal that opens", async (t) => {
    let resized
    const before = globalThis.ResizeObserver
    globalThis.ResizeObserver = class {
      constructor(callback) { resized = callback }
      observe() {}
      disconnect() {}
    }
    t.after(() => { globalThis.ResizeObserver = before })
    const ctx = await start({ value: ["active", "archived"], multiple: true })
    assert.equal(text(ctx.el), "Active, Archived")
    Object.defineProperty(ctx.el.querySelector(".lui-select-value"), "scrollWidth", { value: 300 })
    resized()
    assert.equal(text(ctx.el), "2 selected")
  })

  test("on_change tells the server, on_change_client the page", async () => {
    const ctx = await start({ root: 'data-on-change="picked" data-on-change-client="select-picked"' })
    await pick(ctx.el, "archived")
    const payload = { id: "status", value: ["archived"] }
    assert.deepEqual(ctx.pushEvent, [{ event: "picked", payload }])
    assert.deepEqual(ctx.clientEvents.map((e) => e.detail), [payload])
  })

  test("a disabled select does not open, until a patch enables it", async () => {
    const ctx = await start({ root: "data-disabled", trigger: "disabled" })
    part(ctx.el, "trigger").click()
    await press(ctx, part(ctx.el, "trigger"), "ArrowDown")
    assert.equal(isOpen(ctx.el), false)
    assert.ok(part(ctx.el, "trigger").disabled)

    ctx.patch((el) => el.removeAttribute("data-disabled"))
    await sleep()
    assert.equal(part(ctx.el, "trigger").disabled, false)
    await open(ctx.el)
  })
})

test("required keeps an empty select from being sent, until a patch lifts it", async () => {
  const ctx = await start({ value: [], root: "data-required" }, inForm)
  const form = ctx.document.querySelector("form")
  assert.equal(form.checkValidity(), false)
  assert.equal(part(ctx.el, "trigger").getAttribute("aria-required"), "true")
  await pick(ctx.el, "archived")
  assert.equal(form.checkValidity(), true)

  ctx.el.__lanternSelect.api.clearValue()
  await sleep()
  assert.equal(form.checkValidity(), false)
  ctx.patch((el) => el.removeAttribute("data-required"))
  await sleep()
  assert.equal(form.checkValidity(), true)
})

test("a reset of the form brings back the server's value, on screen too", async () => {
  const ctx = await start({ root: 'data-on-change="picked"' }, (html) => `${inForm(html)}<form id="other"></form>`)
  const { sent } = record(ctx)
  await pick(ctx.el, "archived")
  ctx.document.getElementById("other").reset()
  await sleep()
  assert.equal(text(ctx.el), "Archived")

  ctx.document.querySelector("form").reset()
  await sleep()
  assert.equal(text(ctx.el), "Active")
  assert.deepEqual(sent(), ["active"])
  assert.equal(ctx.pushEvent.length, 1, "only the pick")
})

describe("keyboard", () => {
  test("ArrowDown opens, arrows, Home and End move, Enter chooses", async () => {
    const ctx = await start({ options: [["A", "a"], ["B", "b"], ["C", "c"]], value: ["a"] })
    const { el } = ctx
    const content = part(el, "content")
    part(el, "trigger").focus()
    await press(ctx, part(el, "trigger"), "ArrowDown")
    assert.ok(isOpen(el))
    assert.equal(part(el, "trigger").getAttribute("aria-expanded"), "true")
    assert.deepEqual(marked(el), ["a"])

    await press(ctx, content, "End")
    assert.deepEqual(marked(el), ["c"])
    assert.equal(content.getAttribute("aria-activedescendant"), option(el, "c").id)
    await press(ctx, content, "Home", "ArrowDown", "Enter")
    assert.deepEqual(chosen(el), ["b"])
    assert.equal(isOpen(el), false)
  })

  test("Escape closes without a choice", async () => {
    const ctx = await start()
    await open(ctx.el)
    await press(ctx, part(ctx.el, "content"), "ArrowDown", "Escape")
    assert.equal(isOpen(ctx.el), false)
    assert.deepEqual(chosen(ctx.el), ["active"])
  })

  test("Tab chooses the marked option, closes, and goes on from the button", async () => {
    for (const search of [false, true]) {
      const ctx = await start({ search })
      const { el } = ctx
      const inside = part(el, search ? "search-input" : "content")
      part(el, "trigger").focus()
      await press(ctx, part(el, "trigger"), "Enter")
      for (let i = 0; i < 50 && ctx.document.activeElement !== inside; i++) await sleep()
      assert.ok(await press(ctx, inside, "ArrowDown", "Tab"), "the browser moves the focus")
      assert.deepEqual(chosen(el), ["archived"])
      assert.equal(isOpen(el), false)
      assert.equal(ctx.document.activeElement, part(el, "trigger"))

      // The browser moves on from there, and nothing brings the focus back.
      part(el, "trigger").blur()
      await sleep(50)
      assert.equal(ctx.document.activeElement, ctx.document.body)
    }
  })

  test("Tab leaves a multiple select as it is", async () => {
    const ctx = await start({ multiple: true })
    await open(ctx.el)
    await press(ctx, part(ctx.el, "content"), "End", "Tab")
    assert.deepEqual(chosen(ctx.el), ["active"])
    assert.equal(isOpen(ctx.el), false)
  })

  for (const key of ["Delete", "Backspace"]) {
    test(`${key} on the button clears a clearable select, and no other`, async () => {
      const ctx = await start({ clearable: true })
      await press(ctx, part(ctx.el, "trigger"), key)
      assert.deepEqual(chosen(ctx.el), [])

      const fixed = await start()
      await press(fixed, part(fixed.el, "trigger"), key)
      assert.deepEqual(chosen(fixed.el), ["active"])
    })
  }

  test("the clear button shows while there is something to clear", async () => {
    const { el } = await start({ value: [], clearable: true })
    const clear = part(el, "clear-trigger")
    assert.equal(clear.hidden, true)
    await pick(el, "archived")
    assert.equal(clear.hidden, false)
    clear.click()
    await sleep()
    assert.deepEqual(chosen(el), [])
    assert.equal(clear.hidden, true)
  })
})

describe("search", () => {
  const PLACES = [["Garage / Shelf 1", "1", "loc-1"], ["Garage / Shelf 120", "120", "loc-120"], ["Attic / Bin 12", "12", "loc-12\nbin-twelve"]]
  const places = async (extra) => {
    const ctx = await start({ options: PLACES, value: [], search: true, ...extra }, inForm)
    await open(ctx.el)
    return Object.assign(ctx, { search: part(ctx.el, "search-input") })
  }
  const visible = (el) => [...el.querySelectorAll('[data-part="item"]')].filter((o) => !o.hidden).map((o) => o.dataset.value)
  const type = async ({ search, window }, value) => {
    search.value = value
    search.dispatchEvent(new window.Event("input", { bubbles: true }))
    await sleep()
  }

  test("opens a dialog with the focus in the search box", async () => {
    const { el, search, document } = await places()
    assert.equal(part(el, "content").getAttribute("role"), "dialog")
    // The focus moves in an animation frame, which a busy machine can delay.
    for (let i = 0; i < 50 && document.activeElement !== search; i++) await sleep()
    assert.equal(document.activeElement, search)
  })

  test("filters by label and keyword, marks the best match, and Enter chooses it", async () => {
    const ctx = await places()
    await type(ctx, "GARAGE")
    assert.deepEqual(visible(ctx.el), ["1", "120"])
    assert.deepEqual(marked(ctx.el), ["1"])

    // A scanner types the whole code, which other codes start with.
    await type(ctx, "loc-12")
    assert.deepEqual(visible(ctx.el), ["120", "12"])
    assert.deepEqual(marked(ctx.el), ["12"])
    assert.equal(ctx.search.getAttribute("aria-activedescendant"), option(ctx.el, "12").id)

    await press(ctx, ctx.search, "Enter")
    assert.deepEqual(chosen(ctx.el), ["12"])
    assert.equal(ctx.search.value, "", "the next opening starts with every option")
    assert.deepEqual(visible(ctx.el), ["1", "120", "12"])
  })

  test("Enter that ends a composed word chooses nothing", async () => {
    const ctx = await places()
    await type(ctx, "garage")
    await press(ctx, ctx.search, { key: "Enter", isComposing: true }, { key: "Enter", keyCode: 229 })
    assert.deepEqual(chosen(ctx.el), [])
    assert.ok(isOpen(ctx.el))
  })

  test("says when nothing matches", async () => {
    const ctx = await places()
    const empty = ctx.el.querySelector(".lui-select-noresults")
    assert.equal(empty.hidden, true)
    await type(ctx, "cellar")
    assert.equal(empty.hidden, false)
    assert.deepEqual(marked(ctx.el), [])
  })

  test("typing is not a change of the form, and Space, Home and End stay in the box", async () => {
    const ctx = await places()
    const { changes } = record(ctx)
    await type(ctx, "garage")
    ctx.search.dispatchEvent(new ctx.window.Event("change", { bubbles: true }))
    await press(ctx, ctx.search, " ", "End")
    assert.deepEqual(changes, [])
    assert.deepEqual(chosen(ctx.el), [])
    assert.deepEqual(marked(ctx.el), ["1"])
  })

  test("a patch while searching keeps the text and the filter", async () => {
    const ctx = await places()
    await type(ctx, "bin")
    ctx.patch((el) => el.querySelectorAll('[data-part="item"]').forEach((o) => { o.hidden = false }))
    await sleep()
    assert.ok(isOpen(ctx.el))
    assert.equal(ctx.search.value, "bin")
    assert.deepEqual(visible(ctx.el), ["12"])
  })
})

describe("a disabled option", () => {
  const OFF = [["Ant", "1", "code-1", true], ["Bee", "2", "code-2"], ["Asp", "3", "code-3", true], ["Ape", "4", "code-4"], ["Auk", "5", "code-5", true]]
  const off = (extra) => start({ options: OFF, value: [], ...extra }, inForm)
  const search = async ({ el, window }, value) => {
    part(el, "search-input").value = value
    part(el, "search-input").dispatchEvent(new window.Event("input", { bubbles: true }))
    await sleep()
  }

  test("is announced, and a press does nothing", async () => {
    const ctx = await off()
    const { changes } = record(ctx)
    await pick(ctx.el, "1")
    assert.deepEqual([...ctx.el.querySelectorAll('[aria-disabled="true"]')].map((o) => o.dataset.value), ["1", "3", "5"])
    assert.deepEqual(chosen(ctx.el), [])
    assert.deepEqual(changes, [])
    assert.ok(isOpen(ctx.el))
  })

  test("the arrows, Home, End and letters pass over it, in the list and on the button", async () => {
    const ctx = await off()
    const content = part(ctx.el, "content")
    part(ctx.el, "trigger").focus()
    await press(ctx, part(ctx.el, "trigger"), "a")
    assert.deepEqual(chosen(ctx.el), ["4"])
    await press(ctx, part(ctx.el, "trigger"), "ArrowRight")
    assert.deepEqual(chosen(ctx.el), ["4"])
    await press(ctx, part(ctx.el, "trigger"), "ArrowLeft")
    assert.deepEqual(chosen(ctx.el), ["2"])

    await open(ctx.el)
    for (const [key, value] of [["ArrowDown", "4"], ["ArrowDown", "4"], ["Home", "2"], ["ArrowUp", "2"], ["End", "4"]]) {
      await press(ctx, content, key)
      assert.deepEqual(marked(ctx.el), [value], key)
    }
  })

  test("a search marks the first that can be picked", async () => {
    const ctx = await off({ search: true })
    await open(ctx.el)
    await search(ctx, "a")
    assert.deepEqual(marked(ctx.el), ["4"])
    await press(ctx, part(ctx.el, "search-input"), "Enter")
    assert.deepEqual(chosen(ctx.el), ["4"])
  })

  test("a scanned code of one picks nothing, and no other option either", async () => {
    const ctx = await off({ search: true })
    await open(ctx.el)
    await search(ctx, "code-3")
    assert.deepEqual(marked(ctx.el), ["3"])
    assert.equal(await press(ctx, part(ctx.el, "search-input"), "Enter"), false, "the form is not sent")
    assert.deepEqual(chosen(ctx.el), [])
    assert.ok(isOpen(ctx.el))
    await press(ctx, part(ctx.el, "search-input"), "Tab")
    assert.deepEqual(chosen(ctx.el), [])
  })

  test("one that is chosen stays chosen, and is sent", async () => {
    const ctx = await off({ multiple: true, value: ["3"] })
    const { sent } = record(ctx, "status[]")
    await open(ctx.el)
    assert.deepEqual(marked(ctx.el), ["3"])
    await press(ctx, part(ctx.el, "content"), "Enter", " ")
    assert.deepEqual(sent(), ["3"])
  })

  test("a patch disables and enables, also the marked one", async () => {
    const ctx = await start()
    await open(ctx.el)
    await press(ctx, part(ctx.el, "content"), "End")
    ctx.patch((el) => option(el, "archived").setAttribute("data-off", ""))
    await sleep()
    await press(ctx, part(ctx.el, "content"), "Enter")
    assert.deepEqual(chosen(ctx.el), ["active"])
    ctx.patch((el) => option(el, "archived").removeAttribute("data-off"))
    await sleep()
    assert.equal(option(ctx.el, "archived").hasAttribute("aria-disabled"), false)
    await pick(ctx.el, "archived")
    assert.deepEqual(chosen(ctx.el), ["archived"])
  })
})

describe("the server", () => {
  const setValue = (value) => (el) => el.setAttribute("data-value", JSON.stringify(value))

  test("a patch with the same value keeps the pick, and restores what the patch wrote", async () => {
    const ctx = await start()
    await pick(ctx.el, "archived")
    ctx.patch((el) => {
      el.querySelector(".lui-select-value").textContent = "Active"
      part(el, "hidden-select").value = "active"
    })
    await sleep()
    assert.equal(text(ctx.el), "Archived")
    assert.equal(part(ctx.el, "hidden-select").value, "archived")
  })

  test("a patch with another value wins, without an event", async () => {
    const ctx = await start({ root: 'data-on-change="picked"' }, inForm)
    const { sent } = record(ctx)
    ctx.patch(setValue(["archived"]))
    await sleep()
    assert.deepEqual(chosen(ctx.el), ["archived"])
    assert.equal(text(ctx.el), "Archived")
    assert.deepEqual(sent(), ["archived"])
    assert.deepEqual(ctx.pushEvent, [])
  })

  for (const value of [[], ["active"]]) {
    test(`controlled from ${JSON.stringify(value)}: a pick waits for the server`, async () => {
      const ctx = await start({ value, root: 'data-controlled data-on-change="picked"' }, inForm)
      await pick(ctx.el, "archived")
      assert.deepEqual(ctx.pushEvent, [{ event: "picked", payload: { id: "status", value: ["archived"] } }])
      assert.deepEqual(chosen(ctx.el), value)

      ctx.patch(setValue(["archived"]))
      await sleep()
      assert.deepEqual(chosen(ctx.el), ["archived"])
      assert.equal(part(ctx.el, "hidden-select").value, "archived")
      assert.equal(ctx.pushEvent.length, 1)
    })
  }

  test("new options are read, and a chosen one that is gone is no longer chosen", async () => {
    const ctx = await start()
    ctx.patch((el) => {
      option(el, "active").remove()
      const added = option(el, "archived").cloneNode()
      Object.assign(added, { id: "select:status-select:option:new", textContent: "New" })
      added.dataset.value = "new"
      option(el, "archived").after(added)
    })
    await sleep()
    assert.equal(text(ctx.el), "Select…")
    await pick(ctx.el, "new")
    assert.equal(text(ctx.el), "New")
  })

  test("lantern:select:set-value and set-open act on their own select", async () => {
    const ctx = await start()
    ctx.serverPush("lantern:select:set-value", { id: "other", value: ["archived"] })
    await sleep()
    assert.deepEqual(chosen(ctx.el), ["active"])

    // The id of the select, or of the hook's element.
    ctx.serverPush("lantern:select:set-value", { id: "status-select", value: [] })
    ctx.serverPush("lantern:select:set-value", { id: "status", value: ["archived"] })
    ctx.el.dispatchEvent(new ctx.window.CustomEvent("lantern:select:set-open", { detail: { open: true } }))
    await sleep()
    assert.equal(text(ctx.el), "Archived")
    assert.ok(isOpen(ctx.el))
  })
})

test("the list keeps the name the server gave it", async () => {
  for (const search of [false, true]) {
    const { el } = await start({ search })
    assert.equal(part(el, "content").getAttribute("aria-label"), "Status")
    assert.equal(part(el, "content").hasAttribute("aria-labelledby"), false)
  }
})

test("reset_field puts back what the server says, and does not tell the server", async () => {
  const ctx = mount(fixture())
  ctx.el.__lanternSelect.api.setValue(["archived"])
  await sleep()
  const told = ctx.pushEvent.length
  ctx.serverPush("lantern:reset-field", { id: "status" })
  await sleep()
  assert.deepEqual(chosen(ctx.el), ["active"])
  assert.equal(ctx.pushEvent.length, told)
})

test("open_dialog with the id of the button opens it, from the page", async () => {
  const { document, window, el } = mount(fixture())
  document.getElementById("status").dispatchEvent(new window.CustomEvent("lantern:dialog:open", { bubbles: true }))
  await sleep()
  assert.ok(isOpen(el))
})

test("the button shows the content of the chosen option, and searches its label", async () => {
  const rich = OPTIONS.map(([label, value]) => [`<span class="lui-select-custom"><b>*</b>${label}</span>`, value])
  const { el } = mount(fixture({ options: rich, value: ["active"] }))
  el.__lanternSelect.api.setValue(["archived"])
  await sleep()
  assert.equal(part(el, "trigger").querySelector("b").textContent, "*")
  assert.equal(text(el), "*Archived")
  assert.ok(option(el, "archived").querySelector("b"))
})

test("what the button shows of an option has no name that LiveView finds elements by", async () => {
  const rich = OPTIONS.map(([label, value]) => [`<span class="lui-select-custom"><b id="b-${value}" data-phx-id="m1-${value}">${label}</b></span>`, value])
  const { el } = mount(fixture({ options: rich, value: ["active"] }))
  await sleep()
  const copy = part(el, "trigger").querySelector("b")
  assert.deepEqual(copy.getAttributeNames(), [])
  assert.equal(option(el, "active").querySelector("b").dataset.phxId, "m1-active")
})
