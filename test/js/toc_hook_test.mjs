import assert from "node:assert/strict"
import { afterEach, mock, test } from "node:test"
import { mountHook } from "./helpers/dom.mjs"
import { LanternToc } from "../../assets/js/hooks/toc.js"

let ctx, y, tops, observers
const SCREEN = 500
let PAGE = 2000

afterEach(() => {
  ctx.unmount()
  mock.timers.reset()
  delete globalThis.IntersectionObserver
  delete globalThis.ResizeObserver
  delete globalThis.location
  delete globalThis.history
})

// jsdom has no layout. This one is a page of 2000px on a screen of 500px, with headings of 20px.
class Observer {
  constructor(callback, { rootMargin }) {
    Object.assign(this, { callback, line: -parseFloat(rootMargin), alive: true, inside: null })
    observers.push(this)
  }
  observe(target) { this.target = target }
  disconnect() { this.alive = false }
  check() {
    const top = tops[this.target.id] - y
    const inside = top >= this.line
    if (!this.alive || inside === this.inside) return
    this.inside = inside
    const width = this.target.hidden ? 0 : 100
    this.callback([{ target: this.target, intersectionRatio: inside ? 1 : 0, boundingClientRect: { top, width }, rootBounds: { top: this.line } }])
  }
}

const item = (id) => `<li><a href="#${id}">${id}</a></li>`
function mount(places = { a: 100, b: 600, c: 1200, d: 1900, e: 1960 }, { hash = "", page = 2000, at = 0, wait = false } = {}) {
  PAGE = page
  mock.timers.enable({ apis: ["setTimeout"] })
  y = at
  tops = places
  observers = []
  globalThis.IntersectionObserver = Observer
  globalThis.ResizeObserver = class { observe() {} disconnect() {} }
  globalThis.location = { hash }
  globalThis.history = { scrollRestoration: "auto" }
  const ids = Object.keys(places)
  ctx = mountHook({
    mounted() {
      const { document, HTMLElement } = window
      const box = document.documentElement
      Object.defineProperty(document, "scrollingElement", { value: box })
      Object.defineProperties(box, {
        scrollHeight: { value: PAGE }, clientHeight: { value: SCREEN, configurable: true },
        scrollTop: { get: () => y }, scrollTo: { value: ({ top, behavior }) => behavior === "instant" && scroll(top) },
      })
      HTMLElement.prototype.getBoundingClientRect = function () { return { top: (tops[this.id] ?? 0) - y } }
      HTMLElement.prototype.scrollIntoView = function () { scroll(tops[this.id]) }
      Object.setPrototypeOf(this, Object.assign(Object.create(LanternToc), Object.getPrototypeOf(this), LanternToc))
      LanternToc.mounted.call(this)
    },
  }, `<div class="lui-toc"><div><nav class="lui-toc-nav"><details class="lui-toc-list" open><summary></summary>
    <div class="lui-toc-mark"></div><ol>${ids.map(item).join("")}</ol></details></nav>
    <div class="text">${ids.map((id) => `<h2 id="${id}">${id}</h2>`).join("")}</div></div></div>`)
  // The tests change the address themselves.
  ctx.document.addEventListener("click", (e) => e.preventDefault())
  if (!wait) look()
}

const look = () => observers.forEach((observer) => observer.check())
const scroll = (to) => {
  y = Math.max(0, Math.min(to, PAGE - SCREEN))
  look()
}
const links = () => [...ctx.el.querySelectorAll("a")]
const now = () => links().filter((link) => link.getAttribute("aria-current") === "location").map((link) => link.textContent).join()
const press = (id, init = {}) => {
  links().find((link) => link.textContent === id).dispatchEvent(new ctx.window.MouseEvent("click", { bubbles: true, cancelable: true, ...init }))
}
const changeHash = (hash) => {
  globalThis.location.hash = hash
  ctx.window.dispatchEvent(new ctx.window.Event("hashchange"))
}
const patch = () => ctx.document.dispatchEvent(new ctx.window.Event("phx:update"))

test("the mark follows the text, down and up, and also when a jump leaves headings out", () => {
  mount()
  assert.equal(now(), "a") // above the first heading
  scroll(600)
  assert.equal(now(), "b")
  scroll(1200)
  assert.equal(now(), "c")
  scroll(0)
  assert.equal(now(), "a")
})

test("on a page that opens at its top the mark is at the first heading and stays there", () => {
  mount(undefined, { wait: true })
  assert.equal(now(), "a")
  // The observers report one by one, in any order.
  for (const observer of observers.toReversed()) {
    observer.check()
    assert.equal(now(), "a")
  }
})

test("the last headings, which never get to the top, each have their turn", () => {
  mount()
  const seen = []
  for (let to = 0; to <= PAGE; to += 5) {
    scroll(to)
    if (seen.at(-1) !== now()) seen.push(now())
  }
  assert.deepEqual(seen, ["a", "b", "c", "d", "e"])
})

