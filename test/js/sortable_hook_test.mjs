import assert from "node:assert/strict"
import { test } from "node:test"
import { LanternSortable } from "../../priv/static/hooks/sortable.js"
import { hooks, keydown, mountHook } from "./helpers/dom.mjs"
import { live } from "./helpers/live.mjs"

const fixture = `
  <div id="a" phx-hook="LanternSortable" data-key="1" data-group="board" data-event="drop" data-reorder>
    <div data-part="drop-zone">Drop here</div>
    <div data-part="item" data-id="10" draggable="true">ten</div>
    <div data-part="item" data-id="11" draggable="true" data-selected>eleven</div>
    <div data-part="item" data-id="12" draggable="true" data-selected>twelve</div>
  </div>
  <div id="b" phx-hook="LanternSortable" data-key="2" data-group="board" data-event="drop">
    <div data-part="drop-zone">Drop here</div>
  </div>`

function fire(ctx, target, type, clientY = 0) {
  const ev = new ctx.window.Event(type, { bubbles: true, cancelable: true })
  ev.clientY = clientY
  ev.dataTransfer = { setData() {} }
  target.dispatchEvent(ev)
  return ev
}

test("dragging a selected row carries every selected row; landing zone appends", () => {
  const a = mountHook(LanternSortable, fixture, { rootId: "a" })
  const b = Object.create(LanternSortable)
  const pushed = []
  Object.assign(b, { el: a.document.getElementById("b"), pushEvent: (e, p) => pushed.push({ e, p }) })
  b.mounted()

  fire(a, a.document.querySelector('[data-id="12"]'), "dragstart")
  const zone = a.document.querySelector('#b [data-part="drop-zone"]')
  assert.equal(fire(a, zone, "dragover").defaultPrevented, true)
  assert.ok(b.el.hasAttribute("data-drop-active"))
  fire(a, zone, "drop")

  assert.deepEqual(pushed, [{ e: "drop", p: { ids: ["11", "12"], from: "1", to: "2", before_id: null } }])
  b.destroyed()
  a.unmount()
})

test("dropping in the top half of a row inserts before it; dragged rows are skipped", () => {
  const a = mountHook(LanternSortable, fixture, { rootId: "a" })
  const ten = a.document.querySelector('[data-id="10"]')
  ten.getBoundingClientRect = () => ({ top: 0, height: 20 })
  const eleven = a.document.querySelector('[data-id="11"]')
  eleven.getBoundingClientRect = () => ({ top: 20, height: 20 })

  const twelve = a.document.querySelector('[data-id="12"]')
  twelve.getBoundingClientRect = () => ({ top: 40, height: 20 })
  eleven.removeAttribute("data-selected")

  fire(a, ten, "dragstart")
  fire(a, twelve, "dragover", 45)
  fire(a, twelve, "drop", 45)
  assert.deepEqual(a.pushEvent.at(-1).payload, { ids: ["10"], from: "1", to: "1", before_id: "12" })
  a.reply()

  // Over the dragged row itself, or just before the next one, nothing would change.
  fire(a, ten, "dragstart")
  fire(a, ten, "drop", 15)
  fire(a, ten, "dragstart")
  fire(a, eleven, "drop", 25)
  assert.equal(a.pushEvent.length, 1)
  a.unmount()
})

test("a list without reorder takes a drop at its end, and its own items not at all", () => {
  const html = fixture.replace(" data-reorder", "").replace("</div>`", "") +
    `<div id="c" phx-hook="LanternSortable" data-key="3" data-group="board"><i data-part="item" data-id="20">x</i></div>`
  const a = mountHook(LanternSortable, html, { rootId: "a" })
  fire(a, item(a, "20"), "dragstart")
  assert.equal(fire(a, item(a, "10"), "dragover").defaultPrevented, false)
  const c = Object.assign(Object.create(LanternSortable), { el: a.document.getElementById("c") })
  c.mounted()
  fire(a, item(a, "20"), "dragstart")
  fire(a, item(a, "11"), "drop", -5)
  assert.equal(a.pushEvent.at(-1).payload.before_id, null)
  a.reply()
  fire(a, item(a, "10"), "dragstart")
  fire(a, item(a, "11"), "drop", -5)
  assert.equal(a.pushEvent.length, 1)
  c.destroyed()
  a.unmount()
})

