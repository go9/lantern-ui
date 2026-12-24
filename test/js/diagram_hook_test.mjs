import assert from "node:assert/strict"
import { afterEach, mock, test } from "node:test"
import { JSDOM } from "jsdom"
import { mountHook } from "./helpers/dom.mjs"
import { LanternDiagram, TIME_LIMIT } from "../../assets/js/hooks/diagram.js"

// What a browser has and the harness does not install.
const { window: browser } = new JSDOM("")
Object.assign(globalThis, { DOMParser: browser.DOMParser, XMLSerializer: browser.XMLSerializer, requestAnimationFrame: (run) => setTimeout(run, 0) })

let ctx
afterEach(() => {
  ctx?.unmount()
  mock.timers.reset()
})

const SVG = (body = "") =>
  `<svg xmlns="http://www.w3.org/2000/svg" width="100%" style="max-width: 320px" viewBox="0 0 320 120">${body}</svg>`

// As diagram/1 renders it.
const fixture = (source, label = "Order flow") =>
  `<div id="d" class="lui-diagram" style="--lantern-surface: #ffffff; --lantern-accent: #2563eb">` +
  `<div id="d-picture" data-part="picture" phx-update="ignore"></div>` +
  `<div data-part="source"><span class="lui-sr-only">${label}</span><pre tabindex="0"><code>${source}</code></pre></div></div>`

const settle = () => new Promise((resolve) => setImmediate(resolve))

// `render` is the app's renderer. Returns the calls it got.
function mount(render, source = "flowchart LR\n  A-->B") {
  const calls = []
  const hook = { ...LanternDiagram, renderer: () => render && ((...args) => (calls.push(args), render(...args))) }
  ctx = mountHook(hook, fixture(source))
  return calls
}

test("draws the text as an image of its own size, never as markup in the page", async () => {
  const calls = mount(async () => SVG(`<script>window.ran = true</script><a href="javascript:alert(1)"><text>Pay</text></a>`))
  await settle()

  const [source, theme] = calls[0]
  assert.equal(source, "flowchart LR\n  A-->B")
  assert.equal(theme.id, "d-svg")
  assert.equal(theme.colors.accent, "#2563eb")
  assert.equal(typeof theme.dark, "boolean")

  const img = ctx.el.querySelector('[data-part="picture"] img')
  assert.match(img.src, /^blob:/)
  assert.equal(img.alt, "Order flow")
  assert.equal(ctx.el.querySelector("svg, script, a"), null)
  assert.equal(ctx.window.ran, undefined)

  const svg = await (await fetch(img.src)).text()
  assert.match(svg, /<svg[^>]* width="320"/)
  assert.match(svg, / height="120"/)
})

test("shows the code when there is no renderer, it fails, it gives no SVG, or it is too slow", async () => {
  for (const render of [null, async () => Promise.reject(new Error("Parse error")), async () => "<div>not svg</div>", async () => 42]) {
    mount(render)
    await settle()
    assert.equal(ctx.el.querySelector('[data-part="picture"]').children.length, 0)
    ctx.unmount()
    ctx = null
  }

  mock.timers.enable({ apis: ["setTimeout"] })
  mount(() => new Promise(() => {}))
  assert.ok(ctx.el.querySelector('[data-part="picture"] img:not([src])'), "an empty image holds the box while it draws")
  mock.timers.tick(TIME_LIMIT)
  await settle()
  assert.equal(ctx.el.querySelector('[data-part="picture"]').children.length, 0)
})

test("a patch with other text draws again; the same text keeps the picture and a late answer is dropped", async () => {
  const answers = []
  const calls = mount(() => new Promise((resolve) => answers.push(resolve)))
  ctx.hook.updated()
  assert.equal(calls.length, 1, "nothing new, nothing drawn")

  ctx.el.querySelector("code").textContent = "sequenceDiagram\n  A->>B: Pay"
  ctx.el.querySelector(".lui-sr-only").textContent = "Payment"
  ctx.hook.updated()
  assert.equal(calls.length, 2)
  answers[1](SVG("<text>new</text>"))
  answers[0](SVG("<text>old</text>"))
  await settle()

  const img = ctx.el.querySelector("img")
  assert.match(await (await fetch(img.src)).text(), /new/)
  assert.equal(img.alt, "Payment")
})

test("draws again in the colours of a new theme, and not after it is gone", async () => {
  const calls = mount(async () => SVG())
  await settle()
  ctx.el.style.setProperty("--lantern-accent", "#f97316")
  ctx.window.dispatchEvent(new ctx.window.Event("lantern:theme"))
  await new Promise((resolve) => setTimeout(resolve, 50))
  assert.equal(calls.length, 2)
  assert.equal(calls[1][1].colors.accent, "#f97316")

  ctx.hook.destroyed()
  ctx.el.style.setProperty("--lantern-accent", "#16a34a")
  ctx.hook.draw()
  assert.equal(calls.length, 2)
})
