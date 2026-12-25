// `LanternDatetimeField`: typing, the APG spinbutton keys, the events a form gets, and patches.

import assert from "node:assert/strict"
import test from "node:test"

import * as dates from "../../priv/static/hooks/dates.js"
import { keydown, mountHook } from "./helpers/dom.mjs"

const DATE = ["month", "day", "year"]
const TIME = ["hour", "minute", "meridiem"]
const CLOCK = ["hour", "minute"]
const DMY = ["day", "month", "year"]

// The hook watches its input from the start, so this comes before the mount.
globalThis.MutationObserver = class {
  observe() {}
}

function mount(value = "", mode = "date", keys = { date: DATE, time: TIME, datetime: [...DATE, ...TIME] }[mode]) {
  const parts = keys.map((key) => `<input data-key="${key}">`).join("")
  const m = mountHook(
    dates.LanternDatetimeField,
    `<form><div id="f" data-mode="${mode}"><input id="due" name="due" value="${value}">${parts}` +
      `<button type="button" data-part="clear"></button></div><button id="after"></button></form>`,
    { rootId: "f" }
  )
  globalThis.Event = m.window.Event
  m.input = m.document.getElementById("due")
  m.part = (key) => m.el.querySelector(`[data-key="${key}"]`)
  m.shown = () => [...m.el.querySelectorAll("[data-key]")].map((el) => el.value).join(" ")
  m.focused = () => m.document.activeElement.dataset.key || m.document.activeElement.id
  // What a form with phx-change hears.
  m.heard = []
  for (const type of ["input", "change"])
    m.document.addEventListener(type, (e) => m.heard.push(`${type} ${e.target.name} ${e.target.value}`))
  return m
}

// What the browser does for each key: replace the selection, then fire `input`.
function type(m, text) {
  for (const data of text) {
    const el = m.document.activeElement
    const event = new m.window.InputEvent("beforeinput", { data, bubbles: true, cancelable: true })
    if (!el.dispatchEvent(event)) continue
    el.setRangeText(data, el.selectionStart, el.selectionEnd, "end")
    el.dispatchEvent(new m.window.InputEvent("input", { data, bubbles: true }))
  }
}

function backspace(m) {
  const init = { inputType: "deleteContentBackward", bubbles: true, cancelable: true }
  assert.equal(m.document.activeElement.dispatchEvent(new m.window.InputEvent("beforeinput", init)), false)
}

// A patch that does not touch the value still puts the server's copy back.
function patch(m, value = m.input.defaultValue) {
  m.input.setAttribute("value", value)
  m.input.value = value
  for (const el of m.el.querySelectorAll("[data-key]")) if (el !== m.document.activeElement) el.value = ""
  m.hook.updated()
}

test("a typed date moves on by itself and reaches the form once", () => {
  const m = mount()
  m.part("month").focus()
  type(m, "12242026")
  assert.equal(m.input.value, "2026-12-24")
  assert.equal(m.focused(), "year")
  assert.deepEqual(m.heard, ["input due 2026-12-24", "change due 2026-12-24"])
  m.unmount()
})

test("one digit is enough when no other can follow, or before a separator", () => {
  const m = mount()
  m.part("month").focus()
  type(m, "1/5/27")
  assert.equal(m.shown(), "01 05 27")
  m.document.getElementById("after").focus()
  assert.equal(m.input.value, "2027-01-05")
  m.part("month").focus()
  type(m, "4")
  assert.equal(m.focused(), "day")
  type(m, "/x-")
  assert.equal(m.focused(), "day")
  assert.equal(m.input.value, "2027-04-05")
  type(m, "39") // no 39th, so it is the 9th
  assert.equal(m.input.value, "2027-04-09")
  m.unmount()
})

test("the first part is the tab stop, and a click goes to the part, or to the first empty one", () => {
  const m = mount("", "datetime")
  assert.deepEqual([...m.el.querySelectorAll('[tabindex="0"]')].map((el) => el.dataset.key), ["month"])
  m.part("month").focus()
  type(m, "12")
  m.document.getElementById("after").focus()
  m.el.click()
  assert.equal(m.focused(), "day")
  m.part("month").focus()
  m.part("month").setSelectionRange(2, 2)
  m.part("month").click()
  assert.equal(m.part("month").selectionStart, 0)
  const button = m.el.querySelector("button")
  m.part("day").focus()
  button.focus()
  assert.equal(m.part("day").tabIndex, 0)
  assert.equal(keydown(button, "ArrowDown").defaultPrevented, false)
  m.unmount()
})

