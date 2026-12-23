// The sums of `assets/js/zag/flow_canvas.js`, and what LanternFlowCanvas keeps over a patch.
// The gestures themselves need a real browser: test/qa/flow_canvas.mjs.

import assert from "node:assert/strict"
import { readFileSync } from "node:fs"
import { afterEach, test } from "node:test"

import { keydown, mountHook } from "./helpers/dom.mjs"
import { areaOf, curve, fit, LanternFlowCanvas, loose, refusal, zoomAt } from "../../assets/js/zag/flow_canvas.js"

const box = ([x, y, w, h]) => ({ x, y, w, h })
const close = (a, b) => assert.ok(Math.abs(a - b) < 1e-9, `${a} is not ${b}`)

// ── Sums ──

test("the point under the pointer stays where it is while zooming", () => {
  const view = { x: 40, y: -10, z: 0.8 }
  const point = { x: 300, y: 120 }
  const under = (v) => [(point.x - v.x) / v.z, (point.y - v.y) / v.z]
  for (const zoom of [0.3, 1, 1.7]) {
    const next = zoomAt(view, point, zoom)
    assert.equal(next.z, zoom)
    under(next).forEach((at, i) => close(at, under(view)[i]))
  }
})

test("zoom has a floor and a ceiling", () => {
  const view = { x: 0, y: 0, z: 1 }
  assert.equal(zoomAt(view, { x: 0, y: 0 }, 0.01).z, 0.25)
  assert.equal(zoomAt(view, { x: 0, y: 0 }, 50).z, 2)
  // At the end of the range nothing moves either.
  assert.deepEqual(zoomAt({ x: 5, y: 6, z: 2 }, { x: 90, y: 90 }, 9), { x: 5, y: 6, z: 2 })
})

test("fit centres what fits and does not enlarge it", () => {
  assert.deepEqual(fit({ x: 0, y: 0, w: 400, h: 200 }, { w: 1000, h: 400 }), { x: 300, y: 100, z: 1 })
  const view = fit({ x: 100, y: 50, w: 1000, h: 100 }, { w: 900, h: 400 })
  close(view.z, 0.9)
  close(view.x, -90) // the left edge of the area is the left edge of the canvas
})

test("fit stays readable and starts at the first boxes", () => {
  const area = { x: 0, y: 0, w: 4000, h: 300 }
  const size = { w: 800, h: 400 }
  assert.deepEqual(fit(area, size), { x: 0, y: 80, z: 0.8 })
  assert.equal(fit(area, size, { x: 1000, y: 0 }).x, -800)
  assert.equal(fit(area, size, { x: 3900, y: 0 }).x, 800 - 3200, "never past the end")
})

test("the area around boxes has some air", () => {
  assert.deepEqual(areaOf([box([0, 0, 200, 64]), box([300, -20, 200, 64])]), { x: -32, y: -52, w: 564, h: 148 })
})

// The same file is read by test/lantern_ui/flow_canvas_test.exs.
for (const { name, from, to, down, path, at } of JSON.parse(readFileSync(new URL("../fixtures/flow_curves.json", import.meta.url)))) {
  test(`a line to a box ${name}`, () => assert.deepEqual(curve(box(from), box(to), down), [path, ...at]))
}

test("a loose line starts at the handle and ends at the pointer, also behind it", () => {
  const from = box([0, 0, 200, 64])
  assert.match(loose(from, { x: 500, y: 90 }), /^M200 32C.* 500 90$/)
  assert.match(loose(from, { x: -50, y: 90 }), /^M200 32C320 32 -170 90 -50 90$/)
  assert.match(loose(from, { x: 90, y: 500 }, true), /^M100 64C100 184 90 380 90 500$/)
})

