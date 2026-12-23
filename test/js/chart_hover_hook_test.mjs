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
