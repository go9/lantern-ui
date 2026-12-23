import test from "node:test"
import assert from "node:assert/strict"
import { hooks, mountHook, keydown, sleep } from "./helpers/dom.mjs"

const KEYS = ["in", "out"]
const LABELS = ["Mon", "Tue", "Wed"]
const X = ["2026-12-07", "2026-12-08", "2026-12-09"]

// Three places, and a second series that has no value in the middle.
const LINES = { ys: [[1, 4], [2, null], [3, 0]], at: ["0,100,400", "4000,200,", "10000,300,0"] }

const chart = ({ horizontal = false, attrs = "", plot = "", marks = () => "", total, ys, at } = {}) => `<div id="chart" ${attrs}>
  <div data-part="plot" tabindex="0" ${plot} ${horizontal ? 'aria-orientation="vertical"' : ""}
    aria-valuenow="1" aria-valuetext="Mon. In: 1, Out: 4">
    <svg>${KEYS.map((key, i) => `<g class="lui-time-series-chart__series" data-key="${key}" ${marks(i)}</g>`).join("")}</svg>
    <div data-part="overlay" hidden>
      <i data-part="dot"></i><i data-part="dot"></i>
      <div data-part="tooltip"><div data-part="label"></div>
        ${["In", "Out"].map((label, i) => `<div data-part="row" data-key="${KEYS[i]}"><span>${label}</span><strong data-part="value"></strong></div>`).join("")}
        ${total ? '<div data-part="total"><span>Total</span><strong data-part="value"></strong></div>' : ""}
      </div>
    </div>
  </div>
  <p id="legend">${KEYS.map((key) => `<button type="button" data-part="toggle" value="${key}" aria-pressed="true">${key}</button>`).join("")}</p>
  <table data-part="values"><tbody>${ys.map((row, i) => `
    <tr data-at="${at[i]}" ${attrs && `data-event='${JSON.stringify([X[i], ...row])}'`}><th>${LABELS[i]}</th>
      ${row.concat(total ? [total[i]] : []).map((y) => `<td>${y ?? "—"}</td>`).join("")}</tr>`).join("")}
  </tbody></table>
</div>`

const events = 'data-on-select="pick" data-on-hover="look"'
const { ChartInteraction } = await import("../../assets/js/hooks/charts.js")
const { claimEscape, leaveLayer } = await import("../../assets/js/layer.js")

function mount(options) {
  const mounted = mountHook(ChartInteraction, chart({ marks: () => ">", ...LINES, ...options }), { rootId: "chart" })
  const part = (name) => mounted.el.querySelector(`[data-part="${name}"]`)
  const area = part("plot")
  area.getBoundingClientRect = () => ({ left: 100, top: 0, width: 200, height: 200 })
  Object.defineProperties(area, { clientWidth: { value: 200 }, clientHeight: { value: 200 } })
  Object.defineProperties(part("tooltip"), { offsetWidth: { value: 60 }, offsetHeight: { value: 40 } })

  const point = (name, x = 0, y = 0, { on = area, type = "mouse" } = {}) => {
    const event = new area.ownerDocument.defaultView.Event(name, { bubbles: name !== "pointerleave", cancelable: true })
    Object.assign(event, { clientX: x, clientY: y, pointerType: type })
    on.dispatchEvent(event)
  }
  const key = (name, more) => keydown(area, name, more)
  // What the overlay says, or null when it is hidden.
  const shown = () => (part("overlay").hidden ? null : part("label").textContent)
  return { ...mounted, part, area, point, key, shown }
}

test("the pointer shows the values of the nearest place", () => {
  const { el, part, point, shown, unmount } = mount()
  assert.equal(shown(), null)

  point("pointermove", 115)
  assert.equal(shown(), "Mon")
  point("pointermove", 250)
  assert.equal(shown(), "Wed")
  assert.equal(part("overlay").style.getPropertyValue("--at"), "100%")
  assert.deepEqual([...el.querySelectorAll("[data-part=value]")].map((value) => value.textContent), ["3", "0"])
  assert.deepEqual([...el.querySelectorAll("[data-part=dot]")].map((dot) => dot.style.top), ["3%", "0%"])
  unmount()
})

