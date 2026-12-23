// Behavioural tests for the `LanternCommand` hook.
//
// These drive the real hook against a real DOM. The fixture below is a
// faithful copy of what `LanternUI.Components.Command.command/1` renders — the
// Elixir suite owns the "does the component still render every data-part the
// hook queries" guard, so drift between the two surfaces fails there.

import assert from "node:assert/strict"
import { afterEach, describe, test } from "node:test"

import { hooks, keydown, mountHook, sleep, type } from "./helpers/dom.mjs"

const { LanternCommand } = hooks

const DEBOUNCE = 20

function item({ id, value, label, disabled = false, click = null }) {
  return `<button type="button" id="${id}" class="lui-command-item" data-part="item"
    ${value ? `data-value="${value}"` : ""} role="option" aria-selected="false" tabindex="-1"
    ${disabled ? "disabled aria-disabled=\"true\"" : ""} ${click ? `phx-click="${click}"` : ""}>
    <span class="lui-command-item-body"><span class="lui-command-item-label">${label}</span></span>
  </button>`
}

const DEFAULT_ITEMS = [
  item({ id: "i1", value: "t-1", label: "Fix the proxy" }),
  item({ id: "i2", value: "t-2", label: "Rotate the key" }),
]

function fixture({
  target = null,
  open = false,
  items = DEFAULT_ITEMS,
  onSearch = "command_search",
  onSelect = "command_select",
  closeOn = ["esc", "outside", "select"],
  hotkey = "k",
  onTab = null,
} = {}) {
  const attr = (name, value) => (value == null ? "" : `${name}="${value}"`)

  return `
    <button id="trigger" type="button">Search…</button>
    <div id="cmd" class="lui-command" phx-hook="LanternCommand"
      ${open ? "data-open" : ""}
      ${attr("data-hotkey", hotkey)}
      data-debounce="${DEBOUNCE}"
      ${attr("phx-target", target)}
      ${attr("data-on-search", onSearch)}
      ${attr("data-on-select", onSelect)}
      ${attr("data-on-tab", onTab)}
      ${closeOn.map((name) => `data-close-on-${name}`).join(" ")}
      ${open ? "" : "hidden"}>
      <div class="lui-command-backdrop" data-part="backdrop"></div>
      <div class="lui-command-panel" data-part="panel" role="dialog" aria-modal="true"
        aria-label="Command palette">
        <div class="lui-command-header">
          <input type="text" id="cmd-input" class="lui-command-input" data-part="input"
            placeholder="Type a command or search…" autocomplete="off" spellcheck="false"
            role="combobox" aria-expanded="true" aria-autocomplete="list" aria-controls="cmd-list">
        </div>
        <div id="cmd-list" class="lui-command-list" data-part="list" role="listbox"
          aria-label="Command palette"><div>${items.join("")}</div>
          <div class="lui-command-empty" data-part="empty" role="presentation">No results</div></div>
        <p class="lui-sr-only" data-part="status" role="status"></p>
      </div>
    </div>`
}

let harness = null

function mount(options = {}) {
  harness = mountHook(LanternCommand, fixture(options), { rootId: "cmd" })
  harness.trigger = harness.document.getElementById("trigger")
  harness.input = harness.document.getElementById("cmd-input")
  harness.list = harness.document.getElementById("cmd-list").firstElementChild
  return harness
}

/** Open the palette the way a consumer's `open_dialog/1` does, past its first, empty search. */
function open(h) {
  h.trigger.focus()
  h.el.dispatchEvent(new h.window.CustomEvent("lantern:dialog:open"))
  h.opening = [...h.pushEvent.splice(0), ...h.pushEventTo.splice(0)]
  h.reply()
}

/**
 * Simulate a LiveView patch. morphdom re-applies whatever the server rendered,
 * and the server renders `hidden={!@open}` with `@open` defaulting to false —
 * so a patch triggered by `on_search` re-adds `hidden` and blanks the input's
 * value attribute. This is the exact sequence that made the palette vanish on
 * the first keystroke.
 */
