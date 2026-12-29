import assert from "node:assert/strict"
import { test } from "node:test"
import { keydown, mountHook, sleep } from "./helpers/dom.mjs"
import { LanternGantt, fitWindow, ticksOf, zoomWindow } from "../../priv/static/hooks/gantt.js"
import { clock } from "../../assets/js/ticks.js"

const HOUR = 3600
const EPOCH = Date.UTC(2026, 11, 1) / 1000
const NOW = 100 * HOUR

const html = `<div id="g" data-epoch="${EPOCH}" data-now="${NOW}" data-now-text="now" data-zoom-text="zoom in"
    data-on-range="load" data-loaded-from="${50 * HOUR}" data-loaded-to="${NOW}" style="--a:${76 * HOUR};--s:${25 * HOUR};--now:${NOW}">
  <select class="lui-gantt-range"><option value="other"></option><option value="6">6h</option><option value="24">1d</option>
    <option value="168">7d</option><option value="out">More</option><option value="in">Less</option><option value="fit">Fit</option></select>
  <button data-hours="6">6h</button><button data-zoom="in">+</button><button data-zoom="fit">Fit</button>
  <div class="lui-gantt-map" role="slider" tabindex="0"><b></b></div>
  <div class="lui-gantt-axis"><div></div></div>
  <div data-part="track">
    <a class="bar" href="#bar" data-tip="Import">x</a>
    <a class="lui-gantt-pin" id="p1" href="#p1" style="--f:${90 * HOUR}" data-count="2" data-label="2 errors"><span>2</span></a>
    <a class="lui-gantt-pin" id="p2" href="#p2" style="--f:${90.1 * HOUR}" data-count="1" data-label="1 error"><span>1</span></a>
  </div>
  <ul class="lui-gantt-rows">
    <li class="lui-gantt-row" id="r1" data-open><div class="lui-gantt-title"><span tabindex="-1">One</span></div><button id="yes">Yes</button></li>
    <li class="lui-gantt-row" id="r2"><div class="lui-gantt-title"><button>Two</button></div>
      <button class="lui-gantt-ago" data-last="${20 * HOUR}" hidden></button></li>
  </ul>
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

test("on a phone one select has the ranges and the zoom, and shows the range there is", () =>
  gantt(({ $, hours, window }) => {
    const select = $(".lui-gantt-range")
    const pick = (value) => {
      select.value = value
      select.dispatchEvent(new window.Event("change", { bubbles: true }))
      return hours()[1]
    }
    assert.equal(pick("6"), 6.24)
    assert.equal(select.value, "6")
    assert.ok(pick("out") > 6.24)
    assert.equal(select.value, "other", "a range without a name of its own")
    assert.match(select.options[0].textContent, /^\d+h$/)
    assert.ok(pick("fit") > 100)
  }))

test("a row whose bars are earlier says how long ago, and goes back to them", () =>
  gantt(({ $, hours }) => {
    const button = $(".lui-gantt-ago")
    assert.equal(button.hidden, false)
    assert.match(button.textContent, /3d ago/)
    button.click()
    const [start, length] = hours()
    assert.ok(start < 20 && start + length >= 100, `${start} ${length}`)
    assert.equal(button.hidden, true, "its bars are on screen now")
  }))

test("when a patch takes away what had the focus, the open row gets it", () =>
  gantt(({ $, hook, document }) => {
    const patch = (change) => {
      hook.beforeUpdate()
      change()
      hook.updated()
    }
    $("#yes").focus()
    patch(() => {
      $("#r1").remove()
      $("#r2").toggleAttribute("data-open", true)
    })
    assert.equal(document.activeElement, $("#r2 .lui-gantt-title button"))

    $("#g [data-hours]").focus()
    patch(() => $("#r2").remove())
    assert.equal(document.activeElement, $("#g [data-hours]"), "a focus elsewhere stays")
  }))

test("without an axis it asks and draws nothing, and starts at the last day once there is one", () => {
  const { ResizeObserver, requestAnimationFrame, cancelAnimationFrame } = globalThis
  const seen = []
  Object.assign(globalThis, {
    ResizeObserver: class { observe(el) { seen.push(el) } disconnect() { seen.length = 0 } },
    requestAnimationFrame: () => 0,
    cancelAnimationFrame() {},
  })
  const axis = '<div class="lui-gantt-axis"><div></div></div>'
  const h = mountHook({ ...LanternGantt, glide(to) { this.go(to) } }, html.replace(axis, "").replace("--a:273600;--s:90000", "--a:0;--s:624"))
  try {
    const { hook, document } = h
    hook.tick()
    assert.equal(keydown(document.querySelector("#yes"), "-").defaultPrevented, false, "nothing to zoom")
    assert.equal(hook.asking, undefined)
    assert.deepEqual(seen, [])

    const arrive = () => {
      document.querySelector("#g").insertAdjacentHTML("afterbegin", axis)
      Object.defineProperty(document.querySelector(".lui-gantt-axis > div"), "clientWidth", { value: 1000 })
      hook.updated()
    }
    arrive()
    assert.equal(seen.length, 1)
    assert.ok(Math.abs(hook.view.a / HOUR - 76) < 0.01 && Math.abs(hook.view.s / HOUR - 24.96) < 0.01, JSON.stringify(hook.view))
    assert.equal(document.querySelectorAll(".lui-gantt-axis [data-now]").length, 1)
    hook.zoom("in")
    const { a, s } = hook.view
    hook.updated()
    assert.deepEqual(hook.view, { a, s }, "a patch keeps the window")

    document.querySelector(".lui-gantt-axis").remove()
    hook.updated()
    assert.deepEqual(seen, [])
    document.querySelector("#g").dataset.start = 90 * HOUR
    arrive()
    assert.ok(Math.abs(hook.view.a / HOUR - 90) < 0.01, "`start_at` wins")
  } finally {
    h.unmount()
    Object.assign(globalThis, { ResizeObserver, requestAnimationFrame, cancelAnimationFrame })
  }
})

test("a whole hour is short on a clock of 12 hours, and has its minutes on one of 24", () => {
  const at = new Date(2026, 11, 1, 16).getTime() / 1000
  const el = (lang) => ({ closest: () => ({ lang }) })
  assert.match(clock(el("en"), at, HOUR), /^4\sPM$/)
  assert.match(clock(el("en"), at + 1800, HOUR), /^4:30\sPM$/)
  assert.equal(clock(el("de"), at, HOUR), "16:00")
})
