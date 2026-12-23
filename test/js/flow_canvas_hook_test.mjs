// The sums of `assets/js/hooks/flow_canvas.js`, and what LanternFlowCanvas keeps over a patch.
// The gestures themselves need a real browser: test/qa/flow_canvas.mjs.

import assert from "node:assert/strict"
import { readFileSync } from "node:fs"
import { afterEach, test } from "node:test"

import { keydown, mountHook } from "./helpers/dom.mjs"
import { claimEscape, leaveLayer } from "../../assets/js/layer.js"
import { areaOf, curve, fit, LanternFlowCanvas, loose, makeRoom, refusal, zoomAt } from "../../assets/js/hooks/flow_canvas.js"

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
  assert.equal(zoomAt({ x: 0, y: 0, z: 0.1 }, { x: 0, y: 0 }, 0.08).z, 0.1, "Fit to view may have gone below the floor")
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
  assert.deepEqual(fit(area, size, area, 0.02), { x: 0, y: 170, z: 0.2 }, "unless all of it is asked for")
})

test("the area around boxes has some air", () => {
  assert.deepEqual(areaOf([box([0, 0, 200, 64]), box([300, -20, 200, 64])]), { x: -32, y: -52, w: 564, h: 148 })
})

// The same file is read by test/lantern_ui/flow_canvas_test.exs.
for (const { name, from, to, letters, down, path, at } of JSON.parse(readFileSync(new URL("../fixtures/flow_curves.json", import.meta.url)))) {
  test(`a line to a box ${name}`, () => assert.deepEqual(curve(box(from), box(to), letters, down), [path, ...at]))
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
  const none = new Set()
  assert.equal(refusal(web, main, none), null)
  assert.equal(refusal(main, web, none), "no")
  assert.equal(refusal(web, { id: "x", accepts: ["repository"] }, none), "no")
  assert.equal(refusal(web, main, new Set(["web\nmain"])), "joined")
  assert.equal(refusal(web, web, none), "self")
})

test("a new box moves down until it covers nothing", () => {
  const added = box([10, 10, 200, 64])
  makeRoom(added, [box([0, 0, 200, 64]), box([0, 100, 200, 64]), box([400, 0, 200, 64])])
  assert.deepEqual(added, box([10, 204, 200, 64]))
})

// ── The hook ──

const node = (id, x, more = "") => `
  <div data-node="${id}" data-label="${id}" ${more} style="--x:${x};--y:0;--w:200;--h:64">
    <button data-part="box"></button><button data-part="output"></button>
  </div>`

const words = JSON.stringify({ none: "Nothing takes %{from}.", keys: "Connect %{from}.", to: "Connect %{from} to", target: "%{to}", no: "%{from} cannot connect to %{to}.", joined: "%{from} is already connected to %{to}." })

