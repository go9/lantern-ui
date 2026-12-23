import assert from "node:assert/strict"
import { afterEach, test } from "node:test"
import { mountHook } from "./helpers/dom.mjs"
import { LanternBoard } from "../../assets/js/hooks/board.js"
import { LanternSortable } from "../../assets/js/hooks/sortable.js"

let ctx, pushed, hooks
afterEach(() => {
  hooks.forEach((hook) => hook.destroyed())
  ctx.unmount()
})

const card = (id, attrs = 'draggable="true"') =>
  `<li class="lui-board-card" id="c${id}" data-part="item" data-id="${id}" ${attrs}><a href="#${id}" data-part="main">Card ${id}</a></li>`
const column = (key, cards, attrs = "") => `<section><header><h3>${key}</h3><span data-part="count">${cards.length}</span></header>
  <div id="b-${key}" phx-hook="LanternSortable" data-key="${key}" data-group="b" data-event="move" aria-label="${key}" ${attrs}>
  <span data-part="status" data-moved="%{item} to %{list}" data-same="" data-gone=""></span><ol>${cards.join("")}</ol></div></section>`

// jsdom does not scroll.
const quiet = () => (window.Element.prototype.scrollIntoView = window.Element.prototype.scrollTo = () => {})

function mount() {
  ctx = mountHook({ ...LanternBoard, mounted() { quiet(); LanternBoard.mounted.call(this) } }, `<div class="lui-board"><nav></nav><div data-part="columns">
    ${column("new", [card(1), card(2), card(3, "data-locked")])}${column("busy", [])}${column("done", [card(4)], 'data-accepts="new" data-shortcut="d"')}</div></div>`)
  pushed = []
  hooks = [...ctx.el.querySelectorAll('[phx-hook="LanternSortable"]')].map((el) => {
    const hook = Object.assign(Object.create(LanternSortable), { el, pushEvent: (event, payload) => pushed.push([event, payload]) })
    hook.mounted()
    return hook
  })
}
const main = (id) => ctx.el.querySelector(`#c${id} a`)
const press = (id, key, more = {}) => {
  main(id).focus()
  const event = new ctx.window.KeyboardEvent("keydown", { key, bubbles: true, cancelable: true, ...more })
  main(id).dispatchEvent(event)
  return document.activeElement.textContent
}

test("arrow keys go from card to card, past empty columns", () => {
  mount()
  assert.equal(press(1, "ArrowDown"), "Card 2")
  assert.equal(press(2, "ArrowUp"), "Card 1")
  assert.equal(press(1, "ArrowUp"), "Card 1")
  assert.equal(press(3, "ArrowRight"), "Card 4")
  assert.equal(press(4, "ArrowLeft"), "Card 1")
  assert.deepEqual(pushed, [])
})

test("a letter sends the card to its column, when that takes it and the card may move", () => {
  mount()
  let heard = 0
  document.addEventListener("keydown", () => heard++)
  press(3, "d")
  press(4, "d")
  assert.deepEqual(pushed, [])
  assert.equal(heard, 2)
  press(2, "d", { metaKey: true })
  assert.deepEqual(pushed, [])
  press(2, "d")
  assert.deepEqual(pushed, [["move", { ids: ["2"], from: "new", to: "done", before_id: null }]])
  assert.equal(heard, 3)
})

test("the row of a phone names the columns and follows a patch", () => {
  mount()
  const names = () => [...ctx.el.querySelectorAll("nav button")].map((b) => b.textContent)
  assert.deepEqual(names(), ["new 3", "busy 0", "done 1"])
  ctx.el.querySelector("section:last-child").remove()
  ctx.el.querySelector('[data-part="count"]').textContent = "2"
  ctx.hook.updated()
  assert.deepEqual(names(), ["new 2", "busy 0"])
  assert.equal(ctx.el.querySelectorAll("nav [aria-current]").length, 1)
})