test("a date without its time is no value yet", () => {
  const m = mount("", "datetime")
  m.part("month").focus()
  type(m, "12242026")
  m.part("hour").focus()
  assert.equal(m.input.value, "")
  type(m, "5")
  assert.equal(m.shown(), "12 24 2026 05  AM")
  type(m, "30")
  assert.equal(m.input.value, "2026-12-24T05:30:00.000")
  m.unmount()
})

test("a value that cannot be is put right: February 31, month 0", () => {
  const m = mount()
  m.part("month").focus()
  type(m, "02312026")
  assert.equal(m.input.value, "2026-02-28")
  m.part("month").focus()
  type(m, "00")
  assert.equal(m.input.value, "2026-01-28")
  m.unmount()
})

test("a typed time is before noon until P is typed", () => {
  const m = mount("", "time")
  m.part("hour").focus()
  type(m, "8:45")
  assert.equal(m.input.value, "08:45:00.000")
  assert.equal(m.focused(), "meridiem")
  type(m, "p")
  assert.equal(m.input.value, "20:45:00.000")
  assert.equal(m.shown(), "08 45 PM")
  m.unmount()
})

test("up and down change a part and wrap, also at the end of a month", () => {
  const m = mount("2026-02-28")
  m.part("day").focus()
  keydown(m.part("day"), "ArrowUp")
  assert.equal(m.input.value, "2026-02-01")
  keydown(m.part("day"), "ArrowDown")
  assert.equal(m.input.value, "2026-02-28")
  assert.equal(m.part("day").getAttribute("aria-valuenow"), "28")
  assert.equal(m.part("day").selectionEnd - m.part("day").selectionStart, 2)
  m.unmount()

  const t = mount("23:59:00.000", "time")
  t.part("minute").focus()
  keydown(t.part("minute"), "ArrowUp")
  assert.equal(t.input.value, "23:00:00.000")
  t.part("meridiem").focus()
  keydown(t.part("meridiem"), "ArrowUp")
  assert.equal(t.input.value, "11:00:00.000")
  assert.equal(t.part("meridiem").getAttribute("aria-valuetext"), "AM")
  t.unmount()
})

test("an empty year starts at this year, another part at its end", () => {
  const m = mount()
  m.part("year").focus()
  keydown(m.part("year"), "ArrowUp")
  assert.equal(m.part("year").value, String(new Date().getFullYear()))
  keydown(m.part("month"), "ArrowDown")
  assert.equal(m.part("month").value, "12")
  m.unmount()
})

test("left, right and Backspace move, and only the part they leave is a tab stop", () => {
  const m = mount("2026-12-24")
  m.part("month").focus()
  assert.equal(keydown(m.part("month"), "ArrowRight").defaultPrevented, true)
  assert.equal(m.focused(), "day")
  assert.equal(keydown(m.part("day"), "5").defaultPrevented, false)
  assert.equal(m.shown(), "12 24 2026")
  assert.deepEqual([...m.el.querySelectorAll('[tabindex="0"]')].map((el) => el.dataset.key), ["day"])
  m.part("day").setSelectionRange(2, 2)
  backspace(m)
  assert.equal(m.part("day").value, "")
  assert.equal(m.input.value, "")
  assert.equal(m.part("day").getAttribute("aria-valuetext"), "empty")
  // The browser would delete in the part that has the focus by then.
  assert.equal(keydown(m.part("day"), "Backspace").defaultPrevented, true)
  assert.equal(m.focused(), "month")
  keydown(m.part("month"), "ArrowLeft")
  assert.equal(m.focused(), "month")
  m.unmount()
})

test("Enter takes the typed part before the form is sent", () => {
  const m = mount("2026-12-24")
  m.part("month").focus()
  type(m, "1")
  assert.equal(m.input.value, "2026-12-24")
  assert.equal(keydown(m.part("month"), "Enter").defaultPrevented, false)
  assert.equal(m.input.value, "2026-01-24")
  m.unmount()
})

test("a half-filled field cannot be sent, an empty one can", () => {
  const m = mount()
  assert.equal(m.input.checkValidity(), true)
  m.part("month").focus()
  type(m, "12")
  assert.equal(m.input.checkValidity(), false)
  m.input.focus() // where the browser goes after a failed check, and the label
  assert.equal(m.focused(), "day")
  m.el.querySelector('[data-part="clear"]').click()
  assert.equal(m.input.checkValidity(), true)
  assert.equal(m.shown().trim(), "")
  assert.equal(m.focused(), "month")
  assert.deepEqual(m.heard, [])
  m.unmount()
})

