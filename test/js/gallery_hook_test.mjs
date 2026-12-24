import assert from "node:assert/strict"
import { afterEach, test } from "node:test"
import { keydown, mountHook } from "./helpers/dom.mjs"
import { LanternGallery } from "../../assets/js/hooks/gallery.js"

let ctx
const $ = (s) => ctx.document.querySelector(s)
const $$ = (s) => [...ctx.document.querySelectorAll(s)]
const current = () => $$("[data-to]").findIndex((el) => el.getAttribute("aria-current") === "true")
const front = () => $$(".lui-gallery > .lui-gallery-row > li").findIndex((el) => el.hasAttribute("data-front"))
const link = (n) => $$(".lui-gallery > .lui-gallery-row a")[n]

afterEach(() => ctx.unmount())

// jsdom has no layout and no dialog. Pictures of 100px, side by side, in a row of 100px.
function mount({ count = 4, rtl = false, start = "" } = {}) {
  const place = new WeakMap()
  ctx = mountHook({
    mounted() {
      const proto = window.HTMLElement.prototype
      proto.getBoundingClientRect = function () {
        const row = this.closest(".lui-gallery-row")
        const at = this === row ? 0 : [...row.children].indexOf(this) * 100 - (place.get(row) || 0)
        return { left: at, width: 100 }
      }
      Object.defineProperty(proto, "scrollLeft", { configurable: true, get() { return place.get(this) || 0 } })
      proto.scrollTo = function ({ left }) {
        place.set(this, left)
        this.dispatchEvent(new window.Event("scroll"))
      }
      const large = this.el.querySelector("dialog")
      large.showModal = () => { large.open = true }
      large.close = () => { large.open = false; large.dispatchEvent(new window.Event("close")) }
      if (rtl) this.el.querySelector(".lui-gallery-row").style.direction = "rtl"
      Object.setPrototypeOf(this, Object.assign(Object.create(LanternGallery), LanternGallery))
      LanternGallery.mounted.call(this)
    },
  }, `<section class="lui-gallery" ${start}><ul class="lui-gallery-row">${Array.from({ length: count }, (_, i) => `<li><figure><a href="/${i}.png"><picture><source srcset="/s${i}.png"><img src="/${i}.png" alt="P${i}" loading="lazy"></picture></a><figcaption>C${i}</figcaption></figure></li>`).join("")}</ul>
    <div class="lui-gallery-strip"><button data-dir="prev"></button><div>${"<button data-to></button>".repeat(count)}</div><button data-dir="next"></button></div>
    <dialog><button data-close></button><button data-dir="prev"></button><button data-dir="next"></button></dialog></section>`)
}
const swipe = (row, left) => row.scrollTo({ left })
const off = (dir) => $$(`[data-dir="${dir}"]`).map((el) => el.getAttribute("aria-disabled"))

test("the buttons go one picture on and back, and stop at the ends", () => {
  mount({ count: 3 })
  assert.deepEqual([current(), front(), off("prev"), off("next")], [0, 0, ["true", "true"], ["false", "false"]])
  $('[data-dir="next"]').click()
  $('[data-dir="next"]').click()
  $('[data-dir="next"]').click()
  assert.deepEqual([current(), front(), off("next")], [2, 2, ["true", "true"]])
  $('[data-dir="prev"]').click()
  assert.equal(current(), 1)
})

test("a row that begins with tall pictures opens at the second, once it can be seen", () => {
  let look
  globalThis.ResizeObserver = class {
    constructor(fn) { look = fn }
    observe() {}
    disconnect() { look = null }
  }
  mount({ start: 'data-start="1"' })
  const row = $(".lui-gallery-row")
  look() // in a closed tab: no width yet
  assert.equal(row.scrollLeft, 0)
  swipe(row, 5) // the browser snaps to the first one by itself
  Object.defineProperty(row, "clientWidth", { value: 100 })
  look()
  assert.deepEqual([row.scrollLeft, current(), front(), look], [100, 1, 1, null])
  delete globalThis.ResizeObserver
})

test("a small picture brings its large one forward, and a swipe marks what is in the middle", () => {
  mount()
  $$("[data-to]")[2].click()
  assert.equal(front(), 2)
  swipe($(".lui-gallery-row"), 90)
  assert.equal(current(), 1)
})