function patch(h, { items = DEFAULT_ITEMS, during = () => {} } = {}) {
  h.hook.beforeUpdate()
  h.el.hidden = true
  h.list.innerHTML = items.join("")
  h.input.removeAttribute("value")
  during()
  h.hook.updated()
}

const activeValues = (h) =>
  [...h.list.querySelectorAll("[data-active]")].map((el) => el.dataset.value)

afterEach(() => {
  harness?.unmount()
  harness = null
})

describe("visibility across LiveView patches", () => {
  test("mounts hidden and stays hidden", () => {
    const h = mount()
    assert.equal(h.el.hidden, true)
  })

  test("data-open mounts already visible", () => {
    const h = mount({ open: true })
    assert.equal(h.el.hidden, false)
  })

  test("a patch while open must NOT hide the palette", () => {
    const h = mount()
    open(h)
    assert.equal(h.el.hidden, false)

    patch(h)

    // The regression: the server re-asserted `hidden`, so without the hook
    // re-asserting visibility the palette disappears while the hook still
    // believes it is open — and the next hotkey press "closes" something the
    // user can no longer see.
    assert.equal(h.el.hidden, false, "palette must survive a server patch while open")
  })

  test("a patch while closed leaves it hidden", () => {
    const h = mount()
    patch(h)
    assert.equal(h.el.hidden, true)
  })

  test("the server opens and closes it with data-open", () => {
    const h = mount()
    patch(h, { during: () => h.el.setAttribute("data-open", "") })
    assert.equal(h.el.hidden, false)
    patch(h, { during: () => h.el.removeAttribute("data-open") })
    assert.equal(h.el.hidden, true)
  })

  test("a patch preserves the typed query and the highlighted item", () => {
    const h = mount()
    open(h)
    keydown(h.input, "ArrowDown")
    assert.deepEqual(activeValues(h), ["t-2"])
    h.input.value = "prox"

    // The server answers the search by re-rendering the list in a new order.
    patch(h, { items: [DEFAULT_ITEMS[1], DEFAULT_ITEMS[0]] })

    assert.equal(h.input.value, "prox", "the in-flight query must survive the patch")
    assert.deepEqual(activeValues(h), ["t-2"], "the highlight follows the item, not its index")
    assert.equal(h.document.activeElement, h.input, "focus must stay in the input")
  })

  test("a patch keeps the mark on an item without a value", () => {
    const items = [item({ id: "a", label: "New" }), item({ id: "b", label: "Invite" }), item({ id: "c", label: "Quit" })]
    const h = mount({ items, onSearch: null })
    open(h)
    keydown(h.input, "End")
    patch(h, { items })
    assert.equal(h.input.getAttribute("aria-activedescendant"), "c")
    patch(h, { items: items.slice(0, 2) })
    assert.equal(h.input.getAttribute("aria-activedescendant"), "a", "back to the first when it is gone")
  })

  test("opened by the server it starts with an empty input", () => {
    const h = mount()
    h.input.value = "old"
    patch(h, { during: () => h.el.setAttribute("data-open", "") })
    assert.equal(h.input.value, "")
  })
})

describe("event targeting", () => {
  test("uses pushEventTo when the palette is inside a LiveComponent", async () => {
    const h = mount({ target: "#my-component" })
    open(h)
    type(h.input, "proxy")
    await sleep(DEBOUNCE * 3)

    assert.deepEqual(h.pushEventTo, [
      { target: "#my-component", event: "command_search", payload: { query: "proxy" } },
    ])
    // Reaching the parent LiveView here is the bug: it would have to define
    // handlers for a palette it does not own.
    assert.deepEqual(h.pushEvent, [])
  })

  test("uses pushEvent when there is no target", async () => {
    const h = mount()
    open(h)
    type(h.input, "proxy")
    await sleep(DEBOUNCE * 3)

    assert.deepEqual(h.pushEvent, [{ event: "command_search", payload: { query: "proxy" } }])
    assert.deepEqual(h.pushEventTo, [])
  })

  test("selection routes to the target too", () => {
    const h = mount({ target: "#my-component" })
    open(h)
    h.document.getElementById("i1").click()

    assert.deepEqual(h.pushEventTo, [
      { target: "#my-component", event: "command_select", payload: { value: "t-1" } },
    ])
  })

  test("opening asks for the first items", () => {
    const h = mount()
    open(h)
    assert.deepEqual(h.opening, [{ event: "command_search", payload: { query: "" } }])
  })
})