const page = (attrs = "", web = 300) => `
  <div id="flow" data-words='${words}' data-on-connect="connect" data-on-select="select" ${attrs}>
    <div data-part="view" tabindex="0" style="--sx:0;--sy:0"><div data-part="world">
      <svg><g data-source="repo" data-target="web"><path d="server"/></g></svg>
      ${node("repo", 0, 'data-output="repository"')}
      ${node("web", web, 'data-output="app" data-accepts="repository"')}
      ${node("worker", 300, 'data-output="app" data-accepts="repository"')}
      <svg><path data-part="draft"/></svg><button data-part="cut" hidden></button>
    </div></div>
    <button data-part="reset" hidden></button><button data-part="zoom-in"></button>
    <p data-part="status"></p><ul><button data-part="line" value="repo\nweb"></button></ul>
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
  t.patch(page().replace('<button data-part="output"></button>', ""))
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

test("on_move: when the server has answered, its place counts", async () => {
  const placed = (web) => page('data-on-move="move"', web).replaceAll("data-node=", "data-placed data-node=")
  const at = (t) => t.find('[data-node="web"]').style.translate
  const t = mount(placed(300))
  keydown(t.box("web"), "ArrowRight")
  await wait(300)
  assert.deepEqual(sent(t), [["move", { id: "web", x: 310, y: 0 }]])
  t.patch(placed(300))
  assert.equal(at(t), "310px 0px", "a patch before the answer changes nothing")
  t.patch(placed(320))
  t.reply()
  assert.equal(at(t), "", "the server put it at 320")
  assert.match(t.find("[data-source] path").getAttribute("d"), / 317 32$/, "with its line")
  keydown(t.box("web"), "ArrowRight")
  await wait(300)
  t.reply({ error: "No." })
  assert.equal(at(t), "", "a refused move goes back at once")
  assert.equal(t.find('[data-part="status"]').textContent, "No.")
})

test("on_move with storage_key: the browser keeps nothing the server refused", async () => {
  const attrs = 'data-on-move="move" data-storage-key="places"'
  const t = mount(page(attrs), { stored: '{"worker":{"x":5,"y":6}}' })
  assert.equal(t.find('[data-node="worker"]').style.translate, "", "an old place in the browser is not above the server")
  keydown(t.box("web"), "ArrowRight")
  await wait(300)
  t.reply({ error: "Boxes are locked." })
  assert.equal(t.find('[data-node="web"]').style.translate, "")
  const kept = t.window.localStorage.getItem("lui-flow:places")
  assert.equal(mount(page(attrs), { stored: kept }).find('[data-node="web"]').style.translate, "", "also after a reload")
})

test("two boxes moved one after the other are both saved", async () => {
  const t = mount(page('data-on-move="move"'))
  keydown(t.box("web"), "ArrowDown")
  keydown(t.box("worker"), "ArrowDown")
  await wait(300)
  assert.deepEqual(sent(t).map(([, { id }]) => id), ["web", "worker"])
})

test("boxes that people have seen stay when the layout changes", () => {
  const t = mount()
  const news = node("new", 600, 'data-accepts="app"')
  t.patch(page("", 340).replace('<svg><g data-source="repo"', '<svg><g data-source="web" data-target="new"><path/></g><g data-source="repo"').replace("<svg><path data-part", `${news}<svg><path data-part`))
  const at = (id) => t.find(`[data-node="${id}"]`).style.translate
  assert.equal(at("web"), "300px 0px")
  assert.equal(at("new"), "560px 0px", "as far from its neighbour as in the layout")
  assert.equal(t.find('[data-part="reset"]').hidden, false, "the layout has a tidier place for web")
  t.patch(page("", 340))
  t.find('[data-part="reset"]').click()
  assert.equal(at("web"), "", "Reset layout takes the new layout")
  assert.equal(t.find('[data-part="reset"]').hidden, true)
})

test("readonly: no box moves", () => {
  const t = mount(page("data-readonly"))
  keydown(t.box("web"), "ArrowDown")
  assert.equal(t.find('[data-node="web"]').style.translate, "")
  assert.equal(t.find('[data-part="reset"]').hidden, true)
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

test("Escape is for a list that is open on a selected box first", () => {
  const t = mount(page('data-on-select="select"'))
  t.find('[data-node="web"]').toggleAttribute("data-selected", true)
  const list = t.document.body.appendChild(t.document.createElement("div"))
  claimEscape(list)
  keydown(t.box("web"), "Escape")
  assert.deepEqual(sent(t), [])
  leaveLayer(list)
  keydown(t.box("web"), "Escape")
  assert.equal(sent(t).length, 1)
})

test("the keys of the canvas pan and zoom, and Delete takes the line that is picked", () => {
  const t = mount(page('data-on-disconnect="cut"'))
  const view = t.find('[data-part="view"]')
  const at = (name) => view.style.getPropertyValue(`--${name}`)
  const after = (key) => (keydown(view, key), [at("x"), at("y"), at("z")].join(" "))
  assert.equal(after("ArrowLeft"), "50px 0px 1")
  assert.equal(after("ArrowUp"), "50px 50px 1")
  assert.equal(after("ArrowRight"), "0px 50px 1")
  assert.equal(after("ArrowDown"), "0px 0px 1")
  for (const [key, zoom] of [["+", 1.25], ["-", 1], ["=", 1.25]]) {
    keydown(view, key)
    close(Number(at("z")), zoom)
  }
  keydown(view, "0")
  assert.equal(t.hook.fitted, "all")
  for (const key of ["Delete", "Backspace"]) {
    t.find('[data-part="line"]').focus()
    keydown(t.find('[data-part="line"]'), key)
  }
  assert.ok(sent(t).some(([event, { source, target }]) => event === "cut" && source === "repo" && target === "web"))
})

test("a control that lost the focus because its box was moved has it again", () => {
  const t = mount()
  t.box("web").focus()
  t.hook.beforeUpdate()
  t.find('[data-part="world"]').append(t.find('[data-node="web"]'))
  t.document.activeElement.blur()
  t.hook.updated()
  assert.equal(t.document.activeElement, t.box("web"))
})

test("a phone shows all boxes at first, a wider canvas no smaller than people can read", () => {
  for (const [width, zoom] of [[390, "0.17"], [1000, "0.80"]]) {
    const t = mount(page())
    Object.defineProperties(t.find('[data-part="view"]'), { clientWidth: { value: width }, clientHeight: { value: 400 } })
    t.find('[data-node="web"]').style.setProperty("--x", 2000)
    t.hook.seen.clear()
    t.hook.beforeUpdate()
    t.hook.updated()
    assert.equal(t.hook.view.z.toFixed(2), zoom)
  }
  const css = readFileSync(new URL("../../assets/css/lantern_ui.css", import.meta.url), "utf8")
  assert.match(css, /@container \(max-width: 480px\) \{ \.lui-flow-view/, "the first view is the style sheet's")
})

test("data-follow: the boxes and the view go where the layout has them, until people pan", () => {
  const t = mount(page("data-follow"))
  const web = t.find('[data-node="web"]')
  const view = t.find('[data-part="view"]')
  const patch = (x) => {
    t.hook.beforeUpdate()
    web.style.setProperty("--x", x)
    t.hook.updated()
  }
  patch(900)
  assert.equal(web.style.translate, "", "the style sheet")
  assert.equal(view.style.getPropertyValue("--z"), "")
  keydown(view, "ArrowRight")
  const panned = view.style.getPropertyValue("--x")
  patch(500)
  assert.equal(view.style.getPropertyValue("--x"), panned)
  assert.equal(web.style.translate, "")
  t.hook.reset()
  assert.equal(view.style.getPropertyValue("--x"), "")
})

test("data-follow: no box and no view leaves the canvas, which grows with a box higher than it was given", () => {
  const html = page("data-follow").replace("--sx:0;--sy:0", "--gx:-32;--gy:-32;--gw:564;--gh:128")
  const t = mount(html)
  const view = t.find('[data-part="view"]')
  const web = t.find('[data-node="web"]')
  Object.defineProperties(view, { clientWidth: { value: 600 }, clientHeight: { value: 142 } })
  const place = () => web.style.translate
  t.hook.move("web", 5000, 5000)
  assert.equal(place(), "342px 24px", "8 pixels from the end and the bottom")
  t.hook.move("web", -5000, -5000)
  assert.equal(place(), "-42px -24px")
  t.hook.show({ x: 5000, y: -5000, z: 1 })
  assert.deepEqual(t.hook.view, { x: 74, y: 15, z: 1 }, "24 from where it is in the middle")
  t.hook.show({ x: 5000, y: 0, z: 2 })
  assert.equal(t.hook.view.x, 88, "24 past its end")

  Object.defineProperty(web, "offsetHeight", { value: 264 })
  t.hook.beforeUpdate()
  t.hook.updated()
  assert.equal(view.style.getPropertyValue("--gh"), "304")
})

test("after destroyed nothing listens any more, also when it never mounted", () => {
  const t = mount()
  t.hook.destroyed()
  t.box("web").click()
  assert.deepEqual(sent(t), [])
  Object.create(LanternFlowCanvas).destroyed()
})
