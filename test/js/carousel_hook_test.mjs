import assert from "node:assert/strict"
import { afterEach, mock, test } from "node:test"
import { keydown, mountHook, press } from "./helpers/dom.mjs"
import { LanternCarousel } from "../../assets/js/hooks/carousel.js"

let ctx, at, box
const $ = (s) => ctx.document.querySelector(s)
const button = (dir) => $(`[data-dir="${dir}"]`)
const isOff = (dir) => button(dir).getAttribute("aria-disabled") === "true"

afterEach(() => {
  ctx.unmount()
  delete globalThis.ResizeObserver
  delete globalThis.IntersectionObserver
  mock.timers.reset()
})

// jsdom has no layout. Items of 200px with a gap of 20px, in a box that shows `width`.
function mount({ width = 500, count = 6, card = (i) => `<a href="#">${i}</a>`, rtl = false, play = false } = {}) {
  mock.timers.reset()
  mock.timers.enable({ apis: ["setTimeout"] })
  at = 0
  box = width
  globalThis.ResizeObserver = class { observe() {} disconnect() {} }
  globalThis.IntersectionObserver = class { observe() {} disconnect() {} }
  const items = Array.from({ length: count }, (_, i) => `<li>${card(i)}</li>`).join("")
  ctx = mountHook({
    mounted() {
      window.matchMedia = () => ({ matches: false })
      const row = this.el.querySelector(".lui-carousel-row"), max = () => Math.max(0, row.children.length * 220 - 20 - box)
      if (rtl) row.style.direction = "rtl"
      const sign = rtl ? -1 : 1
      Object.defineProperties(row, {
        scrollLeft: { get: () => sign * at, set: (to) => { at = sign * to; row.dispatchEvent(new window.Event("scroll")) } }, scrollWidth: { get: () => max() + box }, clientWidth: { get: () => box },
        scrollBy: { value: ({ left }) => {
          at = Math.min(max(), Math.max(0, at + sign * left))
          row.dispatchEvent(new window.Event("scroll"))
        } },
      })
      const rect = (from, width) => rtl ? { right: box - from, left: box - from - width, width } : { left: from, right: from + width, width }
      row.getBoundingClientRect = () => rect(0, box)
      ;[...row.children].forEach((li, i) => { li.getBoundingClientRect = () => rect(i * 220 - at, 200) })
      Object.setPrototypeOf(this, Object.assign(Object.create(LanternCarousel), LanternCarousel))
      LanternCarousel.mounted.call(this)
    },
  }, `<section class="lui-carousel"><div class="lui-carousel-nav" hidden>
    <button type="button" data-dir="prev"><i></i></button><button type="button" data-dir="next"><i></i></button></div>
    <ul class="lui-carousel-row">${items}</ul>
    ${play ? `<div class="lui-carousel-marks">${"<button data-to><i></i></button>".repeat(count)}</div>` : ""}</section>`)
}

test("the buttons show only when the row scrolls, also after the box changed its size", () => {
  mount({ count: 2 })
  assert.equal($(".lui-carousel-nav").hidden, true)
  box = 300
  ctx.hook.sync()
  assert.equal($(".lui-carousel-nav").hidden, false)
})

for (const rtl of [false, true]) {
  test(`next starts with the first item that was cut, and previous shows the one before in full${rtl ? ", right to left" : ""}`, () => {
    mount({ rtl })
    assert.deepEqual([isOff("prev"), isOff("next")], [true, false])
    button("next").querySelector("i").dispatchEvent(new ctx.window.MouseEvent("click", { bubbles: true }))
    assert.equal(at, 440, "0 and 1 were whole, 2 was cut")
    button("next").click()
    assert.equal(at, 800, "the end")
    assert.deepEqual([isOff("prev"), isOff("next")], [false, true])
    button("prev").click()
    assert.equal(at, 440, "3 was cut at the start and is now whole at the end: 660 to 860 in 440 to 940")
    button("prev").click()
    assert.equal(at, 0)
  })
}

test("an item wider than the box is passed one at a time", () => {
  mount({ width: 150 })
  button("next").click()
  assert.equal(at, 220)
  button("prev").click()
  assert.equal(at, 0)
})

test("Enter and Space work, and the button keeps the focus when it reaches the end", () => {
  mount({ count: 3 })
  press(button("next"), "Enter")
  assert.equal(at, 140)
  assert.equal(isOff("next"), true)
  assert.equal(ctx.document.activeElement, button("next"))
  press(button("next"), " ")
  assert.equal(at, 140)
})