describe("search", () => {
  test("debounces: keystrokes coalesce into one push carrying the last value", async () => {
    const h = mount()
    open(h)

    type(h.input, "p")
    type(h.input, "pr")
    type(h.input, "pro")
    assert.deepEqual(h.pushEvent, [], "nothing may be pushed before the debounce elapses")

    await sleep(DEBOUNCE * 3)
    assert.deepEqual(h.pushEvent, [{ event: "command_search", payload: { query: "pro" } }])
  })

  test("trims the query before it reaches the consumer", async () => {
    const h = mount()
    open(h)
    type(h.input, "  rotate the key  ")
    await sleep(DEBOUNCE * 3)

    assert.deepEqual(h.pushEvent, [
      { event: "command_search", payload: { query: "rotate the key" } },
    ])
  })

  test("without on_search the items are filtered here, and nothing is pushed", async () => {
    const h = mount({ onSearch: null })
    const shown = () => [...h.list.children].filter((el) => !el.hidden).map((el) => el.dataset.value)
    open(h)
    type(h.input, "KEY")
    assert.deepEqual(shown(), ["t-2"])
    assert.deepEqual(activeValues(h), ["t-2"])
    patch(h)
    assert.deepEqual(shown(), ["t-2"], "a patch brings every item back")

    type(h.input, "zz")
    assert.equal(h.el.querySelector('[data-part="empty"]').hidden, false)
    keydown(h.input, "Escape")
    open(h)
    assert.deepEqual(shown(), ["t-1", "t-2"])
    await sleep(DEBOUNCE * 3)
    assert.deepEqual([h.opening, h.pushEvent], [[], []])
  })

  test("closing cancels an in-flight debounce", async () => {
    const h = mount()
    open(h)
    type(h.input, "proxy")
    keydown(h.input, "Escape")
    await sleep(DEBOUNCE * 3)

    assert.deepEqual(h.pushEvent, [], "a closed palette must not push a stale query")
  })
})