test("a series without a value there is left out", () => {
  const { el, area, point, unmount } = mount()
  point("pointermove", 180)
  const hidden = (name) => [...el.querySelectorAll(`[data-part=${name}]`)].map((node) => node.hidden)
  assert.deepEqual(hidden("row"), [false, true])
  assert.deepEqual(hidden("dot"), [false, true])
  assert.equal(area.getAttribute("aria-valuetext"), "Tue. In: 2")

  point("pointermove", 100)
  assert.deepEqual(hidden("row"), [false, false])
  assert.deepEqual(hidden("dot"), [false, false])
  unmount()
})

test("horizontal bars go by the height of the pointer", () => {
  const { part, point, shown, unmount } = mount({ horizontal: true })
  point("pointermove", 300, 80)
  assert.equal(shown(), "Tue")
  assert.equal(part("tooltip").style.translate, "0px 92px")
  unmount()
})

test("the tooltip is beside the place, on the side with room, and off a wide bar", () => {
  const { part, point, unmount } = mount()
  point("pointermove", 100)
  assert.equal(part("tooltip").style.translate, "12px 0px")
  point("pointermove", 300)
  assert.equal(part("tooltip").style.translate, "128px 0px")

  part("plot").style.setProperty("--lui-chart-band", "40%")
  part("plot").style.setProperty("--lui-chart-bars", "2")
  point("pointermove", 100)
  assert.equal(part("tooltip").style.translate, "40px 0px")
  // A few bars leave most of their band empty.
  part("plot").style.setProperty("--lui-chart-bars", "1")
  point("pointermove", 100)
  assert.equal(part("tooltip").style.translate, "32px 0px")
  unmount()
})

test("the values go when the pointer leaves the plot, is cancelled, or the hook ends", () => {
  const { el, hook, point, shown, unmount } = mount()
  for (const leave of [
    () => point("pointerleave", 0, 0, { on: el }),
    () => point("pointercancel"),
    () => point("pointermove", 0, 0, { on: el.querySelector("#legend") }),
    () => hook.destroyed(),
  ]) {
    point("pointermove", 100)
    assert.equal(shown(), "Mon")
    leave()
    assert.equal(shown(), null)
  }
  unmount()
})

test("after a touch they stay for a moment", (t) => {
  t.mock.timers.enable({ apis: ["setTimeout"] })
  const { el, point, shown, unmount } = mount()
  point("pointerdown", 100, 0, { type: "touch" })
  point("pointerleave", 0, 0, { on: el, type: "touch" })
  t.mock.timers.tick(1900)
  assert.equal(shown(), "Mon")
  t.mock.timers.tick(200)
  assert.equal(shown(), null)
  unmount()
})

test("the keys move a slider that says its values", () => {
  const { area, key, shown, unmount } = mount()
  area.focus()
  assert.equal(shown(), "Mon")

  for (const [name, label] of [
    ["ArrowRight", "Tue"], ["ArrowUp", "Wed"], ["ArrowRight", "Wed"], ["ArrowLeft", "Tue"], ["ArrowDown", "Mon"],
    ["ArrowLeft", "Mon"], ["End", "Wed"], ["Home", "Mon"], ["PageUp", "Wed"], ["PageDown", "Mon"],
  ]) {
    assert.equal(key(name).defaultPrevented, true)
    assert.equal(shown(), label, name)
  }
  key("End")
  assert.equal(area.getAttribute("aria-valuenow"), "3")
  assert.equal(area.getAttribute("aria-valuetext"), "Wed. In: 3, Out: 0")

  assert.equal(key("a").defaultPrevented, false)
  assert.equal(key("Home", { metaKey: true }).defaultPrevented, false)
  assert.equal(shown(), "Wed")
  area.blur()
  assert.equal(shown(), null)
  unmount()
})

test("down is the next bar when the bars are horizontal", () => {
  const { area, key, shown, unmount } = mount({ horizontal: true })
  area.focus()
  key("ArrowDown")
  assert.equal(shown(), "Tue")
  key("ArrowUp")
  assert.equal(shown(), "Mon")
  unmount()
})

test("Escape closes the values first, and only then what the chart is in", () => {
  const { area, key, point, shown, window, unmount } = mount()
  // A dialog listens on the document before the event reaches the chart, and leaves a used key alone.
  let closed = 0
  area.ownerDocument.addEventListener("keydown", (event) => (closed += !event.defaultPrevented), true)
  area.focus()
  key("Escape")
  assert.equal(shown(), null)
  assert.equal(closed, 0)
  key("Escape")
  assert.equal(closed, 1)

  // Also for a reader who only points at the chart.
  point("pointermove", 100)
  keydown(window.document.body, "Escape")
  assert.equal(shown(), null)
  assert.equal(closed, 1)
  unmount()
})