test("drags from another group are refused", () => {
  const html = fixture.replace('id="b" phx-hook="LanternSortable" data-key="2" data-group="board"', 'id="b" phx-hook="LanternSortable" data-key="2" data-group="other"')
  const a = mountHook(LanternSortable, html, { rootId: "a" })
  const b = Object.create(LanternSortable)
  Object.assign(b, { el: a.document.getElementById("b"), pushEvent: () => assert.fail("pushed") })
  b.mounted()
  fire(a, a.document.querySelector('[data-id="10"]'), "dragstart")
  assert.equal(fire(a, b.el, "dragover").defaultPrevented, false)
  fire(a, b.el, "drop")
  a.unmount()
})

// The keyboard way of the same moves: the APG rearrangeable listbox keys.
const board = `
  <div id="a" phx-hook="LanternSortable" data-key="1" data-group="board" data-event="drop" data-reorder>
    <div data-part="item" data-id="10" tabindex="0">ten</div>
    <div data-part="item" data-id="11" tabindex="0"><button id="b11">edit</button><input value="x"></div>
    <div data-part="item" data-id="12" tabindex="0">twelve</div>
  </div>
  <div id="c" phx-hook="LanternSortable" data-key="2" data-group="board" data-event="put" phx-target="#t"></div>`

const item = (ctx, id) => ctx.document.querySelector(`[data-id="${id}"]`)

test("Alt+Up and Alt+Down move the focused row one step", () => {
  const a = mountHook(LanternSortable, board, { rootId: "a" })
  // The server answers each and changes nothing.
  const press = (id, key) => {
    const event = keydown(item(a, id), key, { altKey: true })
    a.reply()
    return event
  }

  assert.equal(press("11", "ArrowUp").defaultPrevented, true)
  assert.equal(a.pushEvent.at(-1).payload.before_id, "10")
  press("10", "ArrowDown")
  assert.equal(a.pushEvent.at(-1).payload.before_id, "12")
  press("11", "ArrowDown")
  assert.deepEqual(a.pushEvent.at(-1), {
    event: "drop",
    payload: { ids: ["11"], from: "1", to: "1", before_id: null },
  })

  // At an end, and without Alt, nothing is sent.
  press("10", "ArrowUp")
  press("12", "ArrowDown")
  keydown(item(a, "11"), "ArrowUp")
  assert.equal(a.pushEvent.length, 3)
  // Typing keeps its own Alt+arrows.
  assert.equal(keydown(item(a, "11").querySelector("input"), "ArrowUp", { altKey: true }).defaultPrevented, false)
  a.unmount()
})

test("Alt+Right moves to the next list, with its event and target, and focus follows", () => {
  const a = mountHook(LanternSortable, board, { rootId: "a" })
  a.document.getElementById("b11").focus()
  keydown(a.document.getElementById("b11"), "ArrowRight", { altKey: true })
  assert.deepEqual(a.pushEventTo, [
    { target: "#t", event: "put", payload: { ids: ["11"], from: "1", to: "2", before_id: null } },
  ])
  // The button in the copy has the focus; the copy has no ids.
  assert.equal(a.document.activeElement.textContent, "edit")
  assert.equal(a.document.activeElement.closest("[phx-hook]").id, "c")
  assert.equal(a.document.querySelectorAll("#b11").length, 1)
  a.reply()
  assert.equal(a.document.activeElement.id, "b11")
  // There is no list to the left of the first one.
  keydown(item(a, "10"), "ArrowLeft", { altKey: true })
  assert.equal(a.pushEventTo.length, 1)
  a.unmount()
})

test("without reorder, Alt+Up does nothing", () => {
  const a = mountHook(LanternSortable, board.replace(" data-reorder", ""), { rootId: "a" })
  keydown(item(a, "11"), "ArrowUp", { altKey: true })
  assert.equal(a.pushEvent.length, 0)
  a.unmount()
})

