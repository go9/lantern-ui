// Behaviour of `LanternAutocomplete` against jsdom fixtures shaped like the HEEx of `autocomplete/1`.

import assert from "node:assert/strict"
import { afterEach, describe, test } from "node:test"

import { hooks, keydown, mountHook, sleep, type } from "./helpers/dom.mjs"

const PEOPLE = [["Ada", "1"], ["Grace", "2"], ["Alan", "3"]]

const optionsHTML = (options, value) =>
  options
    .map(([label, v, off]) => `<div id="who-option-${v}" class="lui-select-option" role="option" data-part="item"
      data-value="${v}" aria-selected="${v === value}" ${off ? 'aria-disabled="true"' : ""}>${label}</div>`)
    .join("")

function partsHTML({ options, value, clearable, disabled }) {
  const label = options.find(([, v]) => v === value)?.[0] ?? ""
  return `
    <input type="hidden" name="who" value="${value}" data-part="value">
    <div class="lui-autocomplete-control">
      <input type="text" id="who" data-part="input" value="${label}" role="combobox" aria-expanded="false"
        aria-controls="who-listbox" ${disabled ? "disabled" : ""}>
      ${clearable ? `<button type="button" data-part="clear" tabindex="-1" ${value ? "" : "hidden"}></button>` : ""}
      <span data-part="loading" role="status" hidden></span>
    </div>
    <div id="who-panel" data-part="panel" popover="manual" hidden>
      <div id="who-listbox" role="listbox">${optionsHTML(options, value)}</div>
      <div data-part="no-results" data-text="No match for %{query}" role="status" hidden>No match for %{query}</div>
    </div>`
}

let h = null
afterEach(async () => {
  await sleep(5) // the panel may still be finding its place
  h?.unmount()
  h = null
})

function mount(given = {}) {
  const state = { options: PEOPLE, value: "", clearable: false, disabled: false, search: null, threshold: 0, ...given }
  h = mountHook(
    hooks.LanternAutocomplete,
    `<form id="form"><div id="who-ac" ${state.value && `data-value="${state.value}"`} data-debounce="5" data-search-threshold="${state.threshold}"
      ${state.search ? `data-server-search="${state.search}"` : ""}>${partsHTML(state)}</div></form><button id="after"></button>`,
    { rootId: "who-ac" }
  )
  // The hook and the positioning use the globals of a browser.
  for (const name of ["Event", "Element", "HTMLElement", "Node", "ShadowRoot", "getComputedStyle"]) globalThis[name] = h.window[name]
  globalThis.requestAnimationFrame = () => 0
  globalThis.cancelAnimationFrame = () => {}
  globalThis.ResizeObserver = h.window.ResizeObserver = class { observe() {} unobserve() {} disconnect() {} }
  h.document.hasFocus = () => true
  const part = (name) => h.el.querySelector(`[data-part="${name}"]`)
  const events = []
  h.document.getElementById("form").addEventListener("change", (e) => events.push([e.target.name, e.target.value]))
  return Object.assign(h, {
    part,
    events,
    isOpen: () => !part("panel").hidden,
    visible: () => [...h.el.querySelectorAll('[role="option"]')].filter((o) => !o.hidden).map((o) => o.textContent),
    marked: () => [...h.el.querySelectorAll("[data-active]")].map((o) => o.textContent),
    /** What LiveView does: every part is written again with the server's copy, the focus stays. */
    patch(changes = {}, during = () => {}) {
      Object.assign(state, changes)
      const focused = h.document.activeElement === part("input")
      h.hook.beforeUpdate()
      if (state.value) h.el.dataset.value = state.value
      else delete h.el.dataset.value
      h.el.innerHTML = partsHTML(state)
      during()
      h.hook.updated()
      assert.equal(h.document.activeElement === part("input"), focused)
    },
  })
}

function open(h) {
  h.part("input").focus()
  h.part("input").click()
}

