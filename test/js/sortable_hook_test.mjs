import assert from "node:assert/strict"
import { test } from "node:test"
import { hooks, keydown, mountHook } from "./helpers/dom.mjs"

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
  target.dispatchEvent(ev)
  return ev
}

test("dragging a selected row carries every selected row; landing zone appends", () => {
  const a = mountHook(hooks.LanternSortable, fixture, { rootId: "a" })
  const b = Object.create(hooks.LanternSortable)
  const pushed = []
  Object.assign(b, { el: a.document.getElementById("b"), pushEvent: (e, p) => pushed.push({ e, p }) })
  b.mounted()

  fire(a, a.document.querySelector('[data-id="12"]'), "dragstart")
  const zone = a.document.querySelector('#b [data-part="drop-zone"]')
  assert.equal(fire(a, zone, "dragover").defaultPrevented, true)
  assert.ok(b.el.hasAttribute("data-drop-active"))
  fire(a, zone, "drop")

  assert.deepEqual(pushed, [{ e: "drop", p: { ids: ["11", "12"], from: "1", to: "2", before_id: null } }])
  a.unmount()
})

test("dropping in the top half of a row inserts before it; dragged rows are skipped", () => {
  const a = mountHook(hooks.LanternSortable, fixture, { rootId: "a" })
  const ten = a.document.querySelector('[data-id="10"]')
  ten.getBoundingClientRect = () => ({ top: 0, height: 20 })
  const eleven = a.document.querySelector('[data-id="11"]')
  eleven.getBoundingClientRect = () => ({ top: 20, height: 20 })

  fire(a, ten, "dragstart")
  fire(a, eleven, "dragover", 25)
  assert.equal(eleven.getAttribute("data-drop"), "before")
  fire(a, eleven, "drop", 25)
  assert.deepEqual(a.pushEvent.at(-1).payload, { ids: ["10"], from: "1", to: "1", before_id: "11" })

  // Bottom half of the dragged row itself → before the next row that stays.
  fire(a, ten, "dragstart")
  fire(a, ten, "drop", 15)
  assert.equal(a.pushEvent.at(-1).payload.before_id, "11")
  a.unmount()
})

test("a list without reorder treats a row as the landing zone", () => {
  const html = fixture.replace(" data-reorder", "")
  const a = mountHook(hooks.LanternSortable, html, { rootId: "a" })
  const ten = a.document.querySelector('[data-id="10"]')
  fire(a, ten, "dragstart")
  fire(a, a.document.querySelector('[data-id="11"]'), "drop", 25)
  assert.equal(a.pushEvent.at(-1).payload.before_id, null)
  a.unmount()
})

test("drags from another group are refused", () => {
  const html = fixture.replace('id="b" phx-hook="LanternSortable" data-key="2" data-group="board"', 'id="b" phx-hook="LanternSortable" data-key="2" data-group="other"')
  const a = mountHook(hooks.LanternSortable, html, { rootId: "a" })
  const b = Object.create(hooks.LanternSortable)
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
  const a = mountHook(hooks.LanternSortable, board, { rootId: "a" })
  const press = (id, key) => keydown(item(a, id), key, { altKey: true })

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
  const a = mountHook(hooks.LanternSortable, board, { rootId: "a" })
  keydown(a.document.getElementById("b11"), "ArrowRight", { altKey: true })
  assert.deepEqual(a.pushEventTo, [
    { target: "#t", event: "put", payload: { ids: ["11"], from: "1", to: "2", before_id: null } },
  ])
  // What LiveView does next: the row moves to the other list, then the reply arrives.
  a.document.getElementById("c").appendChild(item(a, "11"))
  a.document.body.focus()
  a.reply()
  assert.equal(a.document.activeElement.id, "b11")
  // There is no list to the left of the first one.
  keydown(item(a, "10"), "ArrowLeft", { altKey: true })
  assert.equal(a.pushEventTo.length, 1)
  a.unmount()
})

test("without reorder, Alt+Up does nothing", () => {
  const a = mountHook(hooks.LanternSortable, board.replace(" data-reorder", ""), { rootId: "a" })
  keydown(item(a, "11"), "ArrowUp", { altKey: true })
  assert.equal(a.pushEvent.length, 0)
  a.unmount()
})
