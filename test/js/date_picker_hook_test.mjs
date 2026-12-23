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
  globalThis.MutationObserver = m.window.MutationObserver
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

// A period: two fields and one calendar.
function period({ from = "2026-12-20", to = "2027-01-05", panel = "" } = {}) {
  const field = (name, value, end = "") =>
    `<div class="lui-dtf" data-mode="date"><input name="${name}" value="${value}">` +
    ["month", "day", "year"].map((key) => `<input data-key="${key}">`).join("") +
    `${end}</div>`
  const m = mountHook(
    LanternPicker,
    `<div id="p">${field("from", from)}${field("to", to, '<button data-part="toggle"></button>')}` +
      `<div id="c" class="lui-cal" data-part="panel" data-range hidden ${panel}></div></div><button id="after"></button>`
  )
  for (const name of ["Event", "Element", "HTMLElement", "Node", "getComputedStyle", "ResizeObserver"])
    globalThis[name] = m.window[name]
  m.fields = [...m.el.querySelectorAll(".lui-dtf")]
  globalThis.MutationObserver = m.window.MutationObserver
  m.hooks = m.fields.map((el) => Object.assign(Object.create(dates.LanternDatetimeField), { el }))
  for (const hook of m.hooks) hook.mounted()
  m.inputs = m.fields.map((el) => el.querySelector("input"))
  m.values = () => m.inputs.map((el) => el.value)
  m.toggle = m.el.querySelector('[data-part="toggle"]')
  m.panel = m.document.getElementById("c")
  m.day = (date) => m.panel.querySelector(`[data-date="${date}"]:not([hidden])`)
  m.marked = () => {
    const all = [...m.panel.querySelectorAll('[aria-selected="true"]:not([hidden])')]
    return [all[0]?.dataset.date, all.length, all.at(-1)?.dataset.date, all.filter((el) => "between" in el.dataset).length]
  }
  m.titles = () => [...m.panel.querySelectorAll("[role=grid]")].map((el) => el.getAttribute("aria-label"))
  mounts.push(m)
  return m
}

test("a period shows two months with the days between marked, each day once", () => {
  const m = period()
  m.toggle.click()
  assert.deepEqual(m.titles(), ["December 2026", "January 2027"])
  assert.equal(m.panel.querySelectorAll(".lui-cal-title")[1].textContent, "January 2027")
  assert.deepEqual(m.marked(), ["2026-12-20", 17, "2027-01-05", 15])
  assert.equal(focused(m).dataset.date, "2026-12-20")
  assert.equal(m.panel.querySelectorAll('[data-date="2027-01-01"]:not([hidden])').length, 1)
  assert.equal(m.panel.querySelectorAll('[tabindex="0"]').length, 1)
  assert.equal(m.panel.querySelector('[data-part="today"]'), null)
})

test("the first click is the start, the second the end, and the form hears both at once", () => {
  const m = period()
  const heard = []
  m.document.addEventListener("change", () => heard.push(m.values().join()))
  m.toggle.click()
  m.day("2026-12-10").click()
  assert.deepEqual(m.marked(), ["2026-12-10", 1, "2026-12-10", 0])
  assert.equal(m.panel.hidden, false)
  assert.deepEqual(heard, [])
  m.day("2026-12-14").dispatchEvent(new m.window.Event("pointerover", { bubbles: true }))
  assert.deepEqual(m.marked(), ["2026-12-10", 5, "2026-12-14", 3])
  keydown(focused(m), "ArrowDown") // the keyboard shows the coming period too
  assert.deepEqual(m.marked(), ["2026-12-10", 8, "2026-12-17", 6])
  m.day("2027-01-02").click()
  assert.deepEqual(m.values(), ["2026-12-10", "2027-01-02"])
  assert.deepEqual([...new Set(heard)], ["2026-12-10,2027-01-02"])
  assert.equal(m.panel.hidden, true)
})

test("an end before the start changes places, clicked or typed", () => {
  const m = period({ from: "", to: "" })
  m.toggle.click()
  const [a, b] = [...m.panel.querySelectorAll(".lui-cal-day:not([hidden])")].map((el) => el.dataset.date)
  m.day(b).click()
  m.day(a).click()
  assert.deepEqual(m.values(), [a, b])

  m.fields[0].querySelector('[data-key="year"]').focus()
  keydown(focused(m), "ArrowUp")
  assert.ok(m.values()[0] > m.values()[1])
  m.fields[1].querySelector('[data-key="year"]').focus() // still at work
  assert.ok(m.values()[0] > m.values()[1])
  m.document.getElementById("after").focus()
  assert.ok(m.values()[0] < m.values()[1])
})

test("a picked period stays on show when only its input was patched", async () => {
  const m = period({ from: "2026-12-01", to: "2026-12-22" })
  const pick = async (day) => {
    m.toggle.click()
    m.day(day).click()
    m.day(day).click()
    // What LiveView does: a patch while the old value is still there, and then the answer, for
    // which it patches the input alone and tells no hook.
    for (const hook of m.hooks) hook.updated()
    for (const input of m.inputs) input.setAttribute("value", day)
    await new Promise((resolve) => setTimeout(resolve))
  }
  await pick("2026-12-08")
  await pick("2026-12-05")
  assert.deepEqual(m.values(), ["2026-12-05", "2026-12-05"])
  assert.equal([...m.fields[1].querySelectorAll("[data-key]")].map((el) => el.value).join("/"), "12/05/2026")

  m.inputs[1].setAttribute("value", "2026-12-31") // the server has the last word
  await new Promise((resolve) => setTimeout(resolve))
  assert.equal(m.fields[1].querySelector('[data-key="day"]').value, "31")
})

test("leaving halfway keeps the old period", () => {
  const m = period()
  m.toggle.click()
  m.day("2026-12-10").click()
  keydown(focused(m), "Escape")
  assert.deepEqual(m.values(), ["2026-12-20", "2027-01-05"])
  m.toggle.click()
  assert.deepEqual(m.marked(), ["2026-12-20", 17, "2027-01-05", 15])
})

test("the pages of a period turn one month, and moving within the two turns none", () => {
  const m = period({ panel: 'data-min="2026-11-10" data-max="2027-02-20"' })
  m.toggle.click()
  const part = (name) => m.panel.querySelector(`[data-part="${name}"]`)
  keydown(focused(m), "PageDown")
  assert.deepEqual([m.titles()[0], focused(m).dataset.date], ["December 2026", "2027-01-20"])
  keydown(focused(m), "PageDown")
  assert.deepEqual([m.titles()[0], focused(m).dataset.date], ["January 2027", "2027-02-20"])
  assert.equal(part("next").disabled, true)
  part("prev").click()
  part("prev").click()
  assert.deepEqual(m.titles(), ["November 2026", "December 2026"])
  assert.equal(part("prev").disabled, true)
})

test("on a phone a period shows one month", () => {
  const m = period()
  m.toggle.click()
  m.panel.querySelectorAll("[role=grid]")[1].style.display = "none"
  keydown(focused(m), "PageDown")
  assert.equal(m.titles()[0], "January 2027")
  assert.equal(focused(m).dataset.date, "2027-01-20")
})

test("Alt and down in the second field opens on the last day", () => {
  const m = period()
  const day = m.fields[1].querySelector('[data-key="day"]')
  day.focus()
  keydown(day, "ArrowDown", { altKey: true })
  assert.equal(focused(m).dataset.date, "2027-01-05")
})