describe("keyboard", () => {
  test("ArrowDown/ArrowUp move the highlight and wrap", () => {
    const h = mount()
    open(h)
    assert.deepEqual(activeValues(h), ["t-1"], "the first item is marked on open")
    keydown(h.input, "ArrowDown")
    assert.deepEqual(activeValues(h), ["t-2"])
    keydown(h.input, "ArrowDown")
    assert.deepEqual(activeValues(h), ["t-1"], "wraps to the top")
    keydown(h.input, "ArrowUp")
    assert.deepEqual(activeValues(h), ["t-2"], "wraps to the bottom")
  })

  test("the highlight is published to assistive tech", () => {
    const h = mount()
    open(h)

    assert.equal(h.input.getAttribute("aria-activedescendant"), "i1")
    assert.equal(h.document.getElementById("i1").getAttribute("aria-selected"), "true")
    assert.equal(h.document.getElementById("i2").getAttribute("aria-selected"), "false")
  })

  test("arrow keys skip disabled items", () => {
    const h = mount({
      items: [
        item({ id: "i1", value: "t-1", label: "Fix the proxy", disabled: true }),
        item({ id: "i2", value: "t-2", label: "Rotate the key" }),
      ],
    })
    open(h)
    assert.deepEqual(activeValues(h), ["t-2"])
  })

  test("Enter that ends a composed word runs nothing", () => {
    const h = mount()
    open(h)
    keydown(h.input, "Enter", { isComposing: true })
    keydown(h.input, "Enter", { keyCode: 229 })
    assert.deepEqual(h.pushEvent, [])
    assert.equal(h.el.hidden, false)
  })

  test("Home and End jump to the ends", () => {
    const h = mount()
    open(h)
    keydown(h.input, "End")
    assert.deepEqual(activeValues(h), ["t-2"])
    keydown(h.input, "Home")
    assert.deepEqual(activeValues(h), ["t-1"])
  })

  test("Enter selects the highlighted item and closes", () => {
    const h = mount()
    open(h)
    keydown(h.input, "ArrowDown")
    keydown(h.input, "Enter")

    assert.deepEqual(h.pushEvent, [{ event: "command_select", payload: { value: "t-2" } }])
    assert.equal(h.el.hidden, true)
  })

  test("the first result is highlighted once a typed search is answered, so Enter picks it", async () => {
    const h = mount()
    open(h)
    type(h.input, "rot")
    assert.deepEqual(activeValues(h), [], "old results must not be picked while the search runs")
    await sleep(DEBOUNCE * 3)
    patch(h, { items: [DEFAULT_ITEMS[1]] })
    h.reply()
    assert.deepEqual(activeValues(h), ["t-2"])
    keydown(h.input, "Enter")
    assert.deepEqual(h.pushEvent.at(-1), { event: "command_select", payload: { value: "t-2" } })
  })

  test("an answer to an older search highlights nothing", async () => {
    const h = mount()
    open(h)
    type(h.input, "ro")
    await sleep(DEBOUNCE * 3)
    type(h.input, "rot")
    h.reply()
    assert.deepEqual(activeValues(h), [])
  })

  test("results that arrive after the answer are highlighted too", async () => {
    const h = mount()
    open(h)
    type(h.input, "rot")
    await sleep(DEBOUNCE * 3)
    patch(h, { items: [] })
    h.reply()
    patch(h, { items: [DEFAULT_ITEMS[1]] })
    assert.deepEqual(activeValues(h), ["t-2"])
  })

  test("a reply before the results marks no item that does not match", async () => {
    const h = mount()
    open(h)
    type(h.input, "invoice")
    await sleep(DEBOUNCE * 3)
    h.reply()
    assert.deepEqual(activeValues(h), [])
    patch(h, { items: [item({ id: "i9", value: "t-9", label: "Bill 12" })] })
    assert.deepEqual(activeValues(h), ["t-9"], "the server decides what matches")

    patch(h)
    type(h.input, "key")
    await sleep(DEBOUNCE * 3)
    h.reply()
    assert.deepEqual(activeValues(h), ["t-2"], "the same list can be the answer")
  })

  test("the same list is the answer too: search by email finds one person twice", async () => {
    const h = mount()
    open(h)
    type(h.input, "bob")
    await sleep(DEBOUNCE * 3)
    patch(h, { items: [item({ id: "bob", value: "bob", label: "Bob Jones" })] })
    h.reply()
    type(h.input, "bob@acme")
    await sleep(DEBOUNCE * 3)
    h.reply()
    assert.deepEqual(activeValues(h), ["bob"])
    keydown(h.input, "Enter")
    assert.deepEqual(h.pushEvent.at(-1), { event: "command_select", payload: { value: "bob" } })
  })

  test("a list that stays the same after a reply is its answer in the end, unless the arrows went on", async () => {
    const h = mount()
    open(h)
    type(h.input, "bob@acme")
    await sleep(DEBOUNCE * 3)
    h.reply()
    await sleep(500)
    assert.deepEqual(activeValues(h), [], "the results may still come")
    await sleep(1600)
    assert.deepEqual(activeValues(h), ["t-1"])

    type(h.input, "ann@acme")
    await sleep(DEBOUNCE * 3)
    h.reply()
    keydown(h.input, "End")
    await sleep(2100)
    assert.deepEqual(activeValues(h), ["t-2"])
  })

  test("a handler that sends its results after the reply is waited for", async () => {
    const h = mount()
    open(h)
    const search = async (text) => {
      type(h.input, text)
      await sleep(DEBOUNCE * 3)
    }
    await search("bob@acme")
    patch(h, { items: [item({ id: "bob", value: "bob", label: "Bob Jones" })] })
    h.reply()
    await search("ann@acme")
    h.reply()
    patch(h, { items: [item({ id: "ann", value: "ann", label: "Ann Lee" })] })
    await search("cy@acme")
    h.reply()
    assert.deepEqual(activeValues(h), [], "this is still the old result")
    patch(h, { items: [item({ id: "cy", value: "cy", label: "Cy Young" })] })
    assert.deepEqual(activeValues(h), ["cy"])
  })

  test("Enter with nothing highlighted does nothing", () => {
    const h = mount({ items: [] })
    open(h)
    const event = keydown(h.input, "Enter")

    assert.deepEqual(h.pushEvent, [])
    assert.equal(h.el.hidden, false)
    assert.equal(event.defaultPrevented, false, "let the browser handle an inert Enter")
  })

  test("an item with its own phx-click is not double-fired", () => {
    const h = mount({ items: [item({ id: "i1", value: "t-1", label: "Go", click: "go" })] })
    open(h)
    keydown(h.input, "Enter")

    // LiveView already handles the binding; pushing on_select as well would run
    // the consumer's handler twice.
    assert.deepEqual(h.pushEvent, [])
    assert.equal(h.el.hidden, true, "close_on_select still applies")
  })

  test("Escape closes and returns focus to whatever opened it", () => {
    const h = mount()
    open(h)
    assert.equal(h.document.activeElement, h.input)

    keydown(h.input, "Escape")

    assert.equal(h.el.hidden, true)
    assert.equal(h.document.activeElement, h.trigger)
    assert.equal(h.document.body.style.overflow, "", "scroll lock must be released")
  })

  test("Tab stays inside, and passes over the items", () => {
    const h = mount()
    const panel = h.el.querySelector('[data-part="panel"]')
    open(h)
    const tab = (from, init) => {
      from.focus()
      return keydown(from, "Tab", init).defaultPrevented && h.document.activeElement.id
    }
    assert.equal(tab(h.input), "cmd-input", "the input is the only stop")
    assert.equal(tab(h.document.getElementById("i2")), "cmd-input", "a click on an item focuses it")

    panel.insertAdjacentHTML("beforeend", '<button id="help">Help</button>')
    assert.equal(tab(h.input), false, "the browser goes on to the footer")
    assert.equal(tab(h.document.getElementById("help")), "cmd-input")
    assert.equal(tab(h.input, { shiftKey: true }), "help")
  })

  test("a press outside closes it, one inside does not", () => {
    const h = mount()
    const press = (el) => el.dispatchEvent(new h.window.Event("pointerdown", { bubbles: true }))
    open(h)
    press(h.input)
    assert.equal(h.el.hidden, false)
    press(h.el.querySelector('[data-part="backdrop"]'))
    assert.equal(h.el.hidden, true)
  })

  test("each way to close can be off", () => {
    const h = mount({ closeOn: [] })
    open(h)
    keydown(h.input, "Escape")
    h.el.querySelector('[data-part="backdrop"]').dispatchEvent(new h.window.Event("pointerdown", { bubbles: true }))
    h.document.getElementById("i1").click()
    assert.equal(h.el.hidden, false)
    assert.deepEqual(h.pushEvent, [{ event: "command_select", payload: { value: "t-1" } }])
  })

  test("without a hotkey no key opens it", () => {
    const h = mount({ hotkey: null })
    keydown(h.document.body, "k", { metaKey: true })
    assert.equal(h.el.hidden, true)
  })

  test("Meta+K toggles the palette from anywhere on the page", () => {
    const h = mount()
    keydown(h.document.body, "k", { metaKey: true })
    assert.equal(h.el.hidden, false)

    keydown(h.document.body, "k", { metaKey: true })
    assert.equal(h.el.hidden, true)
  })

  test("of two palettes with the same hotkey one opens", () => {
    const h = mount()
    const second = Object.create(LanternCommand)
    h.document.body.insertAdjacentHTML("beforeend", fixture().replace('id="cmd"', 'id="second"'))
    Object.assign(second, { el: h.document.getElementById("second"), pushEvent() {}, handleEvent() {} })
    second.mounted()
    const open = () => [h.el, second.el].map((el) => !el.hidden)
    const { style } = h.document.body
    keydown(h.document.body, "k", { metaKey: true })
    assert.deepEqual(open(), [true, false])

    second.show()
    h.hook.hide()
    assert.equal(style.overflow, "hidden", "the page stays locked behind the one that is open")
    second.hide()
    assert.equal(style.overflow, "")

    h.hook.show()
    second.destroyed()
    assert.equal(style.overflow, "hidden", "a closed one that goes away unlocks nothing")
  })

  test("the hotkey needs its modifier", () => {
    const h = mount()
    keydown(h.document.body, "k")
    assert.equal(h.el.hidden, true)
  })
})