test("clear empties a value and tells the form", () => {
  const m = mount("2026-12-24")
  const heard = []
  m.document.addEventListener("lantern:change", (e) => heard.push(e.detail.value))
  m.el.querySelector('[data-part="clear"]').click()
  assert.deepEqual(m.heard, ["input due ", "change due "])
  assert.deepEqual(heard, [null])
  m.unmount()
})

test("focus alone changes nothing, not even hidden microseconds", () => {
  const m = mount("08:45:30.123456", "time")
  m.part("hour").focus()
  m.document.getElementById("after").focus()
  assert.equal(m.input.value, "08:45:30.123456")
  assert.deepEqual(m.heard, [])
  m.part("minute").focus()
  keydown(m.part("minute"), "ArrowUp")
  assert.equal(m.input.value, "08:46:30.123")
  m.unmount()
})

test("leaving the field fires blur on the input, for phx-debounce", () => {
  const m = mount()
  let blurs = 0
  m.input.addEventListener("blur", () => blurs++)
  m.part("month").focus()
  m.part("day").focus()
  assert.equal(blurs, 0)
  m.document.getElementById("after").focus()
  assert.equal(blurs, 1)
  m.unmount()
})

test("a patch of something else keeps the edits, the focus and a digit just typed", () => {
  const m = mount("2026-12-24")
  m.part("month").focus()
  type(m, "11")
  type(m, "3")
  patch(m)
  assert.equal(m.shown(), "11 3 2026")
  assert.equal(m.input.value, "2026-11-24")
  assert.equal(m.focused(), "day")
  type(m, "0")
  assert.equal(m.input.value, "2026-11-30")
  m.unmount()
})

test("a patch that changes the value is followed", () => {
  const m = mount("2026-12-24")
  m.part("month").focus()
  type(m, "11")
  patch(m, "2027-01-02")
  assert.equal(m.shown(), "01 02 2027")
  assert.equal(m.input.value, "2027-01-02")
  patch(m, "")
  assert.equal(m.shown().trim(), "")
  assert.equal(m.input.value, "")
  m.unmount()
})

test("the reset of a form brings the first value back", async () => {
  const m = mount("2026-12-24")
  m.part("month").focus()
  type(m, "11")
  m.input.form.reset()
  await new Promise((resolve) => setTimeout(resolve))
  assert.equal(m.input.value, "2026-12-24")
  assert.equal(m.shown(), "12 24 2026")
  m.unmount()
})

test("February 29 can be typed over a date of a year without it", () => {
  const m = mount("2026-12-24")
  m.part("month").focus()
  type(m, "02292028")
  assert.equal(m.input.value, "2028-02-29")
  assert.deepEqual([...new Set(m.heard)].filter((text) => /-2[89]$/.test(text)), ["input due 2028-02-29", "change due 2028-02-29"])
  m.unmount()

  const left = mount("2026-12-24")
  left.part("month").focus()
  type(left, "0229")
  assert.equal(left.shown(), "02 29 2026")
  assert.equal(left.heard.includes("change due 2026-02-28"), false) // not while 29 is on show
  left.document.getElementById("after").focus()
  assert.equal(left.shown(), "02 28 2026")
  assert.equal(left.heard.at(-1), "change due 2026-02-28")
  left.unmount()

  const sent = mount("2026-12-24")
  sent.part("month").focus()
  type(sent, "0229")
  keydown(sent.part("year"), "Enter")
  assert.equal(sent.shown(), "02 28 2026")
  assert.equal(sent.input.value, "2026-02-28")
  sent.unmount()
})

test("a second digit that does not fit starts the part again", () => {
  const m = mount("2026-12-24")
  m.part("month").focus()
  type(m, "13")
  assert.equal(m.shown(), "03 24 2026") // March, not January 3
  assert.equal(m.focused(), "day")
  m.unmount()

  const other = mount("2026-12-24", "date", DMY)
  other.part("day").focus()
  type(other, "39")
  assert.equal(other.shown(), "09 12 2026")
  other.unmount()
})

test("a second click on a part does not change what the next digits do", () => {
  const m = mount("2026-12-24")
  const click = (caret) => {
    m.part("day").focus()
    m.part("day").click()
    m.part("day").setSelectionRange(caret, caret) // Chrome drops the selection after the click
  }
  click(2)
  click(0)
  type(m, "3")
  assert.equal(m.shown(), "12 3 2026")
  assert.equal(m.focused(), "day")
  click(0) // the 3 is taken, and the next digit starts again
  assert.equal(m.input.value, "2026-12-03")
  type(m, "15")
  assert.equal(m.input.value, "2026-12-15")
  m.unmount()
})