describe("choosing", () => {
  test("typing filters and marks the first match, Enter chooses it for the form", () => {
    const h = mount()
    h.part("input").focus()
    type(h.part("input"), "A")
    assert.ok(h.isOpen())
    assert.deepEqual(h.visible(), ["Ada", "Grace", "Alan"])
    type(h.part("input"), "al")
    assert.deepEqual(h.visible(), ["Alan"])
    assert.deepEqual(h.marked(), ["Alan"])
    assert.deepEqual(h.events, [], "the text is not a field of the form")

    assert.equal(keydown(h.part("input"), "Enter").defaultPrevented, true)
    assert.deepEqual(h.events, [["who", "3"]])
    assert.equal(h.part("input").value, "Alan")
    assert.equal(h.isOpen(), false)
  })

  test("a click chooses, and opens the list again with every option", () => {
    const h = mount()
    open(h)
    h.document.getElementById("who-option-2").click()
    assert.deepEqual(h.events, [["who", "2"]])
    open(h)
    assert.deepEqual(h.visible(), ["Ada", "Grace", "Alan"])
    assert.equal(h.document.getElementById("who-option-2").getAttribute("aria-selected"), "true")
  })

  test("the arrows open the list and move around it", () => {
    const h = mount()
    const input = h.part("input")
    input.focus()
    keydown(input, "ArrowDown")
    assert.equal(input.getAttribute("aria-expanded"), "true")
    assert.deepEqual(h.marked(), ["Ada"])
    assert.equal(input.getAttribute("aria-activedescendant"), "who-option-1")
    keydown(input, "ArrowUp")
    assert.deepEqual(h.marked(), ["Alan"])
    keydown(input, "ArrowDown")
    assert.deepEqual(h.marked(), ["Ada"])
  })

  test("a disabled option cannot be chosen, and the mark passes over it", () => {
    const h = mount({ options: [["Ada", "1", true], ["Grace", "2"], ["Alan", "3", true]] })
    const input = h.part("input")
    open(h)
    h.document.getElementById("who-option-1").click()
    assert.ok(h.isOpen())
    for (const key of ["ArrowDown", "ArrowDown", "ArrowUp"]) {
      keydown(input, key)
      assert.deepEqual(h.marked(), ["Grace"])
    }
    h.patch({ options: [["Ada", "1", true], ["Grace", "2", true], ["Alan", "3", true]] })
    assert.deepEqual(h.marked(), [])
    type(h.part("input"), "al")
    assert.deepEqual(h.visible(), ["Alan"])
    keydown(h.part("input"), "Enter")
    assert.deepEqual(h.events, [])
  })

  test("Enter that ends a composed word chooses nothing", () => {
    const h = mount()
    type(h.part("input"), "al")
    keydown(h.part("input"), "Enter", { isComposing: true })
    keydown(h.part("input"), "Enter", { keyCode: 229 })
    assert.deepEqual(h.events, [])
    assert.ok(h.isOpen())
  })

  test("Enter with a closed list submits the form", () => {
    const h = mount()
    assert.equal(keydown(h.part("input"), "Enter").defaultPrevented, false)
  })

  for (const [name, leave] of [
    ["Escape", (h) => keydown(h.part("input"), "Escape")],
    ["Tab", (h) => h.document.getElementById("after").focus()],
    ["a click outside", (h) => h.document.body.dispatchEvent(new h.window.Event("pointerdown", { bubbles: true }))],
  ]) {
    test(`${name} closes, and puts the chosen label back`, () => {
      const h = mount({ value: "1" })
      open(h)
      type(h.part("input"), "gra")
      leave(h)
      assert.equal(h.isOpen(), false)
      assert.equal(h.part("input").value, "Ada")
      assert.equal(h.part("input").hasAttribute("aria-activedescendant"), false)
      assert.deepEqual(h.events, [])
    })
  }

  test("nothing matches: the text says so", () => {
    const h = mount()
    type(h.part("input"), "zz")
    assert.equal(h.part("no-results").hidden, false)
    assert.equal(h.part("no-results").textContent, "No match for zz")
    type(h.part("input"), "a")
    assert.equal(h.part("no-results").hidden, true)
  })

  test("a disabled one does not open", () => {
    const h = mount({ disabled: true })
    h.el.querySelector(".lui-autocomplete-control").click()
    assert.equal(h.isOpen(), false)
  })
})