test("a dialog that opened over the chart gets the Escape", () => {
  const { point, window, shown, unmount } = mount()
  point("pointermove", 100)
  const dialog = window.document.body.appendChild(window.document.createElement("div"))
  claimEscape(dialog)
  assert.equal(keydown(dialog, "Escape").defaultPrevented, false)
  assert.equal(shown(), "Mon")
  leaveLayer(dialog)
  unmount()
})

test("a click, Enter and Space send the values of the place", () => {
  const { area, point, key, pushEvent, unmount } = mount({ attrs: events })
  point("pointermove", 180)
  area.click()
  key("End")
  key("Enter")
  key("Home")
  key(" ")
  const sent = pushEvent.filter(({ event }) => event === "pick").map(({ payload }) => payload)
  assert.deepEqual(sent, [
    { chart_id: "chart", x: "2026-12-08", values: { in: 2, out: null } },
    { chart_id: "chart", x: "2026-12-09", values: { in: 3, out: 0 } },
    { chart_id: "chart", x: "2026-12-07", values: { in: 1, out: 4 } },
  ])
  unmount()
})

test("without on_select and on_hover nothing is sent", async () => {
  const { area, point, pushEvent, unmount } = mount()
  point("pointermove", 180)
  area.click()
  await sleep(200)
  assert.equal(pushEvent.length, 0)
  unmount()
})

test("on_hover is sent once the reader rests, and not after they left", async () => {
  const { el, point, pushEvent, unmount } = mount({ attrs: events })
  point("pointermove", 100)
  point("pointermove", 300)
  point("pointermove", 299)
  await sleep(200)
  assert.deepEqual(pushEvent.map(({ event, payload }) => [event, payload.x]), [["look", "2026-12-09"]])

  point("pointermove", 100)
  point("pointerleave", 0, 0, { on: el })
  await sleep(200)
  assert.equal(pushEvent.length, 1)
  unmount()
})

test("a patch keeps the values open at the same place, with the new numbers", () => {
  const { el, area, part, point, hook, shown, unmount } = mount()
  point("pointermove", 300)
  // What LiveView does: the attributes of the server, and one x less.
  part("overlay").hidden = true
  area.setAttribute("aria-valuenow", "1")
  el.querySelector("tbody").lastElementChild.remove()
  el.querySelector("td").textContent = "99"
  hook.updated()
  assert.equal(shown(), "Tue")
  assert.equal(area.getAttribute("aria-valuenow"), "2")
  unmount()
})

test("a patch does not open the values", () => {
  const { hook, shown, unmount } = mount()
  hook.updated()
  assert.equal(shown(), null)
  unmount()
})

test("the data may go while a reader is in the chart", async () => {
  const { el, area, point, hook, shown, pushEvent, unmount } = mount({ attrs: events })
  area.focus()
  point("pointermove", 180)
  assert.equal(shown(), "Tue")
  // A patch removes the parts one by one, and the browser reports the lost focus in between.
  el.querySelector("table").remove()
  area.dispatchEvent(new area.ownerDocument.defaultView.Event("focusout", { bubbles: true }))
  point("pointermove", 180)
  el.innerHTML = "No data"
  hook.updated()
  await sleep(200)
  assert.equal(pushEvent.length, 0)
  hook.destroyed()
  unmount()
})

const legend = (el, key) => el.querySelector(`button[value=${key}]`)

test("the legend hides a series and shows it again, also after a patch", () => {
  const { el, hook, area, point, unmount } = mount()
  const look = () => {
    point("pointermove", 100)
    return {
      pressed: legend(el, "in").getAttribute("aria-pressed"),
      marks: el.querySelector("g[data-key=in]").style.display,
      row: el.querySelector("[data-part=row]").hidden,
      dot: el.querySelector("[data-part=dot]").hidden,
      says: area.getAttribute("aria-valuetext"),
    }
  }
  const all = { pressed: "true", marks: "", row: false, dot: false, says: "Mon. In: 1, Out: 4" }
  const one = { pressed: "false", marks: "none", row: true, dot: true, says: "Mon. Out: 4" }
  assert.deepEqual(look(), all)
  legend(el, "in").click()
  assert.deepEqual(look(), one)
  // What LiveView does: the attributes of the server.
  legend(el, "in").setAttribute("aria-pressed", "true")
  el.querySelector("g[data-key=in]").style.display = ""
  hook.updated()
  assert.deepEqual(look(), one)
  legend(el, "in").click()
  assert.deepEqual(look(), all)
  unmount()
})