test("deleting one part keeps the others, also when the server sends the value back", () => {
  const m = mount("2026-12-24")
  m.part("day").focus()
  backspace(m)
  assert.deepEqual(m.heard, ["input due ", "change due "])
  patch(m, "")
  assert.equal(m.shown(), "12  2026")
  type(m, "31")
  assert.equal(m.input.value, "2026-12-31")
  patch(m, "2026-12-31")
  patch(m, "")
  assert.equal(m.shown().trim(), "")
  m.unmount()
})

test("Home and End go to the smallest and largest value of a part", () => {
  const m = mount("2026-02-10T14:30:00.000", "datetime")
  const press = (key, name) => {
    m.part(key).focus()
    assert.equal(keydown(m.part(key), name).defaultPrevented, key !== "year")
    return m.part(key).value
  }
  assert.deepEqual([press("day", "End"), press("day", "Home")], ["28", "01"])
  assert.deepEqual([press("month", "End"), press("month", "Home")], ["12", "01"])
  assert.deepEqual([press("minute", "End"), press("minute", "Home")], ["59", "00"])
  assert.deepEqual([press("meridiem", "Home"), press("meridiem", "End")], ["AM", "PM"])
  assert.deepEqual([press("year", "Home"), press("year", "End")], ["2026", "2026"])
  assert.equal(m.input.value, "2026-01-01T14:00:00.000")
  m.unmount()
})

test("a field that is gone no longer listens to its form", async () => {
  const m = mount("2026-12-24")
  m.hook.destroyed()
  let updates = 0
  m.hook.updated = () => updates++
  m.input.form.reset()
  await new Promise((resolve) => setTimeout(resolve))
  assert.equal(updates, 0)
  m.unmount()
})

// LiveView keeps an element with the same id: the input of the field becomes the hidden one of the
// page. A write to the value of a hidden input changes its attribute, which froze the page.
test("a field whose input went elsewhere leaves it alone, before and after it is gone", async () => {
  const m = mount("2027-01-24")
  let calls = 0
  m.hook.updated = () => calls++
  const change = async (value) => {
    m.input.setAttribute("value", value)
    await new Promise((resolve) => setTimeout(resolve))
    return calls
  }
  assert.equal(await change("2027-01-25"), 1)
  m.el.after(m.input)
  assert.equal(await change("2027-01-26"), 1)
  m.el.append(m.input)
  m.hook.destroyed()
  assert.equal(await change("2027-01-27"), 1)
  m.unmount()
})

test("the parts can stand in another order, with another separator", () => {
  const m = mount("2026-12-24", "date", ["day", "month", "year"])
  m.part("day").focus()
  type(m, "29.2.2028")
  m.document.getElementById("after").focus()
  assert.equal(m.input.value, "2028-02-29")
  m.part("day").focus()
  type(m, "3.9.2027")
  assert.equal(m.input.value, "2027-09-03")
  m.unmount()

  const iso = mount("2026-12-24", "date", ["year", "month", "day"])
  iso.part("year").focus()
  type(iso, "20280229")
  assert.equal(iso.input.value, "2028-02-29")
  iso.unmount()
})

for (const [typed, value] of [
  ["1430", "14:30"], ["0830", "08:30"], ["830", "08:30"], ["2030", "20:30"], ["2359", "23:59"],
  ["0015", "00:15"], ["1230", "12:30"], ["2:45", "02:45"], ["930", "09:30"],
])
  test(`${typed} is ${value} on both clocks`, () => {
    for (const keys of [TIME, CLOCK]) {
      const m = mount("", "time", keys)
      m.part("hour").focus()
      type(m, typed)
      assert.equal(m.input.value, `${value}:00.000`)
      m.unmount()
    }
  })

test("230p stays half past two, and 1430 also replaces a time", () => {
  const m = mount("", "time")
  m.part("hour").focus()
  type(m, "230p")
  assert.equal(m.input.value, "14:30:00.000")
  m.part("hour").focus()
  type(m, "830a")
  assert.equal(m.shown(), "08 30 AM")
  m.part("hour").focus()
  type(m, "1430")
  assert.equal(m.shown(), "02 30 PM")
  m.part("hour").focus()
  type(m, "2:03") // a separator says that the hour is done
  type(m, "0")
  assert.equal(m.shown(), "02 03 PM")
  m.unmount()

  const long = mount("", "time", ["hour", "minute", "second", "millisecond", "meridiem"])
  long.part("hour").focus()
  type(long, "203015250")
  assert.equal(long.input.value, "20:30:15.250")
  long.unmount()
})