test("Tab to an item that is cut brings all of it in view; one that is whole stays where it is", () => {
  mount()
  const link = (i) => $("ul").children[i].firstElementChild
  link(1).focus()
  assert.equal(at, 0)
  link(2).focus()
  assert.equal(at, 440)
  link(1).focus()
  assert.equal(at, 220)
})

test("the row is a Tab stop only when it scrolls and has nothing to land on", () => {
  mount()
  assert.equal($("ul").hasAttribute("tabindex"), false)
  ctx.unmount()
  mount({ card: (i) => `Quote ${i}` })
  assert.equal($("ul").tabIndex, 0)
  ctx.hook.sync()
  assert.equal($("ul").tabIndex, 0, "its own tabindex is no reason to take it away")
  box = 5000
  ctx.hook.sync()
  assert.equal($("ul").hasAttribute("tabindex"), false)
})

test("a patch puts back what the server wrote, and the buttons stay", () => {
  mount()
  button("next").click()
  $(".lui-carousel-nav").hidden = true
  button("prev").removeAttribute("aria-disabled")
  $("ul").lastElementChild.remove()
  ctx.hook.updated()
  assert.equal($(".lui-carousel-nav").hidden, false)
  assert.equal(at, 440, "people stay where they were")
  assert.equal(isOff("prev"), false)
})

const marked = () => [...ctx.document.querySelectorAll("[data-to]")].findIndex((el) => el.hasAttribute("aria-current"))
const full = () => ctx.document.querySelector("[aria-current] i").dispatchEvent(new ctx.window.Event("animationend", { bubbles: true }))

test("when the clock is full the next item comes, and after the last one the first", () => {
  mount({ width: 200, count: 3, play: true })
  const seen = [marked()]
  for (let i = 0; i < 3; i++) { full(); mock.timers.tick(1000); seen.push(marked()) }
  assert.deepEqual([seen, at], [[0, 1, 2, 0], 0])
  $("li").dispatchEvent(new ctx.window.Event("animationend", { bubbles: true }))
  assert.equal(at, 0, "an animation in a card is no clock")
})

test("a mark goes to its item, and a swipe moves the mark", () => {
  mount({ width: 200, count: 4, play: true })
  ctx.document.querySelectorAll("[data-to]")[2].click()
  assert.deepEqual([at, marked()], [440, 2])
  mock.timers.tick(1000)
  $("ul").scrollLeft = 230
  assert.equal(marked(), 1)
})

for (const rtl of [false, true]) {
  test(`arrow keys go one item on and back${rtl ? ", right to left" : ""}, and stay with a field`, () => {
    mount({ rtl, card: (i) => `<a href="#">${i}</a><input>` })
    const [back, on] = rtl ? ["ArrowRight", "ArrowLeft"] : ["ArrowLeft", "ArrowRight"]
    assert.equal(keydown($("a"), on).defaultPrevented, true)
    assert.equal(at, 220)
    keydown($("a"), back)
    keydown($("a"), back)
    assert.equal(at, 0)
    assert.equal(keydown($("input"), on).defaultPrevented, false)
    assert.equal(at, 0)
  })
}

test("a mouse drags the row on to the next item, and that is no click; a short press is one", () => {
  mount({ width: 200 })
  const row = $("ul"), link = $("a")
  row.setPointerCapture = () => {}
  const mouse = (type, x) => {
    const e = new ctx.window.MouseEvent(type, { clientX: x, bubbles: true, cancelable: true })
    Object.defineProperties(e, { pointerType: { value: "mouse" }, pointerId: { value: 1 } })
    link.dispatchEvent(e)
    return e
  }
  mouse("pointerdown", 100)
  mouse("pointermove", 98)
  mouse("pointerup", 98)
  assert.deepEqual([mouse("click", 98).defaultPrevented, at], [false, 0])

  mouse("pointerdown", 100)
  mouse("pointermove", 40)
  assert.deepEqual([at, row.hasAttribute("data-dragging")], [60, true])
  mouse("pointerup", 40)
  assert.equal(mouse("click", 40).defaultPrevented, true)
  assert.equal(at, 220)
  mock.timers.tick(1000)
  assert.equal(row.hasAttribute("data-dragging"), false)
  assert.equal(mouse("click", 40).defaultPrevented, false)
})
