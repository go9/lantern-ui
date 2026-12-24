import assert from "node:assert/strict"
import { test } from "node:test"
import { keydown, mountHook, sleep } from "./helpers/dom.mjs"
import { LanternGantt, fitWindow, ticksOf, zoomWindow } from "../../priv/static/hooks/gantt.js"

const HOUR = 3600
const EPOCH = Date.UTC(2026, 11, 1) / 1000
const NOW = 100 * HOUR

const html = `<div id="g" data-epoch="${EPOCH}" data-now="${NOW}" data-now-text="now" data-zoom-text="zoom in"
    data-on-range="load" data-loaded-from="${50 * HOUR}" data-loaded-to="${NOW}" style="--a:${76 * HOUR};--s:${25 * HOUR};--now:${NOW}">
  <button data-hours="6">6h</button><button data-zoom="in">+</button><button data-zoom="fit">Fit</button>
  <div class="lui-gantt-map" role="slider" tabindex="0"><b></b></div>
  <div class="lui-gantt-axis"><div></div></div>
  <div data-part="track">
    <a class="bar" href="#bar" data-tip="Import">x</a>
    <a class="lui-gantt-pin" id="p1" href="#p1" style="--f:${90 * HOUR}" data-count="2" data-label="2 errors"><span>2</span></a>
    <a class="lui-gantt-pin" id="p2" href="#p2" style="--f:${90.1 * HOUR}" data-count="1" data-label="1 error"><span>1</span></a>
  </div>
  <div id="tip" class="lui-gantt-tip"></div>
</div>`

const gantt = async (fn) => {
  const { ResizeObserver, requestAnimationFrame, cancelAnimationFrame } = globalThis
  Object.assign(globalThis, {
    ResizeObserver: class { observe() {} disconnect() {} },
    requestAnimationFrame: () => 0,
    cancelAnimationFrame() {},
  })
  const h = mountHook({ ...LanternGantt, glide(to) { this.go(to) } }, html)
  Object.defineProperty(h.document.querySelector(".lui-gantt-axis > div"), "clientWidth", { value: 1000 })
  for (const el of h.document.querySelectorAll('[data-part="track"], .lui-gantt-map'))
    el.getBoundingClientRect = () => ({ left: 0, top: 0, right: 1000, bottom: 20, width: 1000, height: 20 })
  h.hook.draw()
  const $ = (sel) => h.document.querySelector(sel)
  const fire = (el, name, init = {}) => {
    const event = new h.window.MouseEvent(name, { bubbles: true, cancelable: true, ...init })
    if (init.pointerId) Object.defineProperty(event, "pointerId", { value: init.pointerId })
    el.dispatchEvent(event)
    return event
  }
  try {
    await fn({ ...h, $, fire, hours: () => [h.hook.view.a / HOUR, h.hook.view.s / HOUR].map((n) => Math.round(n * 100) / 100) })
  } finally {
    h.unmount()
    Object.assign(globalThis, { ResizeObserver, requestAnimationFrame, cancelAnimationFrame })
  }
}

test("the window stays in the history, and zooming keeps the place under the pointer", () => {
  assert.equal(fitWindow({ a: -1e9, s: 10 }, NOW).s, 600, "ten minutes at least")
  const all = fitWindow({ a: -Infinity, s: Infinity }, NOW)
  assert.ok(all.a < 0 && all.a + all.s > NOW && all.s < NOW * 1.07)
  assert.ok(fitWindow({ a: 1e9, s: HOUR }, NOW).a <= NOW)
  const { a, s } = zoomWindow({ a: 100, s: 100 }, 0.5, 0.25)
  assert.equal(a + s * 0.25, 125)
})

test("ticks are at round local times and far enough apart", () => {
  const { at, step } = ticksOf({ a: 0, s: 24 * HOUR }, 1000, EPOCH, 5 * HOUR)
  assert.equal(step, 3 * HOUR)
  assert.ok(at.every((t) => (t - 5 * HOUR) % step === 0))
  assert.ok((step / (24 * HOUR)) * 1000 >= 64)
})

test("buttons and keys zoom, and arrows on the map move", () =>
  gantt(({ $, hours }) => {
    $("[data-hours]").click()
    assert.equal(hours()[1], 6.24)
    assert.equal($("[data-hours]").getAttribute("aria-pressed"), "true")
    keydown($(".bar"), "-")
    assert.equal(hours()[1], 10.4)
    const [before] = hours()
    keydown($(".lui-gantt-map"), "ArrowLeft")
    assert.equal(hours()[0], Math.round((before - 2.6) * 100) / 100)
    assert.ok($(".lui-gantt-map").getAttribute("aria-valuetext"))
    keydown($(".bar"), "0")
    assert.ok(hours()[0] < 0)
  }))