test("what it passes on the way is not in front; when the glide ends early, that one is", () => {
  mount()
  const row = $(".lui-gallery-row")
  row.scrollTo = () => {} // glides, and has not moved yet
  $$("[data-to]")[3].click()
  row.dispatchEvent(new ctx.window.Event("scroll"))
  assert.equal(current(), 3)
  row.dispatchEvent(new ctx.window.Event("scrollend"))
  assert.equal(current(), 0)
})

for (const rtl of [false, true]) {
  test(`arrow keys take the focus along${rtl ? ", right to left" : ""}`, () => {
    mount({ rtl })
    link(0).focus()
    const e = keydown(link(0), rtl ? "ArrowLeft" : "ArrowRight")
    assert.equal(e.defaultPrevented, true)
    assert.equal(front(), 1)
    assert.equal(ctx.document.activeElement, link(1))
    keydown(link(1), "ArrowRight", { metaKey: true })
    keydown(link(1), "a")
    assert.equal(front(), 1)
  })
}

test("a picture behind comes forward; the one in front opens large", () => {
  mount()
  const click = (n, init = {}) => {
    const e = new ctx.window.MouseEvent("click", { bubbles: true, cancelable: true, ...init })
    link(n).querySelector("img").dispatchEvent(e)
    return e
  }
  assert.equal(click(2).defaultPrevented, true)
  assert.deepEqual([front(), !!$("dialog").open], [2, false])
  click(2)
  assert.equal($("dialog").open, true)
  assert.equal($$("dialog li").length, 4)
  assert.equal($("dialog a"), null, "a picture in it opens nothing")
  assert.equal($("dialog figcaption").textContent, "C0")
  $('dialog [data-dir="next"]').click()
  assert.equal(front(), 3)
  $("dialog img").click()
  assert.equal($("dialog").open, true)
  $("[data-close]").click()
  assert.equal($("dialog").open, false)
  assert.equal($("dialog ul"), null)
  assert.equal(ctx.document.activeElement, link(3), "back on the picture people saw last")
})

test("beside the picture closes it, and a click for a new tab is the browser's", () => {
  mount()
  const e = new ctx.window.MouseEvent("click", { bubbles: true, cancelable: true, metaKey: true })
  link(0).dispatchEvent(e)
  assert.equal(e.defaultPrevented, false)
  assert.equal(!!$("dialog").open, false)
  link(0).click()
  $("dialog li").click()
  assert.equal($("dialog").open, false)
})

test("a patch keeps the picture in front, also when one is gone", () => {
  mount()
  $$("[data-to]")[3].click()
  $$("li, [data-to]").forEach((el) => { el.removeAttribute("data-front"); el.removeAttribute("aria-current") })
  ctx.hook.updated()
  assert.deepEqual([front(), current()], [3, 3])
  $("li:last-child").remove()
  ctx.hook.updated()
  assert.equal(front(), 2)
})

test("Escape closes the large view and not the dialog around the gallery", () => {
  mount()
  let around = 0
  const listen = (e) => { if (e.key === "Escape" && !e.defaultPrevented) around += 1 }
  ctx.window.addEventListener("keydown", listen)
  link(0).click()
  const button = $("[data-close]")
  assert.equal(keydown(button, "Escape").defaultPrevented, true)
  assert.deepEqual([$("dialog").open, around], [false, 0])
  assert.equal(ctx.document.activeElement, link(0))
  keydown(link(0), "Escape")
  assert.equal(around, 1, "the next one is for what is around it")
})

test("a gallery that goes away while it is large leaves nothing that takes the key", () => {
  mount()
  link(0).click()
  ctx.hook.destroyed()
  assert.equal(keydown(ctx.document.body, "Escape").defaultPrevented, false)
})

test("only the pictures beside the front one load ahead, and the large view asks for the large files", () => {
  mount({ count: 5 })
  const eager = (row) => [...row.children].map((el) => el.querySelector("img").getAttribute("loading") !== "lazy")
  assert.deepEqual(eager($(".lui-gallery-row")), [true, true, false, false, false])
  $$("[data-to]")[3].click()
  assert.deepEqual(eager($(".lui-gallery-row")), [true, true, true, true, true])
  assert.equal($$("source").length, 5)
  link(3).click()
  assert.equal($$("dialog source").length, 0)
})