describe("empty state", () => {
  test("is hidden while there are results and shown when there are none", () => {
    const h = mount()
    const empty = () => h.el.querySelector('[data-part="empty"]')
    open(h)
    assert.equal(empty().hidden, true)

    patch(h, { items: [] })
    assert.equal(empty().hidden, false)
    // Without options it is no listbox, and a status outside of it says the text.
    const list = h.document.getElementById("cmd-list")
    const status = h.el.querySelector('[data-part="status"]')
    assert.equal(status.textContent, "No results")
    assert.equal(list.getAttribute("role"), "group")
    assert.equal(h.input.getAttribute("aria-expanded"), "false")
    patch(h)
    assert.equal(status.textContent, "")
    assert.equal(list.getAttribute("role"), "listbox")
    assert.equal(h.input.getAttribute("aria-expanded"), "true")
  })
})

test("an item can keep the palette open for a page, where the keys are the page's own", () => {
  const ctx = mount({ onSearch: null, items: [item({ id: "ask", label: "Ask", click: "ask" }).replace('data-part="item"', 'data-part="item" data-keep-open')] })
  open(ctx)
  const input = ctx.input
  type(input, "ask")
  assert.equal(ctx.el.querySelector("#ask").getAttribute("aria-selected"), "true")
  ctx.el.querySelector("#ask").click()
  assert.equal(ctx.el.hidden, false)

  ctx.hook.beforeUpdate()
  const page = document.createElement("div")
  page.dataset.part = "page"
  page.innerHTML = "<button>Back</button><textarea autofocus></textarea>"
  ctx.el.querySelector('[data-part="panel"]').append(page)
  ctx.hook.updated()
  const field = page.querySelector("textarea")
  assert.equal(document.activeElement, field)
  let clicks = 0
  ctx.el.querySelector("#ask").addEventListener("click", () => clicks++)
  assert.equal(keydown(field, "Enter").defaultPrevented, false)
  assert.equal(clicks, 0)

  ctx.hook.beforeUpdate()
  page.remove()
  ctx.hook.updated()
  assert.equal(document.activeElement, input)
  assert.equal(input.value, "ask")
})

