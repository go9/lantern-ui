// `LanternPicker`: opening, the dialog keys, picking into the field, and patches.

import assert from "node:assert/strict"
import test from "node:test"

import * as dates from "../../priv/static/hooks/dates.js"
import { hooks, keydown, mountHook } from "./helpers/dom.mjs"

const LanternPicker = { ...dates.LanternPicker, ...hooks.runtime }

const mounts = []

// Placing the panel ends a moment after it opens, so the page must live until then.
test.afterEach(async () => {
  await new Promise((resolve) => setTimeout(resolve, 20))
  mounts.splice(0).forEach((m) => m.unmount())
})

function mount({ value = "2026-12-24", mode = "date", panel = "" } = {}) {
  const keys = ["month", "day", "year", ...(mode === "datetime" ? ["hour", "minute", "meridiem"] : [])]
  const m = mountHook(
    LanternPicker,
    `<div id="p"><div class="lui-dtf" data-mode="${mode}"><input name="due" value="${value}">` +
      keys.map((key) => `<input data-key="${key}">`).join("") +
      `<button data-part="toggle"></button></div>` +
      `<div id="c" class="lui-cal" data-part="panel" hidden ${panel}></div></div><button id="after"></button>`
  )
  for (const name of ["Event", "Element", "HTMLElement", "Node", "getComputedStyle", "ResizeObserver"])
    globalThis[name] = m.window[name]
  const field = Object.assign(Object.create(dates.LanternDatetimeField), { el: m.el.firstElementChild })
  field.mounted()
  m.input = m.el.querySelector("input")
  m.toggle = m.el.querySelector('[data-part="toggle"]')
  m.panel = m.document.getElementById("c")
  m.day = (date) => m.panel.querySelector(`[data-date="${date}"]`)
  mounts.push(m)
  m.state = () => [!m.panel.hidden, m.toggle.getAttribute("aria-expanded")]
  return m
}

const focused = (m) => m.document.activeElement

test("the calendar is drawn when it opens, on the day of the field", () => {
  const m = mount()
  assert.deepEqual(m.state(), [false, "false"])
  assert.equal(m.panel.childElementCount, 0)
  m.toggle.click()
  assert.deepEqual(m.state(), [true, "true"])
  assert.equal(focused(m).dataset.date, "2026-12-24")
  assert.equal(focused(m).getAttribute("aria-selected"), "true")
  m.toggle.click()
  assert.deepEqual(m.state(), [false, "false"])
})

test("Alt and down opens it from the field, Escape closes it and gives the focus back", () => {
  const m = mount()
  const day = m.el.querySelector('[data-key="day"]')
  day.focus()
  keydown(m.toggle, "ArrowDown")
  assert.deepEqual(m.state(), [false, "false"])
  assert.equal(keydown(day, "ArrowDown", { altKey: true }).defaultPrevented, true)
  assert.deepEqual(m.state(), [true, "true"])
  const picked = focused(m)
  keydown(picked, "PageDown")
  keydown(day, "ArrowDown", { altKey: true }) // open already: nothing happens
  assert.equal(focused(m).dataset.date, "2027-01-24")
  assert.equal(m.input.value, "2026-12-24")
  keydown(focused(m), "Escape")
  assert.deepEqual(m.state(), [false, "false"])
  assert.equal(focused(m), day)
})

test("Tab stays inside the calendar", () => {
  const m = mount()
  m.toggle.click()
  m.panel.querySelector('[data-part="today"]').focus()
  keydown(focused(m), "Tab")
  assert.equal(focused(m).dataset.part, "prev")
  keydown(focused(m), "Tab", { shiftKey: true })
  assert.equal(focused(m).dataset.part, "today")
})

test("a press outside closes it", () => {
  const m = mount()
  m.toggle.click()
  m.document.getElementById("after").dispatchEvent(new m.window.Event("pointerdown", { bubbles: true }))
  assert.deepEqual(m.state(), [false, "false"])
})

test("picking a day fills the field, tells the form once and closes", () => {
  const m = mount()
  const heard = []
  m.document.addEventListener("change", (e) => heard.push(e.target.value))
  m.toggle.click()
  keydown(focused(m), "ArrowDown")
  focused(m).click()
  assert.equal(m.input.value, "2026-12-31")
  assert.deepEqual(heard, ["2026-12-31"])
  assert.deepEqual(m.state(), [false, "false"])
  m.toggle.click()
  assert.equal(focused(m).dataset.date, "2026-12-31")
})

test("with a time the day keeps the time, or starts at midnight, and the hour is next", () => {
  for (const [value, picked] of [
    ["2026-12-24T14:30:00.000", "2026-12-25T14:30:00.000"],
    ["", "2026-12-25T00:00:00.000"],
  ]) {
    const m = mount({ value, mode: "datetime", panel: 'data-min="2026-12-24" data-max="2026-12-26"' })
    m.toggle.click()
    m.day("2026-12-25").click()
    assert.equal(m.input.value, picked)
    assert.equal(focused(m).dataset.key, "hour")
  }
})

test("Today picks today, unless it is outside the limits", (t) => {
  t.mock.timers.enable({ apis: ["Date"], now: new Date(2026, 11, 22, 23, 30) })
  const today = (m) => m.panel.querySelector('[data-part="today"]')
  const m = mount({ value: "" })
  m.toggle.click()
  today(m).click()
  assert.equal(m.input.value, "2026-12-22")

  const late = mount({ value: "", panel: 'data-min="2026-12-23"' })
  late.toggle.click()
  assert.equal(focused(late).dataset.date, "2026-12-23")
  assert.equal(today(late).disabled, true)
})

test("a patch keeps an open calendar open, with its month and focus, and follows new limits", () => {
  const m = mount()
  m.toggle.click()
  keydown(focused(m), "PageDown")
  m.toggle.removeAttribute("aria-expanded") // the server never renders it
  m.panel.dataset.max = "2027-01-26"
  m.hook.updated()
  assert.deepEqual(m.state(), [true, "true"])
  assert.equal(focused(m).dataset.date, "2027-01-24")
  assert.equal(m.day("2027-01-27").disabled, true)
})

test("a patch that disables the picker closes the calendar", () => {
  const m = mount()
  m.toggle.click()
  m.toggle.disabled = true
  m.hook.updated()
  assert.deepEqual(m.state(), [false, "false"])
})

test("a time picker has no calendar, and destroying an open picker is safe", () => {
  const time = mountHook(LanternPicker, `<div><div class="lui-dtf"></div></div>`)
  time.hook.updated()
  time.unmount()
  const m = mount()
  m.toggle.click()
  m.hook.destroyed()
})
