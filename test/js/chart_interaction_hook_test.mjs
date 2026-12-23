import test from "node:test"
import assert from "node:assert/strict"
import { hooks, mountHook, keydown, sleep } from "./helpers/dom.mjs"

// Three places, and a second series that has no value in the middle.
const plot = ({ horizontal = false, attrs = "" } = {}) => `<div id="chart" ${attrs}>
  <div data-part="plot" data-at="0,4000,10000" tabindex="0" ${horizontal ? 'aria-orientation="vertical"' : ""}
    aria-valuenow="1" aria-valuetext="Mon. In: 1, Out: 4">
    <div data-part="overlay" hidden>
      <i data-part="dot"></i><i data-part="dot"></i>
      <div data-part="tooltip"><div data-part="label"></div>
        <div data-part="row" data-ends="100,200,300"><span>In</span><strong data-part="value"></strong></div>
        <div data-part="row" data-ends="400,,0"><span>Out</span><strong data-part="value"></strong></div>
      </div>
    </div>
  </div>
  <p id="legend">In Out</p>
  <table data-part="values"><tbody>
    <tr><th>Mon</th><td>1</td><td>4</td></tr>
    <tr><th>Tue</th><td>2</td><td>—</td></tr>
    <tr><th>Wed</th><td>3</td><td>0</td></tr>
  </tbody></table>
</div>`

const events = `data-on-select="pick" data-on-hover="look" data-points='${JSON.stringify({
  series: ["in", "out"],
  points: [["2026-12-07", 1, 4], ["2026-12-08", 2, null], ["2026-12-09", 3, 0]],
})}'`

function mount(options) {
  const mounted = mountHook(hooks.ChartInteraction, plot(options), { rootId: "chart" })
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
  assert.equal(part("tooltip").style.translate, "0 92px")
  unmount()
})

test("the tooltip is beside the place, on the side with room, and off a wide bar", () => {
  const { part, point, unmount } = mount()
  point("pointermove", 100)
  assert.equal(part("tooltip").style.translate, "12px")
  point("pointermove", 300)
  assert.equal(part("tooltip").style.translate, "128px")

  part("overlay").style.setProperty("--lui-chart-band", "40%")
  point("pointermove", 100)
  assert.equal(part("tooltip").style.translate, "40px")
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
  const { area, key, shown, unmount } = mount()
  let outside = 0
  area.ownerDocument.addEventListener("keydown", () => (outside += 1))
  area.focus()
  key("Escape")
  assert.equal(shown(), null)
  assert.equal(outside, 0)
  key("Escape")
  assert.equal(outside, 1)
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
  area.dataset.at = "0,10000"
  el.querySelector("tbody").lastElementChild.remove()
  el.querySelector("td").textContent = "99"
  hook.updated()
  assert.equal(shown(), "Tue")
  assert.equal(area.getAttribute("aria-valuenow"), "2")
  unmount()
})

test("a patch does not open the values, and an empty chart is no error", () => {
  const { el, hook, shown, unmount } = mount()
  hook.updated()
  assert.equal(shown(), null)
  el.innerHTML = "No data"
  hook.updated()
  hook.destroyed()
  unmount()
})