// A board under the real LiveView client. The server takes a card unless the rule refuses it.
async function board3({ refuse = () => false, archive } = {}) {
  const state = { todo: ["1", "2"], doing: ["3"], done: [] }
  const attrs = { doing: "", done: 'data-accepts="doing"', todo: "" }
  const events = []
  const put = (id, to, before) => {
    for (const key in state) state[key] = state[key].filter((other) => other !== id)
    const at = state[to].indexOf(before)
    state[to].splice(at < 0 ? state[to].length : at, 0, id)
  }
  const page = await live({
    hooks: { LanternSortable },
    render: () => Object.keys(state).map((key) => [
      `<div id="${key}" phx-hook="LanternSortable" data-key="${key}" data-group="k" data-event="move" data-reorder ${attrs[key]} aria-label="${key} list"><ul>`,
      state[key].map((id) => `<li id="c${id}" data-part="item" data-id="${id}" tabindex="0" draggable="true">card ${id}</li>`).join(""),
      `</ul><span data-part="status" data-moved="%{item} moved to %{list}, %{at} of %{of}" data-same="%{item} stays in %{list}, %{at} of %{of}" data-gone="%{item} moved to %{list}"></span></div>`,
    ]),
    handle: (_event, value) => {
      events.push(value)
      if (!refuse(value)) value.ids.forEach((id) => put(id, value.to, value.before_id))
      if (archive) state[archive] = []
    },
  })
  // What a person sees, and no hidden leftovers under it.
  const shown = () => Object.fromEntries(Object.keys(state).map((key) => [
    key,
    [...page.document.querySelectorAll(`#${key} [data-part="item"]:not([data-away])`)].map((li) => li.dataset.id),
  ]))
  const clean = () => page.document.querySelectorAll("[data-away], [data-stand-in], [data-part=gap]").length === 0
  const card = (id) => page.document.querySelector(`[data-id="${id}"]:not([data-away])`)
  const press = (id, key) => { card(id).focus(); keydown(card(id), key, { altKey: true }) }
  const said = () => [...page.document.querySelectorAll("[data-part=status]")].map((el) => el.textContent).filter(Boolean)
  return { ...page, page, state, events, put, shown, clean, card, press, said }
}

test("a card moves at once, and is the server's own card after the answer", async () => {
  const b = await board3()
  b.press("1", "ArrowRight")
  assert.deepEqual(b.shown(), { todo: ["2"], doing: ["3", "1"], done: [] })
  assert.equal(b.document.activeElement, b.card("1"))
  await b.page.answer()
  assert.deepEqual(b.shown(), { todo: ["2"], doing: ["3", "1"], done: [] })
  assert.ok(b.clean())
  assert.equal(b.document.activeElement.id, "c1")
  assert.deepEqual(b.said(), ["card 1 moved to doing list, 2 of 2"])
  await b.page.close()
})

test("a refused move goes back, and says so", async () => {
  const b = await board3({ refuse: () => true })
  b.press("1", "ArrowRight")
  await b.page.answer()
  assert.deepEqual(b.shown(), b.state)
  assert.deepEqual(b.shown().todo, ["1", "2"])
  assert.ok(b.clean())
  assert.equal(b.document.activeElement.id, "c1")
  assert.deepEqual(b.said(), ["card 1 stays in todo list, 1 of 2"])
  await b.page.close()
})

test("somebody else moves the card while a refused move waits: their place stays", async () => {
  const b = await board3({ refuse: () => true })
  b.press("1", "ArrowRight")
  b.put("1", "done")
  await b.page.patch()
  await b.page.answer()
  assert.deepEqual(b.shown(), { todo: ["2"], doing: ["3"], done: ["1"] })
  assert.ok(b.clean())
  await b.page.close()
})

test("two quick moves of one card, both refused, leave it where the server has it", async () => {
  const b = await board3({ refuse: () => true })
  b.press("1", "ArrowRight")
  b.press("1", "ArrowRight")
  assert.deepEqual(b.shown(), { todo: ["2"], doing: ["3"], done: ["1"] })
  assert.deepEqual(b.events, [])
  await b.page.answer()
  await b.page.answer()
  assert.deepEqual(b.events.map(({ from, to }) => [from, to]), [["todo", "doing"], ["doing", "done"]])
  assert.deepEqual(b.shown(), { todo: ["1", "2"], doing: ["3"], done: [] })
  assert.ok(b.clean())
  await b.page.close()
})

test("a card does not jump back when its move is answered before a later one", async () => {
  const b = await board3()
  b.press("1", "ArrowRight")
  b.press("2", "ArrowRight")
  const after = { todo: [], doing: ["3", "1", "2"], done: [] }
  assert.deepEqual(b.shown(), after)
  await b.page.answer()
  assert.deepEqual(b.shown(), after)
  await b.page.answer()
  assert.deepEqual(b.shown(), after)
  assert.ok(b.clean())
  await b.page.close()
})

test("a patch while a move waits keeps the move on the screen", async () => {
  const b = await board3()
  b.press("1", "ArrowRight")
  b.put("9", "doing", "3")
  await b.page.patch()
  assert.deepEqual(b.shown(), { todo: ["2"], doing: ["9", "3", "1"], done: [] })
  assert.equal(b.document.activeElement, b.card("1"))
  await b.page.close()
})

test("a lost connection shows the server's order, and moves nothing until it is back", async () => {
  const b = await board3()
  b.press("1", "ArrowRight")
  await b.page.drop()
  assert.deepEqual(b.shown(), b.state)
  assert.ok(b.clean())
  b.press("2", "ArrowRight")
  assert.deepEqual(b.shown(), b.state)
  await b.page.close()
})