test("on a clock of 24 hours the hour starts at 0", () => {
  const m = mount("2026-12-24T14:30:00.000", "datetime", [...DATE, ...CLOCK])
  assert.equal(m.shown(), "12 24 2026 14 30")
  const hour = m.part("hour")
  hour.focus()
  keydown(hour, "End")
  assert.equal(hour.value, "23")
  keydown(hour, "ArrowUp")
  assert.equal(m.input.value, "2026-12-24T00:30:00.000")
  assert.equal(hour.getAttribute("aria-valuenow"), "0")
  keydown(hour, "ArrowDown")
  assert.equal(m.input.value, "2026-12-24T23:30:00.000")
  type(m, "245") // no hour 24, so 2:45
  m.document.getElementById("after").focus()
  assert.equal(m.shown(), "12 24 2026 02 45")
  m.unmount()
})

test("the parts bring up the number keys of a phone, and speak the language of the page", () => {
  const m = mount("", "time")
  assert.equal(m.part("hour").inputMode, "numeric")
  assert.notEqual(m.part("meridiem").inputMode, "numeric")
  assert.equal(m.part("hour").getAttribute("aria-valuetext"), "empty")
  m.el.dataset.words = "leer|Bitte alles ausfüllen."
  m.hook.updated()
  assert.equal(m.part("hour").getAttribute("aria-valuetext"), "leer")
  m.part("hour").focus()
  type(m, "8")
  assert.equal(m.input.validationMessage, "Bitte alles ausfüllen.")
  m.unmount()
})

function paste(m, key, text) {
  m.part(key).focus()
  const event = new m.window.Event("paste", { bubbles: true, cancelable: true })
  event.clipboardData = { getData: () => text }
  m.part(key).dispatchEvent(event)
  assert.equal(event.defaultPrevented, true)
}

for (const [mode, keys, text, value] of [
  ["date", DATE, "2027-03-15", "2027-03-15"],
  ["date", DATE, " 03/15/2027 ", "2027-03-15"],
  ["date", DATE, "3/5/27", "2027-03-05"],
  ["date", DATE, "03152027", "2027-03-15"],
  ["date", DATE, "2027-03-15T14:30:00Z", "2027-03-15"],
  ["date", DMY, "15.03.2027", "2027-03-15"],
  ["date", DMY, "2027-03-15", "2027-03-15"],
  ["datetime", [...DATE, ...TIME], "2027-03-15T14:30:05.123456", "2027-03-15T14:30:05.123"],
  ["datetime", [...DATE, ...TIME], "2027-03-15T14:30:00+02:00", "2027-03-15T14:30:00.000"],
  ["datetime", [...DATE, ...TIME], "03/15/2027, 02:30 PM", "2027-03-15T14:30:00.000"],
  ["datetime", [...DATE, ...CLOCK], "03/15/2027 12:30 a.m.", "2027-03-15T00:30:00.000"],
  ["time", TIME, "14:30", "14:30:00.000"],
  ["time", CLOCK, "2:30 pm", "14:30:00.000"],
  ["time", TIME, "1430", "14:30:00.000"],
  ["time", TIME, "2027-03-15T14:30:00.000", "14:30:00.000"],
])
  test(`pasting ${text} into a ${mode} that starts with ${keys[0]}`, () => {
    const m = mount("", mode, keys)
    paste(m, keys[1], text)
    assert.equal(m.input.value, value)
    assert.deepEqual(m.heard, [`input due ${value}`, `change due ${value}`])
    m.unmount()
  })

test("pasted text that is no date changes nothing, a lone number fills its part", () => {
  const m = mount("2026-12-24")
  for (const text of ["", "soon", "15/03/2027", "2027-02-30", "12/2027", "-1", "20270315x", "14:30"]) paste(m, "month", text)
  assert.equal(m.shown(), "12 24 2026")
  assert.deepEqual(m.heard, [])
  paste(m, "day", "15")
  assert.equal(m.input.value, "2026-12-15")
  paste(m, "year", "2030")
  assert.equal(m.input.value, "2030-12-15")
  m.unmount()

  const at = mount("2026-12-24T08:45:00.000", "datetime")
  paste(at, "day", "2027-03-15")
  assert.equal(at.input.value, "2027-03-15T08:45:00.000")
  paste(at, "month", "14:30")
  assert.equal(at.input.value, "2027-03-15T14:30:00.000")
  paste(at, "hour", "2:15 am")
  assert.equal(at.input.value, "2027-03-15T02:15:00.000")
  paste(at, "hour", "1640")
  assert.equal(at.input.value, "2027-03-15T16:40:00.000")
  at.unmount()

  const empty = mount("", "datetime")
  paste(empty, "month", "14:30")
  assert.equal(empty.shown(), "   02 30 PM")
  assert.equal(empty.input.value, "")
  empty.unmount()
})