test("who may connect to whom", () => {
  const web = { id: "web", output: "app", accepts: ["app"] }
  const main = { id: "main", accepts: ["app"] }
  const none = () => false
  assert.equal(refusal(web, main, none), null)
  assert.equal(refusal(main, web, none), "cannot connect to")
  assert.equal(refusal(web, { id: "x", accepts: ["repository"] }, none), "cannot connect to")
  assert.equal(refusal(web, main, () => true), "is already connected to")
  assert.equal(refusal(web, web, none), "self")
})

// ── The hook ──

const node = (id, x, more = "") => `
  <div data-node="${id}" data-label="${id}" ${more} style="--x:${x};--y:0;--w:200;--h:64">
    <button data-part="box"></button><button data-part="output"></button>
  </div>`

const page = (attrs = "", web = 300) => `
  <div id="flow" data-on-connect="connect" data-on-select="select" ${attrs}>
    <div data-part="view" tabindex="0" style="--sx:0;--sy:0"><div data-part="world">
      <svg><g data-source="repo" data-target="web"><path d="server"/></g></svg>
      ${node("repo", 0, 'data-output="repository"')}
      ${node("web", web, 'data-output="app" data-accepts="repository"')}
      ${node("worker", 300, 'data-output="app" data-accepts="repository"')}
      <svg><path data-part="draft"/></svg>
    </div></div>
    <button data-part="reset" hidden></button><button data-part="zoom-in"></button>
    <p data-part="status"></p>
  </div>`

const open = []
afterEach(() => open.splice(0).forEach((mount) => mount.unmount()))

function mount(html = page(), { stored } = {}) {
  const hook = {
    ...LanternFlowCanvas,
    mounted() {
      const window = this.el.ownerDocument.defaultView
      window.DOMMatrixReadOnly = class { a = 1; e = 0; f = 0 } // no layout in jsdom
      if (stored) window.localStorage.setItem("lui-flow:places", stored)
      LanternFlowCanvas.mounted.call(this)
    },
  }
  const mounted = mountHook(hook, html, { rootId: "flow" })
  open.push(mounted)
  const find = (selector) => mounted.el.querySelector(selector)
  return {
    ...mounted,
    find,
    box: (id, part = "box") => find(`[data-node="${id}"] [data-part="${part}"]`),
    // What LiveView does: everything goes back to what the server rendered.
    patch(html) {
      mounted.hook.beforeUpdate()
      const next = mounted.document.createElement("div")
      next.innerHTML = html
      mounted.el.replaceChildren(...next.firstElementChild.childNodes)
      mounted.hook.updated()
    },
  }
}

const sent = (mounted) => mounted.pushEvent.map(({ event, payload }) => [event, payload])
const wait = (ms) => new Promise((resolve) => setTimeout(resolve, ms))

test("a moved box, its line and the view survive a patch", () => {
  const t = mount()
  keydown(t.box("web"), "ArrowDown", { shiftKey: true })
  t.find('[data-part="zoom-in"]').click()
  const line = () => t.find("[data-source] path").getAttribute("d")
  const before = [t.find('[data-node="web"]').style.translate, line(), t.find('[data-part="view"]').style.getPropertyValue("--z")]
  assert.deepEqual(before, ["300px 50px", curve(box([0, 0, 200, 64]), box([300, 50, 200, 64]))[0], "1.25"])
  t.patch(page())
  assert.deepEqual([t.find('[data-node="web"]').style.translate, line(), t.find('[data-part="view"]').style.getPropertyValue("--z")], before)
  assert.equal(t.find('[data-part="reset"]').hidden, false)
  t.find('[data-part="reset"]').click()
  assert.equal(t.find('[data-node="web"]').style.translate, "")
  assert.equal(t.find('[data-part="reset"]').hidden, true)
})