test("a drag moves the window and is no click on the bar", () =>
  gantt(({ $, fire, hours }) => {
    const [a] = hours()
    fire($(".bar"), "pointerdown", { clientX: 100, pointerId: 1 })
    fire($(".bar"), "pointermove", { clientX: 300, pointerId: 1 })
    fire($(".bar"), "pointerup", { clientX: 300, pointerId: 1 })
    assert.equal(hours()[0], a - 5)
    assert.equal(fire($(".bar"), "click").defaultPrevented, true)
    assert.equal(fire($(".bar"), "click").defaultPrevented, false)
  }))

test("two fingers zoom", () =>
  gantt(({ $, fire, hours }) => {
    fire($(".bar"), "pointerdown", { clientX: 400, pointerId: 1 })
    fire($(".bar"), "pointerdown", { clientX: 600, pointerId: 2 })
    fire($(".bar"), "pointermove", { clientX: 800, pointerId: 2 })
    assert.equal(hours()[1], 12.5)
  }))

test("pins that would overlap are one, which zooms in", () =>
  gantt(({ $, fire, hours }) => {
    assert.equal($("#p2").hidden, true)
    assert.equal($("#p1 span").textContent, "3")
    assert.match($("#p1").getAttribute("aria-label"), /^2 errors, 3, zoom in$/)
    assert.equal(fire($("#p1"), "click").defaultPrevented, true)
    assert.equal(hours()[1], 5)
    fire($("#p1"), "click")
    assert.equal($("#p2").hidden, false)
    assert.equal($("#p1 span").textContent, "2")
    assert.equal(fire($("#p1"), "click").defaultPrevented, false, "alone it is a link")
  }))

test("a patch keeps the window, and the end of what is loaded asks for more once", () =>
  gantt(async ({ $, el, hook, hours, pushEvent }) => {
    $("[data-hours]").click()
    const before = hours()
    hook.updated()
    assert.deepEqual(hours(), before)
    await sleep(180)
    assert.equal(pushEvent.length, 0)

    hook.go({ a: 40 * HOUR, s: 10 * HOUR })
    hook.go({ a: 41 * HOUR, s: 10 * HOUR })
    await sleep(180)
    hook.go({ a: 42 * HOUR, s: 10 * HOUR })
    await sleep(180)
    const iso = (hour) => new Date((EPOCH + hour * HOUR) * 1000).toISOString()
    assert.deepEqual(pushEvent, [{ event: "load", payload: { from: iso(31), to: iso(61) } }])
  }))

test("the window stays in time when the first rows say where the history starts", () =>
  gantt(({ hook, el, hours }) => {
    const root = el ?? hook.el
    const [a, s] = hours()
    root.dataset.epoch = EPOCH + 10 * HOUR
    root.dataset.now = NOW - 10 * HOUR
    hook.updated()
    assert.deepEqual(hours(), [a - 10, s])
  }))

test("the map is a slider: arrows, Home and End", () =>
  gantt(({ $, hours }) => {
    const map = $(".lui-gantt-map")
    const end = hours()[0]
    assert.ok(keydown(map, "Home").defaultPrevented)
    assert.ok(hours()[0] <= 0)
    assert.equal(map.getAttribute("aria-valuenow"), "0")
    keydown(map, "ArrowUp")
    assert.ok(hours()[0] > 0)
    keydown(map, "ArrowDown")
    keydown(map, "End")
    assert.ok(Math.abs(hours()[0] - end) < 1)
    assert.equal(keydown($(".bar"), "Home").defaultPrevented, false, "elsewhere the page scrolls")
  }))

test("Escape hides the tooltip, and leaves the dialog around the chart open", () =>
  gantt(({ $, fire, document }) => {
    let heard = 0
    document.addEventListener("keydown", () => heard++)
    fire($(".bar"), "pointerover", { clientX: 5 })
    keydown($(".bar"), "Escape")
    assert.equal($(".bar").hasAttribute("aria-describedby"), false)
    assert.equal(heard, 0)
    keydown($(".bar"), "Escape")
    assert.equal(heard, 1)
  }))

test("one tooltip speaks for the bar under the pointer", () =>
  gantt(({ $, fire }) => {
    fire($(".bar"), "pointerover", { clientX: 5 })
    assert.equal($("#tip").textContent, "Import")
    assert.equal($(".bar").getAttribute("aria-describedby"), "tip")
    fire($(".lui-gantt-map"), "pointerover")
    assert.equal($(".bar").hasAttribute("aria-describedby"), false)
  }))