describe("clearing", () => {
  test("the button shows while there is a value", () => {
    const h = mount({ clearable: true })
    assert.equal(h.part("clear").hidden, true)
    open(h)
    h.document.getElementById("who-option-1").click()
    assert.equal(h.part("clear").hidden, false)

    h.part("clear").click()
    assert.deepEqual(h.events.at(-1), ["who", ""])
    assert.equal(h.part("input").value, "")
    assert.equal(h.part("clear").hidden, true)
    assert.equal(h.document.activeElement, h.part("input"))
  })

  for (const clearable of [true, false]) {
    test(`leaving the input empty ${clearable ? "clears it" : "puts the label back when it is not clearable"}`, () => {
      const h = mount({ value: "1", clearable })
      open(h)
      type(h.part("input"), "")
      h.document.getElementById("after").focus()
      assert.equal(h.part("value").value, clearable ? "" : "1")
      assert.equal(h.part("input").value, clearable ? "" : "Ada")
    })
  }
})

test("a reset of the form brings back the server's value and its label", async () => {
  const h = mount({ value: "1", search: "find" })
  open(h)
  h.document.getElementById("who-option-2").click()
  h.patch({ options: [PEOPLE[1]] })
  h.document.getElementById("form").reset()
  await sleep(1)
  assert.equal(h.part("value").value, "1")
  assert.equal(h.part("input").value, "Ada", "also when that option left the list")
})