test("a card that leaves the page is said to go to its list", async () => {
  const b = await board3({ archive: "done" })
  b.press("3", "ArrowRight")
  await b.page.answer()
  assert.deepEqual(b.shown().done, [])
  assert.deepEqual(b.said(), ["card 3 moved to done list"])
  await b.page.close()
})

test("a drag shows the gap where the card lands and which lists refuse it", async () => {
  const b = await board3()
  const list = (id) => b.document.getElementById(id)
  fire(b, b.card("1"), "dragstart")
  assert.ok(list("done").hasAttribute("data-refuses"))
  assert.equal(list("doing").hasAttribute("data-refuses"), false)
  assert.equal(list("todo").hasAttribute("data-refuses"), false)
  assert.equal(fire(b, list("done"), "dragover").dataTransfer.dropEffect, "none")

  b.card("3").getBoundingClientRect = () => ({ top: 0, height: 20, left: 0, width: 50 })
  assert.equal(fire(b, b.card("3"), "dragover", 5).dataTransfer.dropEffect, "move")
  const gap = () => b.document.querySelector("[data-part=gap]")
  assert.equal(gap().nextElementSibling, b.card("3"))
  fire(b, b.card("3"), "dragover", 15)
  assert.equal(gap().previousElementSibling, b.card("3"))

  fire(b, b.card("3"), "drop", 15)
  assert.equal(gap(), null)
  assert.equal(b.document.querySelectorAll("[data-refuses], [data-dragging], [data-drop-active]").length, 0)
  assert.deepEqual(b.shown().doing, ["3", "1"])
  await b.page.close()
})

test("a card dropped where it was sends nothing", async () => {
  const b = await board3()
  fire(b, b.card("1"), "dragstart")
  fire(b, b.card("1"), "dragover", -5)
  assert.equal(b.document.querySelector("[data-part=gap]"), null)
  fire(b, b.card("1"), "drop", -5)
  assert.equal(b.page.waiting(), 0)
  await b.page.close()
})

test("a list only takes from the lists it accepts, also by keyboard", async () => {
  const b = await board3()
  b.document.getElementById("doing").dataset.accepts = ""
  b.press("1", "ArrowRight")
  assert.equal(b.page.waiting(), 0)
  b.document.getElementById("done").dataset.accepts = "todo"
  b.press("1", "ArrowRight")
  assert.deepEqual(b.shown(), { todo: ["2"], doing: ["3"], done: ["1"] })
  await b.page.close()
})

test("a finger that stays picks a card up; one that moves scrolls the page", async () => {
  const b = await board3()
  // jsdom has no layout: the finger is over "doing" from the start.
  b.document.elementFromPoint = () => b.document.querySelector("#doing ul")
  const touch = (type, y) => {
    const event = new b.window.Event(type, { bubbles: true, cancelable: true })
    event.touches = type === "touchend" ? [] : [{ clientX: 5, clientY: y }]
    b.document.getElementById("c1").dispatchEvent(event)
    return event
  }
  touch("touchstart", 100)
  assert.equal(touch("touchmove", 130).defaultPrevented, false)
  await new Promise((resolve) => setTimeout(resolve, 300))
  assert.equal(b.document.querySelector("[data-part=held]"), null)
  touch("touchend")

  touch("touchstart", 100)
  await new Promise((resolve) => setTimeout(resolve, 300))
  assert.ok(b.document.querySelector("[data-part=held]"))
  assert.equal(touch("touchmove", 130).defaultPrevented, true)
  assert.equal(b.document.querySelector("[data-part=gap]").closest("[phx-hook]").id, "doing")
  // The browser's own long press stays out.
  assert.equal(fire(b, b.card("1"), "dragstart").defaultPrevented, true)
  touch("touchend")
  assert.equal(b.document.querySelector("[data-part=held]"), null)
  assert.deepEqual(b.shown().doing, ["3", "1"])
  assert.equal(b.page.waiting(), 1)
  await b.page.close()
})

test("the up and down buttons of an item move it like the keys, and stop at the ends", () => {
  const ctx = mountHook(LanternSortable, fixture.replace(">ten<", `>ten <button data-step="-1"></button><button data-step="1"></button><`), { rootId: "a" })
  const [up, down] = ctx.document.querySelectorAll("[data-step]")
  up.click()
  assert.deepEqual(ctx.pushEvent, [])
  down.click()
  assert.deepEqual(ctx.pushEvent.at(-1).payload, { ids: ["10"], from: "1", to: "1", before_id: "12" })
  ctx.reply()
  ctx.unmount()
})
