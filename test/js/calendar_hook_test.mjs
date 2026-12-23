// `LanternCalendar`: paging, the APG grid keys, picking, and patches.

import assert from "node:assert/strict"
import test from "node:test"

import { LanternCalendar } from "../../priv/static/hooks/dates.js"
import { keydown, mountHook } from "./helpers/dom.mjs"

const mount = (attrs = 'data-value="2026-12-24"') =>
  mountHook(LanternCalendar, `<div id="cal" class="lui-cal" ${attrs}></div>`)

const title = (m) => m.el.querySelector("[aria-live]").textContent
const day = (m, date) => m.el.querySelector(`[data-date="${date}"]`)
const dates = (m, filter) => [...m.el.querySelectorAll(`.lui-cal-day${filter}`)].map((el) => el.dataset.date)
const focused = (m) => m.document.activeElement.dataset.date
const click = (m, part) => m.el.querySelector(`[data-part="${part}"]`).click()

// What LiveView does: merge the attributes the server changed, then call `updated`.
const patch = (m, attrs) => {
  for (const [name, value] of Object.entries(attrs))
    value == null ? m.el.removeAttribute(name) : m.el.setAttribute(name, value)
  m.hook.updated()
}

test("shows the picked day in six weeks, with one tab stop", () => {
  const m = mount()
  assert.equal(title(m), "December 2026")
  assert.equal(m.el.querySelectorAll(".lui-cal-day").length, 42)
  assert.deepEqual(dates(m, "[aria-selected]"), ["2026-12-24"])
  assert.deepEqual(dates(m, '[tabindex="0"]'), ["2026-12-24"])
  assert.equal(m.el.querySelector("[role=grid]").getAttribute("aria-label"), "December 2026")
  assert.equal(day(m, "2026-12-24").textContent, "24")
  assert.equal(day(m, "2026-12-24").getAttribute("aria-label"), "Thursday, December 24, 2026")
  assert.equal(day(m, "2027-01-01").getAttribute("aria-label"), "Friday, January 1, 2027")
  assert.equal(day(m, "2027-01-01").hasAttribute("data-outside"), true)
  assert.equal(m.el.querySelector(".lui-cal-wd").textContent, "Su")
  m.unmount()
})

test("today is the day of the browser's time zone", (t) => {
  t.mock.timers.enable({ apis: ["Date"], now: new Date(2026, 11, 22, 23, 30) })
  const m = mount("")
  assert.deepEqual(dates(m, "[aria-current=date]"), ["2026-12-22"])
  assert.deepEqual(dates(m, '[tabindex="0"]'), ["2026-12-22"])
  m.unmount()
})

for (const [key, init, to] of [
  ["ArrowLeft", {}, "2026-12-30"],
  ["ArrowRight", {}, "2027-01-01"],
  ["ArrowUp", {}, "2026-12-24"],
  ["ArrowDown", {}, "2027-01-07"],
  ["Home", {}, "2026-12-28"],
  ["End", {}, "2027-01-03"],
  ["PageUp", {}, "2026-11-30"],
  ["PageDown", {}, "2027-01-31"],
  ["PageUp", { shiftKey: true }, "2025-12-31"],
  ["PageDown", { shiftKey: true }, "2027-12-31"],
]) {
  test(`${init.shiftKey ? "Shift+" : ""}${key} moves the focus from December 31 to ${to}`, () => {
    const m = mount('data-value="2026-12-31" data-week-start="1"')
    day(m, "2026-12-31").focus()
    assert.equal(keydown(m.document.activeElement, key, init).defaultPrevented, true)
    assert.equal(focused(m), to)
    assert.deepEqual(dates(m, '[tabindex="0"]'), [to])
    m.unmount()
  })
}

test("other keys are left alone, so Enter and Space click the button", () => {
  const m = mount()
  day(m, "2026-12-24").focus()
  for (const key of ["Enter", " ", "Tab", "a"])
    assert.equal(keydown(m.document.activeElement, key).defaultPrevented, false)
  assert.equal(keydown(m.el.querySelector('[data-part="next"]'), "ArrowLeft").defaultPrevented, false)
  m.unmount()
})

test("the buttons page by a month and stop at the limits", () => {
  const m = mount('data-value="2026-12-24" data-min="2026-12-07" data-max="2027-01-15"')
  assert.equal(day(m, "2026-12-06").disabled, true)
  assert.equal(day(m, "2026-12-07").disabled, false)
  click(m, "next")
  assert.equal(title(m), "January 2027")
  assert.deepEqual(dates(m, '[tabindex="0"]'), ["2027-01-15"])
  assert.equal(day(m, "2027-01-16").disabled, true)
  assert.equal(m.el.querySelector('[data-part="next"]').disabled, true)
  assert.equal(focused(m), "2027-01-15") // a disabled button cannot keep the focus
  click(m, "prev")
  assert.equal(title(m), "December 2026")
  assert.equal(m.el.querySelector('[data-part="next"]').disabled, false)
  assert.equal(m.el.querySelector('[data-part="prev"]').disabled, true)
  patch(m, { "data-min": null })
  assert.equal(m.el.querySelector('[data-part="prev"]').disabled, false)
  m.unmount()
})