describe("the server", () => {
  test("a patch keeps the pick, its label and the clear button", () => {
    const h = mount({ clearable: true })
    open(h)
    h.document.getElementById("who-option-2").click()
    h.patch()
    assert.equal(h.part("value").value, "2")
    assert.equal(h.part("input").value, "Grace")
    assert.equal(h.part("clear").hidden, false)

    h.patch({ options: PEOPLE.slice(0, 1) })
    assert.equal(h.part("input").value, "Grace", "a chosen option may leave the list")
  })

  test("a patch with another value wins", () => {
    const h = mount({ value: "1" })
    open(h)
    h.document.getElementById("who-option-2").click()
    h.patch({ value: "3" })
    assert.equal(h.part("value").value, "3")
    assert.equal(h.part("input").value, "Alan")
    h.patch({ value: "" })
    assert.equal(h.part("value").value, "")
    assert.equal(h.part("input").value, "")
  })

  test("a patch while typing keeps the text, the filter and the marked option", () => {
    const h = mount()
    h.part("input").focus()
    type(h.part("input"), "a")
    keydown(h.part("input"), "ArrowDown")
    assert.deepEqual(h.marked(), ["Grace"])
    h.patch({ options: [PEOPLE[1], PEOPLE[0]] })
    assert.ok(h.isOpen())
    assert.equal(h.part("input").value, "a")
    assert.deepEqual(h.marked(), ["Grace"])
  })

  test("a search is sent once people stop typing, and marks its first result", async () => {
    const h = mount({ search: "find", options: [], threshold: 2 })
    h.part("input").focus()
    type(h.part("input"), "g")
    assert.equal(h.part("loading").hidden, true, "too short")
    assert.equal(h.isOpen(), false, "no box with nothing in it")
    type(h.part("input"), "gr")
    type(h.part("input"), "gra")
    assert.equal(h.part("loading").hidden, false)
    assert.equal(h.isOpen(), false)
    assert.equal(h.part("input").getAttribute("aria-expanded"), "false")
    await sleep(15)
    assert.deepEqual(h.pushEvent, [{ event: "find", payload: { query: "gra" } }])

    h.patch({ options: [PEOPLE[1]] })
    h.reply()
    await sleep(5)
    assert.equal(h.part("loading").hidden, true)
    assert.deepEqual(h.marked(), ["Grace"])
    keydown(h.part("input"), "Enter")
    assert.deepEqual(h.events, [["who", "2"]])
  })

  test("a reply before the results marks no option that does not match", async () => {
    const h = mount({ search: "find" })
    const search = async (text) => {
      type(h.part("input"), text)
      await sleep(15)
      h.reply()
      await sleep(5)
    }
    await search("zoe")
    assert.deepEqual(h.marked(), [])
    keydown(h.part("input"), "Enter")
    assert.deepEqual(h.events, [])
    h.patch({ options: [["Zoë", "9"]] })
    assert.deepEqual(h.marked(), ["Zoë"], "the server decides what matches")

    h.patch({ options: PEOPLE })
    await search("al")
    assert.deepEqual(h.marked(), ["Alan"], "the same list can be the answer")
    h.patch({ options: [["Alma", "8"], PEOPLE[2]] })
    assert.deepEqual(h.marked(), ["Alma"])
  })

  test("the same list is the answer too: search by email finds one person twice", async () => {
    const h = mount({ search: "find" })
    const search = async (text) => {
      type(h.part("input"), text)
      await sleep(15)
    }
    await search("bob")
    h.patch({ options: [["Bob Jones", "4"]] })
    h.reply()
    await sleep(5)
    await search("bob@acme")
    h.reply()
    await sleep(5)
    assert.deepEqual(h.marked(), ["Bob Jones"])

    // The results of this one come after the reply, so from now on the hook waits for them.
    await search("ann@acme")
    h.reply()
    await sleep(5)
    h.patch({ options: [["Ann Lee", "5"]] })
    await search("cy@acme")
    h.reply()
    await sleep(5)
    assert.deepEqual(h.marked(), [], "this is still the old result")
    type(h.part("input"), "cy@acme.test")
    h.patch({ options: [["Al Older", "7"]] })
    await sleep(15)
    h.reply()
    await sleep(5)
    assert.deepEqual(h.marked(), [], "this answered the search before")
    await sleep(2100)
    assert.deepEqual(h.marked(), ["Al Older"], "Enter always gets something to take")
    h.patch({ options: [["Cy Young", "6"]] })
    keydown(h.part("input"), "Enter")
    assert.deepEqual(h.events, [["who", "6"]])
  })

  test("opened again after a choice, it asks for every option", async () => {
    const h = mount({ search: "find" })
    open(h)
    await sleep(15)
    assert.deepEqual(h.pushEvent, [], "the page came with the first options")
    type(h.part("input"), "gra")
    await sleep(15)
    h.patch({ options: [PEOPLE[1]] })
    h.reply()
    await sleep(5)
    keydown(h.part("input"), "Enter")

    keydown(h.part("input"), "ArrowDown")
    await sleep(15)
    assert.deepEqual(h.pushEvent.map((e) => e.payload.query), ["gra", ""])
    h.patch({ options: PEOPLE })
    h.reply()
    await sleep(5)
    assert.deepEqual(h.visible(), ["Ada", "Grace", "Alan"])
    keydown(h.part("input"), "Escape")
    open(h)
    await sleep(15)
    assert.equal(h.pushEvent.length, 2, "it has them now")
  })

  test("an answer to an older search leaves the newer one waiting", async () => {
    const h = mount({ search: "find", options: [] })
    type(h.part("input"), "old")
    await sleep(15)
    type(h.part("input"), "new")
    h.patch({ options: [PEOPLE[0]] })
    h.reply()
    await sleep(3)
    assert.equal(h.part("loading").hidden, false)
    assert.deepEqual(h.marked(), [])
    await sleep(15)
    h.patch({ options: [] })
    h.reply()
    await sleep(5)
    assert.equal(h.part("loading").hidden, true)
    assert.equal(h.part("no-results").textContent, "No match for new")
  })
})