test("a page that does not scroll marks its first heading, or the one people pressed", () => {
  mount({ a: 10, b: 60 }, { page: SCREEN })
  assert.equal(now(), "a")
  press("b")
  mock.timers.tick(1000)
  assert.equal(now(), "b")
})

test("a press marks at once, also before a smooth scroll arrives", () => {
  mount()
  press("c")
  assert.equal(now(), "c")
  scroll(620)
  assert.equal(now(), "c")
  scroll(1200)
  mock.timers.tick(1000)
  assert.equal(now(), "c")
  scroll(600)
  assert.equal(now(), "b")
})

test("a press on a heading near the end keeps the mark until people read on", () => {
  mount()
  press("d")
  scroll(PAGE)
  mock.timers.tick(1000)
  assert.equal(now(), "d")
  scroll(1200)
  scroll(PAGE)
  assert.equal(now(), "e")
})

test("a smooth scroll that people stop does not keep the mark", () => {
  mount()
  press("c")
  scroll(620)
  mock.timers.tick(1000)
  assert.equal(now(), "b")
})

test("a press closes the row; one that opens a new window does not", () => {
  mount()
  const row = ctx.el.querySelector("details")
  press("c", { metaKey: true })
  assert.equal(row.open, true)
  assert.equal(now(), "a")
  press("c")
  assert.equal(row.open, false)
})

test("the back button: the browser's place counts", () => {
  mount()
  scroll(1200)
  changeHash("#a") // it was pressed long before
  assert.equal(now(), "c")
})

test("the back button in LiveView, where the browser stays where it is, goes to the heading", () => {
  mount()
  globalThis.history.scrollRestoration = "manual"
  scroll(PAGE)
  changeHash("#b")
  assert.equal(y, 600)
  assert.equal(now(), "b")
  changeHash("")
  assert.equal(y, 0)
  // Where LiveView knows the place that people left, they are back there.
  globalThis.history.state = { scroll: 1250 }
  changeHash("#b")
  assert.equal(y, 1250)
  assert.equal(now(), "c")
})

test("a window of another height moves the lines", () => {
  mount()
  const box = ctx.document.documentElement
  scroll(PAGE)
  assert.equal(now(), "e")
  Object.defineProperty(box, "clientHeight", { value: 1000, configurable: true })
  ctx.window.dispatchEvent(new ctx.window.Event("resize"))
  scroll(0)
  scroll(PAGE - 1000)
  assert.equal(now(), "e")
})

test("a page opened at a heading near the end marks it", () => {
  mount(undefined, { hash: "#d", at: PAGE - SCREEN })
  assert.equal(now(), "d")
})

test("a heading that a patch adds gets its turn, and a patch keeps the mark", () => {
  mount()
  scroll(1200)
  links()[2].removeAttribute("aria-current") // the server does not know it
  tops.new = 1300
  links()[2].parentElement.insertAdjacentHTML("afterend", item("new"))
  ctx.document.getElementById("c").insertAdjacentHTML("afterend", `<h2 id="new"></h2>`)
  patch()
  assert.equal(now(), "c")
  look()
  scroll(1300)
  assert.equal(now(), "new")
})

test("a heading that a patch replaces is followed again", () => {
  mount()
  const old = ctx.document.getElementById("b")
  old.replaceWith(old.cloneNode())
  patch()
  scroll(600)
  assert.equal(now(), "b")
})

test("a patch that changes nothing here starts no new observers", () => {
  mount()
  patch()
  assert.equal(observers.length, 5)
})

test("a heading in a closed tab, and a link without a heading, are left out", () => {
  mount()
  ctx.document.getElementById("b").hidden = true
  links()[2].setAttribute("href", "#gone")
  patch()
  look()
  scroll(1200)
  assert.equal(now(), "a")
})

test("nothing is left after it goes", () => {
  mount()
  ctx.hook.destroyed()
  assert.ok(observers.every((observer) => !observer.alive))
  changeHash("#b")
  patch()
  assert.equal(now(), "a")
})

test("a list that starts near the top of the page stays where it starts; one that starts lower goes up", () => {
  const top = () => ctx.el.querySelector(".lui-toc-nav").style.getPropertyValue("--lui-toc-top")
  mount()
  assert.equal(top(), "0px")
  ctx.el.getBoundingClientRect = () => ({ top: 120 - y })
  ctx.hook.observe()
  assert.equal(top(), "120px")
  scroll(900)
  ctx.hook.observe()
  assert.equal(top(), "120px", "the same after people scrolled")
  ctx.el.getBoundingClientRect = () => ({ top: 300 - y })
  ctx.hook.observe()
  assert.equal(top(), "0px")
})