test("bars side by side take the room of a hidden series", () => {
  const { el, area, unmount } = mount({
    plot: 'style="--lui-chart-bars:2"',
    marks: (i) => `style="--lui-chart-bar:${i}">`,
  })
  const read = () => [
    area.style.getPropertyValue("--lui-chart-bars"),
    el.querySelector("g[data-key=out]").style.getPropertyValue("--lui-chart-bar"),
  ]
  legend(el, "in").click()
  assert.deepEqual(read(), ["1", "0"])
  legend(el, "in").click()
  assert.deepEqual(read(), ["2", "1"])
  unmount()
})

// Zero is in the middle. In: 10, 20 and -10. Out: 10, nothing and -20.
const STACK = {
  ys: [[10, 10], [20, null], [-10, -20]],
  at: ["1000,4000,3000", "5000,3000,", "9000,6000,8000"],
  total: [20, 20, -30],
}

test("the bars of a stack close up over a hidden series", () => {
  const bars = [
    '><rect style="--at:10%" y="40%" height="10%"/><rect style="--at:50%" y="30%" height="20%"/><rect style="--at:90%" y="50%" height="10%"/>',
    '><rect style="--at:10%" y="30%" height="10%"/><rect style="--at:90%" y="60%" height="20%"/>',
  ]
  const { el, part, point, unmount } = mount({ ...STACK, plot: 'data-stacked-from="5000"', marks: (i) => bars[i] })
  const read = (key) =>
    [...el.querySelectorAll(`g[data-key=${key}] rect`)].map((bar) => [bar.getAttribute("y"), bar.getAttribute("height")])
  const before = [read("in"), read("out")]

  point("pointermove", 100)
  assert.equal(part("total").textContent, "Total20")
  legend(el, "in").click()
  assert.deepEqual(read("out"), [["40%", "10%"], ["50%", "20%"]])
  point("pointermove", 100)
  assert.equal(part("total").hidden, true)
  assert.equal(el.querySelectorAll("[data-part=dot]")[1].style.top, "40%")

  legend(el, "in").click()
  assert.deepEqual([read("in"), read("out")], before)
  unmount()
})

test("and so do the layers of an area, on both sides of zero", () => {
  const areas = ['><path d="a"/><path d="b"/>', '><path d="c"/><path d="d"/>']
  const { el, unmount } = mount({ ...STACK, plot: 'data-stacked-from="5000"', marks: (i) => areas[i] })
  const read = (key) => [...el.querySelectorAll(`g[data-key=${key}] path`)].map((path) => path.getAttribute("d"))
  legend(el, "in").click()
  assert.deepEqual(read("out"), [
    "M1000 5000L1000 4000L5000 5000L9000 5000L9000 5000Z",
    "M1000 5000L1000 5000L5000 5000L9000 7000L9000 5000Z",
  ])
  legend(el, "in").click()
  assert.deepEqual(read("out"), [
    "M1000 5000L1000 3000L5000 3000L9000 5000L9000 5000Z",
    "M1000 5000L1000 5000L5000 5000L9000 8000L9000 5000Z",
  ])
  unmount()
})

test("a tooltip of many series ends on the screen", () => {
  const { window, part, point, unmount } = mount()
  part("tooltip").getBoundingClientRect = () => ({ top: 500, bottom: window.innerHeight + 92 })
  point("pointermove", 100)
  assert.equal(part("tooltip").style.translate, "12px -100px")
  unmount()
})

test("the bundle loads the chart hook when a chart mounts", async () => {
  const { el, hook, unmount } = mountHook(hooks.ChartInteraction, chart({ marks: () => ">", ...LINES }), { rootId: "chart" })
  assert.equal(hook.places, undefined)
  await sleep(100)
  legend(el, "in").click()
  assert.equal(legend(el, "in").getAttribute("aria-pressed"), "false")
  // LiveView calls every callback, also the ones that this hook does not have.
  for (const name of ["beforeUpdate", "updated", "disconnected", "reconnected"]) hook[name]()
  unmount()
})