test("a line that is being drawn survives a patch, and ends when its box is gone", () => {
  const t = mount()
  t.box("repo", "output").click()
  keydown(t.box("repo", "output"), "Tab")
  const marks = () => [...t.el.querySelectorAll("[data-can]")].map((el) => `${el.dataset.node} ${el.dataset.can}`)
  assert.deepEqual(marks(), ["web false", "worker true"])
  const draft = t.find('[data-part="draft"]').getAttribute("d")
  assert.match(draft, /^M200 32/)
  t.patch(page())
  assert.deepEqual(marks(), ["web false", "worker true"])
  assert.equal(t.find('[data-part="draft"]').getAttribute("d"), draft)
  t.patch(page().replace('data-output="repository"', ""))
  assert.deepEqual(marks(), [])
  assert.equal(t.find('[data-part="draft"]').getAttribute("d"), "")
})

test("the line stays until the server has answered", () => {
  const t = mount()
  t.box("repo", "output").click()
  t.box("worker").click()
  assert.deepEqual(sent(t), [["connect", { source: "repo", target: "worker" }]])
  assert.match(t.find('[data-part="draft"]').getAttribute("d"), /^M/)
  t.reply()
  assert.equal(t.find('[data-part="draft"]').getAttribute("d"), "")
})

test("a refusal tells the server only when it asked", () => {
  const quiet = mount()
  quiet.box("repo", "output").click()
  quiet.box("web").click()
  assert.deepEqual(sent(quiet), [])
  assert.equal(quiet.find('[data-part="status"]').textContent, "repo is already connected to web.")
  const t = mount(page('data-on-refuse="refuse"'))
  t.box("repo", "output").click()
  t.box("web").click()
  assert.deepEqual(sent(t), [["refuse", { source: "repo", target: "web" }]])
})

test("events of a canvas in a LiveComponent go to phx-target", () => {
  const t = mount(page('phx-target="3"'))
  t.box("web").click()
  assert.deepEqual(t.pushEventTo.map(({ target, event, payload }) => [target, event, payload]), [["3", "select", { id: "web" }]])
  assert.deepEqual(sent(t), [])
})

test("on_move: the answer of the server counts, also when it is another place", async () => {
  const t = mount(page('data-on-move="move"').replaceAll("data-node=", "data-placed data-node="))
  keydown(t.box("web"), "ArrowRight")
  await wait(300)
  assert.deepEqual(sent(t), [["move", { id: "web", x: 310, y: 0 }]])
  t.patch(page("", 300).replaceAll("data-node=", "data-placed data-node="))
  assert.equal(t.find('[data-node="web"]').style.translate, "310px 0px", "a patch before the answer changes nothing")
  t.reply()
  t.patch(page("", 320).replaceAll("data-node=", "data-placed data-node="))
  assert.equal(t.find('[data-node="web"]').style.translate, "", "the server put it at 320")
})

test("storage_key brings places back, and ignores what it cannot read", async () => {
  const attrs = 'data-storage-key="places"'
  const t = mount(page(attrs), { stored: '{"web":{"x":5,"y":6},"worker":{"x":"far"},"gone":{"x":1,"y":1}}' })
  assert.equal(t.find('[data-node="web"]').style.translate, "5px 6px")
  assert.equal(t.find('[data-node="worker"]').style.translate, "")
  keydown(t.box("web"), "ArrowRight")
  await wait(300)
  const kept = JSON.parse(t.window.localStorage.getItem("lui-flow:places"))
  assert.deepEqual(kept, { web: { x: 15, y: 6 }, gone: { x: 1, y: 1 } })
  assert.equal(mount(page(attrs), { stored: "{nope" }).find('[data-node="web"]').style.translate, "")
})

test("an Escape that means something here goes no further", () => {
  const t = mount()
  let escaped = 0
  t.document.addEventListener("keydown", () => escaped++, { capture: true })
  t.box("repo", "output").click()
  keydown(t.box("repo", "output"), "Escape")
  assert.equal(escaped, 0)
  keydown(t.box("repo", "output"), "Escape")
  assert.equal(escaped, 1)
})

test("after destroyed nothing listens any more, also when it never mounted", () => {
  const t = mount()
  t.hook.destroyed()
  t.box("web").click()
  assert.deepEqual(sent(t), [])
  Object.create(LanternFlowCanvas).destroyed()
})
