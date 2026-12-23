import assert from "node:assert/strict"
import { test } from "node:test"
import { hooks, mountHook } from "./helpers/dom.mjs"

const evil = '"><image href="x" onerror="alert(1)"/>'
const attr = (value) => JSON.stringify(value).replace(/&/g, "&amp;").replace(/'/g, "&#39;")

const chart = (data) => `
  <div id="chart" ${data} data-top="0" data-bottom="100">
    <svg viewBox="0 0 100 100"><g class="lantern-hover"></g></svg>
  </div>`

function mount(name, data) {
  const ctx = mountHook(hooks[name], chart(data))
  const svg = ctx.el.querySelector("svg")
  Object.defineProperty(svg, "viewBox", { value: { baseVal: { width: 100 } } })
  svg.getBoundingClientRect = () => ({ left: 0, width: 100 })
  ctx.hook.setup()
  const errors = []
  ctx.window.addEventListener("error", (e) => {
    e.preventDefault()
    errors.push(e.message)
  })
  const move = () => svg.dispatchEvent(new ctx.window.MouseEvent("mousemove", { clientX: 1 }))
  return { ...ctx, svg, errors, move, layer: ctx.el.querySelector(".lantern-hover") }
}

test("LineHover escapes every series value, colour and coordinate", () => {
  const series = [{ label: evil, color: evil, pts: [{ x: evil, y: evil, v: evil, t: evil }] }]
  const ctx = mount("LineHover", `data-series='${attr(series)}'`)
  ctx.move()
  assert.equal(ctx.layer.querySelectorAll("image").length, 0)
  assert.equal(ctx.layer.querySelector("circle").getAttribute("fill"), evil)
  ctx.unmount()
})

test("ChartHover escapes every point value and coordinate", () => {
  const ctx = mount("ChartHover", `data-points='${attr([{ x: evil, y: evil, p: evil, d: evil }])}'`)
  ctx.move()
  assert.equal(ctx.layer.querySelectorAll("image").length, 0)
  assert.ok(ctx.layer.querySelector("circle"))
  ctx.unmount()
})

test("LineHover skips a series whose pts are null", () => {
  const series = [{ label: "none", color: "red", pts: null }, { label: "some", color: "red", pts: [{ x: 1, y: 1, v: "1", t: "a" }] }]
  const ctx = mount("LineHover", `data-series='${attr(series)}'`)
  ctx.move()
  assert.deepEqual(ctx.errors, [])
  assert.deepEqual([...ctx.layer.querySelectorAll("text")].map((el) => el.textContent), ["a", "some", "1"])
  ctx.unmount()
})

test("LineHover lists only the series that have a point at the time it shows", () => {
  const point = (x, t) => ({ x, y: 50, v: `v${x}`, t })
  const series = [
    { label: "early", color: "red", pts: [point(1, "00:00"), point(30, "10:00")] },
    { label: "late", color: "blue", pts: [point(30, "10:00"), point(90, "00:00")] },
  ]
  const ctx = mount("LineHover", `data-series='${attr(series)}'`)
  const shown = (clientX) => {
    ctx.svg.dispatchEvent(new ctx.window.MouseEvent("mousemove", { clientX }))
    return [...ctx.layer.querySelectorAll("text")].map((el) => el.textContent)
  }
  assert.deepEqual(shown(1), ["00:00", "early", "v1"]) // "late" has a 00:00 too, a day later
  assert.deepEqual(shown(31), ["10:00", "early", "v30", "late", "v30"])
  assert.deepEqual(shown(95), ["00:00", "late", "v90"])
  ctx.unmount()
})

const FULL = {
  ChartHover: ["points", [{ x: 1, y: 1, p: "1", d: "a" }]],
  LineHover: ["series", [{ label: "a", color: "red", pts: [{ x: 1, y: 1, v: "1", t: "a" }] }]],
}

for (const [name, [key, value]] of Object.entries(FULL)) {
  test(`${name}: a patch that empties the data hides the layer and hovering stays quiet`, () => {
    const ctx = mount(name, `data-${key}='${attr(value)}'`)
    ctx.move()
    assert.equal(ctx.layer.style.opacity, "1")
    ctx.el.dataset[key] = "[]"
    ctx.hook.updated()
    assert.equal(ctx.layer.style.opacity, "0")
    ctx.move()
    assert.deepEqual(ctx.errors, [])
    assert.equal(ctx.layer.style.opacity, "0")
    ctx.unmount()
  })

  test(`${name}: destroyed() stops hovering`, () => {
    const ctx = mount(name, `data-${key}='${attr(value)}'`)
    ctx.hook.destroyed?.()
    ctx.move()
    assert.equal(ctx.layer.innerHTML, "")
    ctx.unmount()
  })
}
