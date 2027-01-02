import assert from "node:assert/strict"
import { afterEach, mock, test } from "node:test"
import { JSDOM } from "jsdom"
import { mountHook } from "./helpers/dom.mjs"
import { LanternDiagram, MIN_SCALE, TIME_LIMIT, themeOf } from "../../assets/js/hooks/diagram.js"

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
  `<div id="d" class="lui-diagram" phx-hook="LanternDiagram" style="--lantern-surface: #ffffff; --lantern-accent: #2563eb">` +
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

test("prose pies fit the column and use the theme's slice and label colours", async () => {
  mount(async () => SVG(), 'pie\n"A" : 4')
  ctx.el.parentElement.classList.add("lui-prose")
  ctx.el.style.setProperty("--lantern-pie-1", "#abcdef")
  ctx.el.style.setProperty("--lantern-pie-label", "#123456")
  const { pie } = themeOf(ctx.el)
  assert.equal(pie.pie1, "#abcdef")
  assert.equal(pie.pieSectionTextColor, "#123456")
  assert.equal(pie.pieStrokeColor, "#ffffff")
  await settle()
  assert.ok(ctx.el.querySelector("img").hasAttribute("data-fit"))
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
  assert.equal(ctx.el.querySelector('[data-part="picture"]').children.length, 0, "the code shows while it draws")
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

test("a stored answer replacing the live one keeps its decoded picture under a new id", async () => {
  let draws = 0
  const render = async () => { draws++; return SVG() }
  const hook = { ...LanternDiagram, renderer: () => render }
  ctx = mountHook(hook, fixture("pie"))
  await settle()
  const picture = ctx.el.querySelector("img")
  ctx.hook.destroyed()
  ctx.el.outerHTML = fixture("pie", "Stored answer").replace('id="d"', 'id="saved"')
  const saved = { ...hook, el: ctx.document.querySelector("#saved") }
  saved.mounted()
  assert.equal(saved.img(), picture)
  assert.equal(saved.img().alt, "Stored answer")
  assert.equal(draws, 1)
  await new Promise((resolve) => setTimeout(resolve, 10))
  assert.ok((await fetch(picture.src)).ok)
  saved.destroyed()
  await new Promise((resolve) => setTimeout(resolve, 10))
  await assert.rejects(fetch(picture.src))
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

test("a theme change keeps the picture there until the new one is ready", async () => {
  const answers = []
  mount(() => new Promise((resolve) => answers.push(resolve)))
  answers[0](SVG("<text>light</text>"))
  await settle()
  const before = ctx.el.querySelector("img")

  ctx.el.style.setProperty("--lantern-accent", "#f97316")
  ctx.hook.draw()
  assert.equal(ctx.el.querySelector("img"), before, "the old picture stays while it draws")
  answers[1](SVG("<text>dark</text>"))
  await settle()
  const after = ctx.el.querySelector("img")
  assert.notEqual(after, before)
  assert.equal(ctx.el.querySelectorAll("img").length, 1)
  assert.match(await (await fetch(after.src)).text(), /dark/)
})

test("a patch to a text over the limit shows the code, also while one is drawing", async () => {
  const answers = []
  const calls = mount(() => new Promise((resolve) => answers.push(resolve)))
  answers[0](SVG())
  await settle()
  assert.ok(ctx.el.querySelector("img"))

  // The server leaves out phx-hook over 10,000 characters; the hook stays.
  ctx.el.removeAttribute("phx-hook")
  ctx.el.querySelector("code").textContent = "flowchart LR\n" + "  A --> B\n".repeat(1200)
  ctx.hook.updated()
  assert.equal(calls.length, 1, "not drawn")
  assert.equal(ctx.el.querySelector("img"), null)

  ctx.el.setAttribute("phx-hook", "LanternDiagram")
  ctx.el.querySelector("code").textContent = "flowchart LR\n  A --> C"
  ctx.hook.updated()
  ctx.el.removeAttribute("phx-hook")
  ctx.el.querySelector("code").textContent += "\n" + "  C --> D\n".repeat(1200)
  ctx.hook.updated()
  answers[1](SVG())
  await settle()
  assert.equal(ctx.el.querySelector("img"), null, "the answer for the shorter text is dropped")
})

test("does not shrink below three quarters, and can be scrolled by keyboard when it is larger", async () => {
  mount(async () => SVG())
  await settle()
  const img = ctx.el.querySelector("img")
  assert.equal(img.style.minWidth, `${320 * MIN_SCALE}px`)
  assert.equal(img.style.minHeight, `${120 * MIN_SCALE}px`)
  assert.equal(img.tabIndex, -1, "no Tab stop when all of it is in view")

  const picture = ctx.el.querySelector('[data-part="picture"]')
  const size = { scrollWidth: 480, clientWidth: 300, scrollHeight: 150, clientHeight: 150, scrollLeft: 0, scrollTop: 0 }
  for (const [key, value] of Object.entries(size)) Object.defineProperty(picture, key, { value, configurable: true, writable: true })
  picture.dispatchEvent(new ctx.window.Event("scroll"))
  assert.equal(img.dataset.more, "right")
  assert.equal(img.tabIndex, 0)

  picture.scrollLeft = 90
  picture.dispatchEvent(new ctx.window.Event("scroll"))
  assert.equal(img.dataset.more, "left right")
  picture.scrollLeft = 180
  picture.dispatchEvent(new ctx.window.Event("scroll"))
  assert.equal(img.dataset.more, "left")
})

test("matching diagrams share one colour probe until a theme input changes", () => {
  mount(async () => SVG())
  const second = ctx.el.cloneNode(true)
  ctx.document.body.append(second)
  const probe = mock.method(second, "append")
  const first = themeOf(ctx.el)
  assert.deepEqual(themeOf(second), first)
  assert.equal(probe.mock.callCount(), 0)
  second.style.colorScheme = "dark"
  themeOf(second)
  assert.equal(probe.mock.callCount(), 1)
  second.style.setProperty("--lantern-pie-2", "#abcdef")
  assert.equal(themeOf(second).pie.pie2, "#abcdef")
  assert.equal(probe.mock.callCount(), 2)
  second.style.fontFamily = "serif"
  assert.equal(themeOf(second).font, "serif")
  assert.equal(probe.mock.callCount(), 3)
})

test("a theme written with light-dark() reaches the renderer as the colour the browser computes", () => {
  ctx = null
  const saved = { document: globalThis.document, getComputedStyle: globalThis.getComputedStyle }
  const el = browser.document.createElement("div")
  browser.document.body.append(el)
  globalThis.document = browser.document
  // The element gives the token as written; a child coloured with it gives what the browser made of it.
  globalThis.getComputedStyle = (node) =>
    node === el
      ? { getPropertyValue: (name) => (name === "--lantern-surface" ? "light-dark(#ffffff, #111111)" : ""), fontFamily: "serif" }
      : { color: "rgb(17, 17, 17)" }
  try {
    const theme = themeOf(el)
    assert.equal(theme.colors.surface, "rgb(17, 17, 17)")
    assert.equal(el.children.length, 0)
  } finally {
    Object.assign(globalThis, saved)
  }
})