const lists = (m) => [...m.el.querySelectorAll("select")]
const choose = (m, list, value) => {
  list.value = value
  for (const type of ["input", "change"]) list.dispatchEvent(new m.window.Event(type, { bubbles: true }))
}

test("the lists go to another month or year, and a form around them hears nothing", () => {
  const m = mount('data-value="2024-02-29"')
  const heard = []
  m.document.addEventListener("change", () => heard.push("change"))
  m.document.addEventListener("input", () => heard.push("input"))
  const [months, years] = lists(m)
  assert.deepEqual([months.value, years.value], ["2", "2024"])
  assert.equal(months.selectedOptions[0].textContent, "February")
  assert.equal(years.length, 201)
  choose(m, years, "1985")
  assert.equal(title(m), "February 1985")
  assert.deepEqual(dates(m, '[tabindex="0"]'), ["1985-02-28"])
  choose(m, months, "12")
  assert.equal(title(m), "December 1985")
  assert.deepEqual(heard, [])
  click(m, "next")
  assert.deepEqual([months.value, years.value], ["1", "1986"])
  m.unmount()
})

test("the lists offer only months and years within the limits", () => {
  const m = mount('data-value="2026-12-24" data-min="2025-11-15" data-max="2027-02-10"')
  const [months, years] = lists(m)
  const open = () => [...months.options].filter((el) => !el.disabled).map((el) => el.value)
  assert.deepEqual([...years.options].map((el) => el.value), ["2025", "2026", "2027"])
  assert.equal(open().length, 12)
  choose(m, years, "2027")
  assert.equal(title(m), "February 2027") // no December there
  assert.deepEqual(open(), ["1", "2"])
  patch(m, { "data-min": null })
  assert.ok(years.length > 90)
  assert.equal(years.value, "2027")
  m.unmount()
})

test("picking a day tells the page and the server", () => {
  const m = mount('data-on-change="pick"')
  const heard = []
  m.document.addEventListener("lantern:change", (e) => heard.push(e.detail.value))
  patch(m, { "data-month": "2026-12-01" })
  day(m, "2027-01-02").click()
  assert.deepEqual(heard, ["2027-01-02"])
  assert.deepEqual(m.pushEvent, [{ event: "pick", payload: { id: "cal", value: "2027-01-02" } }])
  assert.equal(title(m), "January 2027")
  assert.deepEqual(dates(m, "[aria-selected]"), ["2027-01-02"])
  m.unmount()
})

test("with phx-target the event goes to the component, without on_change nowhere", () => {
  const m = mount('data-value="2026-12-24" data-on-change="pick" phx-target="3"')
  day(m, "2026-12-25").click()
  assert.deepEqual(m.pushEvent, [])
  assert.deepEqual(m.pushEventTo.map(({ target, event }) => [target, event]), [["3", "pick"]])
  patch(m, { "data-on-change": null })
  day(m, "2026-12-26").click()
  assert.equal(m.pushEventTo.length, 1)
  m.unmount()
})

test("a patch of something else keeps the month, the picked day and the focus", () => {
  const m = mount('data-month="2026-12-01"')
  day(m, "2026-12-25").click()
  day(m, "2026-12-25").focus()
  keydown(m.document.activeElement, "PageDown")
  patch(m, { "data-max": "2027-01-26" })
  assert.equal(title(m), "January 2027")
  assert.equal(focused(m), "2027-01-25")
  assert.equal(day(m, "2027-01-27").disabled, true)
  keydown(m.document.activeElement, "PageUp")
  assert.deepEqual(dates(m, "[aria-selected]"), ["2026-12-25"])
  m.unmount()
})

test("a patch that changes the day, the month or the week start is followed", () => {
  const m = mount()
  patch(m, { "data-value": "2027-02-03" })
  assert.equal(title(m), "February 2027")
  assert.deepEqual(dates(m, "[aria-selected]"), ["2027-02-03"])
  patch(m, { "data-month": "2027-05-01" })
  assert.equal(title(m), "May 2027")
  patch(m, { "data-week-start": "1" })
  assert.equal(m.el.querySelector(".lui-cal-wd").textContent, "Mo")
  assert.equal(dates(m, "")[0], "2027-04-26")
  patch(m, { "data-value": null })
  assert.equal(title(m), "May 2027")
  assert.deepEqual(dates(m, "[aria-selected]"), [])
  m.unmount()
})

test("the picked day that comes back from the server does not turn the page", () => {
  const m = mount()
  day(m, "2026-12-25").click()
  click(m, "next")
  patch(m, { "data-value": "2026-12-25" })
  assert.equal(title(m), "January 2027")
  patch(m, { "data-value": "2026-12-26" })
  assert.equal(title(m), "December 2026")
  m.unmount()
})

test("the names of months and days are the ones the server sent", () => {
  const m = mount('data-value="2026-12-24"')
  const words = Array.from({ length: 33 }, (_, i) => `w${i}`)
  words[26] = "%Y. %B"
  words[27] = "%A, %-d. %B %Y (%m)"
  patch(m, { "data-words": words.join("|") })
  assert.equal(m.el.querySelector("[role=grid]").getAttribute("aria-label"), "2026. w11")
  assert.equal(day(m, "2026-12-24").getAttribute("aria-label"), "w16, 24. w11 2026 (12)")
  assert.equal(m.el.querySelector(".lui-cal-wd").textContent, "w19")
  m.unmount()
})
