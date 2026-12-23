import assert from "node:assert/strict"
import { test } from "node:test"
import { keydown, mountHook, sleep, type } from "./helpers/dom.mjs"
import hooks from "../../priv/static/lantern_ui_agent.js"

const search = (fn, limit = 'data-limit="2"') => {
  const names = ["Mint sales", "Sugar prices", "Summer sales"]
  const h = mountHook(
    hooks.LanternAgentSearch,
    `<div ${limit}><input><button type="button" data-part="clear"></button><p role="status"></p>
     <span class="lui-agent-glide-mark"></span>
     <div role="listbox">${names.map((name, i) => `<div id="r${i}" role="option">${name}</div>`).join("")}</div>
     <div data-part="empty" hidden><b>No results</b></div></div>`,
  )
  const { Event } = globalThis
  globalThis.Event = h.window.Event
  const field = h.el.querySelector("input")
  const shown = () => [...h.el.querySelectorAll('[role="option"]')].filter((o) => !o.hidden).map((o) => o.textContent)
  const status = () => h.el.querySelector('[role="status"]').textContent
  try {
    fn({ ...h, field, shown, status, clear: h.el.querySelector("button") })
  } finally {
    h.unmount()
    globalThis.Event = Event
  }
}

test("it filters, says when nothing is left, and clears", () =>
  search(({ el, field, shown, status, clear, document }) => {
    assert.deepEqual(shown(), ["Mint sales", "Sugar prices"], "the first ones, up to the limit")
    assert.equal(clear.hidden, true)
    assert.equal(field.hasAttribute("aria-activedescendant"), false)

    type(field, "SALES")
    assert.deepEqual(shown(), ["Mint sales", "Summer sales"], "also those beyond the limit")
    assert.equal(field.getAttribute("aria-activedescendant"), "r0")
    assert.equal(clear.hidden, false)

    type(field, "zz")
    assert.equal(status(), "No results")
    assert.equal(field.getAttribute("aria-expanded"), "false")
    assert.equal(el.querySelector('[data-part="empty"]').hidden, false)

    clear.click()
    assert.equal(field.value, "")
    assert.equal(document.activeElement, field)
    assert.equal(status(), "")
    assert.equal(shown().length, 2)
  }))

test("arrows go round, Enter takes one, Escape clears first", () =>
  search(({ el, field }) => {
    const taken = []
    el.addEventListener("click", ({ target }) => taken.push(target.id))
    type(field, "s")
    keydown(field, "ArrowUp")
    assert.equal(field.getAttribute("aria-activedescendant"), "r2")
    keydown(field, "ArrowDown")
    assert.equal(field.getAttribute("aria-activedescendant"), "r0")
    keydown(field, "Enter", { isComposing: true })
    keydown(field, "Enter", { keyCode: 229 })
    keydown(field, " ")
    keydown(field, "Tab")
    assert.deepEqual(taken, [])
    keydown(field, "Enter")
    assert.deepEqual(taken, ["r0"])
    assert.equal(field.value, "Mint sales")
    assert.equal(keydown(field, "Escape").defaultPrevented, true)
    assert.equal(field.value, "")
    assert.equal(keydown(field, "Escape").defaultPrevented, false, "a dialog around it may close now")
  }))

test("a patch keeps the text, the filter and the row", () =>
  search(({ hook, el, field, shown }) => {
    type(field, "sales")
    keydown(field, "ArrowDown")
    el.querySelectorAll('[role="option"]').forEach((o) => (o.hidden = false))
    hook.updated()
    assert.equal(field.value, "sales")
    assert.deepEqual(shown(), ["Mint sales", "Summer sales"])
    assert.equal(field.getAttribute("aria-activedescendant"), "r2")
  }))

test("without a limit the server filters", () =>
  search(({ hook, field, el, shown, status }) => {
    type(field, "zz")
    assert.equal(shown().length, 3)
    el.querySelector('[role="listbox"]').replaceChildren()
    hook.updated()
    assert.equal(status(), "No results")
  }, ""))

test("with multiple, a choice empties the field for the next one", () =>
  search(({ el, field, shown }) => {
    type(field, "sugar")
    el.querySelector('[role="option"]:not([hidden])').click()
    assert.equal(field.value, "")
    assert.equal(shown().length, 3)
  }, 'data-limit="9" data-multiple'))

test("in a popover a choice closes it, but not with multiple", () => {
  const choose = (closed) => ({ el, field }) => {
    let times = 0
    el.parentElement.classList.add("lui-popover")
    el.parentElement.addEventListener("lantern:dialog:close", () => times++)
    type(field, "sugar")
    el.querySelector('[role="option"]:not([hidden])').click()
    assert.equal(field.value, "")
    assert.equal(times, closed)
  }
  search(choose(1), 'data-limit="9"')
  search(choose(0), 'data-limit="9" data-multiple')
})

test("the server gets the last text, also after a lost connection, and the element keeps no trace", async () => {
  const h = mountHook(hooks.LanternAgentSearch, `<div data-on-search="cmd"><input><button data-part="clear"></button><p role="status"></p><div data-part="empty"><b>No</b></div></div>`)
  const asked = []
  h.hook.liveSocket = { execJS: (el, js) => asked.push([js, el.getAttribute("phx-value-query")]) }
  await sleep()
  const inner = h.hook._zagDelegate ?? h.hook
  inner.liveSocket = h.hook.liveSocket
  const field = h.el.querySelector("input")
  type(field, "m")
  type(field, "mi")
  await sleep(250)
  assert.deepEqual(asked, [["cmd", "mi"]])
  assert.equal(h.el.hasAttribute("phx-value-query"), false)
  h.hook.reconnected()
  assert.equal(asked.length, 2)
  type(field, "")
  h.hook.destroyed()
  await sleep(250)
  assert.equal(asked.length, 2)
  h.unmount()
})
