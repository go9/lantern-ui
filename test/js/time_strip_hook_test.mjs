import assert from "node:assert/strict"
import { test } from "node:test"
import { keydown, mountHook } from "./helpers/dom.mjs"
import { LanternTimeStrip } from "../../priv/static/hooks/time_strip.js"

const FROM = Date.UTC(2026, 11, 1, 12)

const html = `<div id="s" data-from="${FROM}" data-to="${FROM + 100_000}" data-on-range="range">
  <div data-part="run"><button>Write</button><div><b data-part="drag" hidden></b></div></div>
  <div data-part="axis"></div>
</div>`

const strip = async (fn) => {
  const { ResizeObserver } = globalThis
  globalThis.ResizeObserver = class { observe() {} disconnect() {} }
  const h = mountHook(LanternTimeStrip, html)
  const run = h.document.querySelector('[data-part="run"]')
  run.getBoundingClientRect = () => ({ left: 100, width: 1000 })
  Object.defineProperty(run, "clientWidth", { value: 1000 })
  const fire = (el, name, clientX, pointerId = 1) => {
    const event = new h.window.MouseEvent(name, { bubbles: true, cancelable: true, clientX })
    Object.defineProperty(event, "pointerId", { value: pointerId })
    el.dispatchEvent(event)
    return event
  }
  try {
    await fn({ ...h, run, fire, mark: h.document.querySelector('[data-part="drag"]') })
  } finally {
    h.unmount()
    globalThis.ResizeObserver = ResizeObserver
  }
}

test("a drag in either direction sends the part in order, kept inside the strip", () => {
  return strip(({ run, fire, window, pushEvent, mark, reply }) => {
    fire(run, "pointerdown", 600)
    fire(window, "pointermove", 20)
    assert.equal(mark.hidden, false)
    fire(window, "pointerup", 20)
    assert.deepEqual(pushEvent, [
      { event: "range", payload: { from: "2026-12-01T12:00:00.000Z", to: "2026-12-01T12:00:50.000Z" } },
    ])
    assert.equal(mark.hidden, false, "until the server has drawn it")
    reply()
    assert.equal(mark.hidden, true)
  })
})

test("a press is no drag, and the end of a drag no press", () => {
  return strip(({ document, run, fire, window, pushEvent }) => {
    const button = document.querySelector("button")
    let pressed = 0
    button.addEventListener("click", () => pressed++)
    fire(button, "pointerdown", 300)
    fire(window, "pointermove", 304)
    fire(window, "pointerup", 304)
    fire(button, "click", 304)
    assert.deepEqual([pressed, pushEvent.length], [1, 0])
    fire(run, "pointerdown", 300)
    fire(window, "pointermove", 400)
    fire(window, "pointerup", 400)
    fire(button, "click", 400)
    assert.deepEqual([pressed, pushEvent.length], [1, 1])
    fire(button, "pointerdown", 300)
    fire(window, "pointerup", 300)
    fire(button, "click", 300)
    assert.equal(pressed, 2)
  })
})

test("after a drag that ends elsewhere, or that Escape stopped, the next press counts", async () => {
  for (const key of [null, "Escape"]) {
    await strip(async ({ document, run, fire, window }) => {
      const button = document.querySelector("button")
      let pressed = 0
      button.addEventListener("click", () => pressed++)
      fire(run, "pointerdown", 300)
      fire(window, "pointermove", 400)
      if (key) keydown(document.body, key)
      fire(window, "pointerup", 400)
      await new Promise((done) => setTimeout(done))
      fire(button, "click", 0) // Enter: no pointerdown before it.
      assert.equal(pressed, 1)
    })
  }
})

test("Escape, a second finger and a lost connection", () => {
  return strip(({ hook, run, fire, window, document, pushEvent, mark }) => {
    fire(run, "pointerdown", 300)
    fire(run, "pointerdown", 900, 2)
    fire(window, "pointermove", 800, 2)
    assert.equal(mark.hidden, true, "only the first finger counts")
    fire(window, "pointermove", 400)
    keydown(document.body, "Escape")
    fire(window, "pointerup", 400)
    assert.deepEqual([mark.hidden, pushEvent.length], [true, 0])
    fire(run, "pointerdown", 300)
    fire(window, "pointermove", 400)
    hook.disconnected()
    assert.equal(mark.hidden, true)
  })
})

test("seven clock times at the most, with seconds where the time is short", () => {
  return strip(({ hook, el, document }) => {
    hook.updated()
    const labels = () => [...document.querySelectorAll('[data-part="axis"] span')].map((span) => span.textContent)
    assert.ok(labels().length > 2 && labels().length <= 7, String(labels()))
    assert.match(labels()[0], /\d:\d\d:\d\d/)
    el.dataset.to = FROM + 46 * 60_000
    hook.updated()
    assert.ok(labels().length > 2 && labels().length <= 7, String(labels()))
    assert.match(labels()[0], /\d:\d\d(\s|$)/)
    // Midnight is a time here, not a day: the strip is about one run.
    const midnight = new Date(2026, 11, 2).getTime()
    Object.assign(el.dataset, { from: midnight - 600_000, to: midnight + 600_000 })
    hook.updated()
    assert.ok(labels().every((text) => /:/.test(text)), String(labels()))
  })
})