test("Enter with the command key says so", () => {
  const h = mount()
  open(h)
  keydown(h.input, "Enter", { metaKey: true })
  assert.deepEqual(h.pushEvent, [{ event: "command_select", payload: { value: "t-1", mod: true } }])
})

describe("on_tab", () => {
  test("Tab sends the text, keeps the focus and the palette, also without any item", () => {
    const h = mount({ onTab: "ask", onSearch: null, items: [], target: "3" })
    open(h)
    type(h.input, " how to print ")
    assert.equal(keydown(h.input, "Tab").defaultPrevented, true)
    assert.deepEqual(h.pushEventTo, [{ target: "3", event: "ask", payload: { query: "how to print" } }])
    assert.equal(h.document.activeElement, h.input)
    assert.equal(h.el.hidden, false)
  })

  test("a search that still waits goes first, so its answer cannot undo this one", () => {
    const h = mount({ onTab: "ask" })
    open(h)
    type(h.input, "print")
    keydown(h.input, "Tab")
    assert.deepEqual(h.pushEvent.map(({ event, payload }) => [event, payload.query]), [["command_search", "print"], ["ask", "print"]])
  })

  test("Shift+Tab, an empty field and a palette without on_tab send nothing", () => {
    for (const [onTab, text, init] of [["ask", "a", { shiftKey: true }], ["ask", " ", {}], [null, "a", {}]]) {
      const h = mount({ onTab, onSearch: null })
      open(h)
      type(h.input, text)
      keydown(h.input, "Tab", init)
      assert.deepEqual(h.pushEvent, [])
      h.unmount()
      harness = null
    }
  })
})
