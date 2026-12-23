// `LanternMoney` — `<.input type="money">` groups the amount live and keeps the
// caret next to the digit the user was at.

import assert from "node:assert/strict"
import test from "node:test"

import { mountHook } from "./helpers/dom.mjs"
import { LanternMoney } from "../../assets/js/hooks/forms.js"

const fixture = (value = "", data = "") =>
  `<form><input id="amt" name="amount" type="text" value="${value}" phx-hook="LanternMoney" ${data}>` +
  `<input type="hidden" id="amt-raw" name="amount" value=""></form>`

function mount(value, data) {
  const m = mountHook(LanternMoney, fixture(value, data), { rootId: "amt" })
  m.el.focus()
  m.inputs = 0
  m.el.addEventListener("input", () => m.inputs++)
  return m
}

// What the browser does for a keystroke: insert at the caret, then fire input.
function key(m, ch) {
  const { el } = m
  const at = el.selectionStart
  const end = el.selectionEnd
  el.value = el.value.slice(0, at) + ch + el.value.slice(end)
  el.setSelectionRange(at + ch.length, at + ch.length)
  el.dispatchEvent(new m.window.Event("input", { bubbles: true }))
}

function caret(m, at, end = at) {
  m.el.setSelectionRange(at, end)
}

// Backspace / Delete: the hook may take over in beforeinput; otherwise the
// browser deletes one character and fires input.
function del(m, inputType) {
  const { el } = m
  const ev = new m.window.InputEvent("beforeinput", { inputType, bubbles: true, cancelable: true })
  if (!el.dispatchEvent(ev)) return
  const at = el.selectionStart
  const [from, to] = inputType === "deleteContentBackward" ? [at - 1, at] : [at, at + 1]
  el.value = el.value.slice(0, from) + el.value.slice(to)
  el.setSelectionRange(from, from)
  el.dispatchEvent(new m.window.Event("input", { bubbles: true }))
}

function paste(m, text) {
  const ev = new m.window.Event("paste", { bubbles: true, cancelable: true })
  ev.clipboardData = { getData: () => text }
  m.el.dispatchEvent(ev)
}

const state = (m) => [m.el.value, m.el.selectionStart]

test("typing groups thousands as the amount grows, caret stays at the end", () => {
  const m = mount()
  const seen = []
  for (const ch of "400000") {
    key(m, ch)
    seen.push(state(m))
  }
  assert.deepEqual(seen, [
    ["4", 1],
    ["40", 2],
    ["400", 3],
    ["4,000", 5],
    ["40,000", 6],
    ["400,000", 7],
  ])
  m.unmount()
})

test("typing in the middle keeps the caret after the typed digit", () => {
  const m = mount("4,000")
  caret(m, 3) // 4,0|00
  key(m, "5")
  assert.deepEqual(state(m), ["40,500", 4]) // 40,5|00
  caret(m, 0)
  key(m, "1")
  assert.deepEqual(state(m), ["140,500", 1])
  m.unmount()
})

test("letters, symbols and a decimal point in a whole-dollar field are dropped in place", () => {
  const m = mount("4,000")
  caret(m, 1)
  for (const ch of ["a", "$", ".", ","]) key(m, ch)
  assert.deepEqual(state(m), ["4,000", 1])
  m.unmount()
})

test("backspace right after a separator deletes the digit before it", () => {
  const m = mount("40,000")
  caret(m, 3) // 40,|000
  const before = m.inputs
  del(m, "deleteContentBackward")
  assert.deepEqual(state(m), ["4,000", 1]) // 4|,000
  assert.equal(m.inputs, before + 1, "fires input so phx-change still runs")
  m.unmount()
})

test("delete right before a separator deletes the digit after it", () => {
  const m = mount("40,000")
  caret(m, 2) // 40|,000
  del(m, "deleteContentForward")
  assert.deepEqual(state(m), ["4,000", 3]) // 4,0|00
  m.unmount()
})

test("plain backspace regroups", () => {
  const m = mount("400,000")
  caret(m, 7)
  del(m, "deleteContentBackward")
  assert.deepEqual(state(m), ["40,000", 6])
  m.unmount()
})

test("select-all and type replaces the amount", () => {
  const m = mount("400,000")
  caret(m, 0, 7)
  key(m, "7")
  assert.deepEqual(state(m), ["7", 1])
  m.unmount()
})

test("paste is cleaned: separators, currency and cents in a whole-dollar field", () => {
  const m = mount()
  paste(m, "4000000")
  assert.deepEqual(state(m), ["4,000,000", 9])
  caret(m, 0, 9)
  paste(m, "$4,000,000.00")
  assert.deepEqual(state(m), ["4,000,000", 9])
  m.unmount()
})

test("paste into the middle lands the caret after the pasted digits", () => {
  const m = mount("1,000")
  caret(m, 1) // 1|,000
  paste(m, "25")
  assert.deepEqual(state(m), ["125,000", 3])
  m.unmount()
})

test("decimals={2} keeps one mark and two fraction digits", () => {
  const m = mount("", 'data-decimals="2"')
  for (const ch of "1234.5.67") key(m, ch)
  assert.deepEqual(state(m), ["1,234.56", 8])
  caret(m, 0, 8)
  paste(m, "$4,000,000.00")
  assert.equal(m.el.value, "4,000,000.00")
  caret(m, 0, 12)
  key(m, ".")
  assert.deepEqual(state(m), ["0.", 2])
  m.unmount()
})

test("max digits refuses the extra keystroke", () => {
  const m = mount("999", 'data-max-digits="3"')
  caret(m, 1)
  key(m, "1")
  assert.deepEqual(state(m), ["999", 1])
  m.unmount()
})

test("separator and decimal mark follow the locale attrs", () => {
  const m = mount("", 'data-separator="." data-decimal-mark="," data-decimals="2"')
  for (const ch of "1234567,8") key(m, ch)
  assert.equal(m.el.value, "1.234.567,8")
  m.unmount()
})

test("leading zeros collapse", () => {
  const m = mount()
  for (const ch of "007") key(m, ch)
  assert.deepEqual(state(m), ["7", 1])
  m.unmount()
})

test("the raw hidden input mirrors the plain number", () => {
  const m = mount("1,000", 'data-raw data-decimals="2"')
  const hidden = m.document.getElementById("amt-raw")
  assert.equal(hidden.value, "1000", "synced on mount")
  caret(m, 5)
  for (const ch of "0.5") key(m, ch)
  assert.equal(m.el.value, "10,000.5")
  assert.equal(hidden.value, "10000.5")
  m.unmount()
})

test("a server patch is formatted only while the input is not focused", () => {
  const m = mount("4,000")
  m.el.value = "123456" // what a patch would write
  m.hook.updated()
  assert.equal(m.el.value, "123456", "focused: the user's text is left alone")
  m.el.blur()
  m.hook.updated()
  assert.equal(m.el.value, "123,456")
  m.unmount()
})

test("a reset formats the first amount again, also in the raw input", async () => {
  const m = mount("1000", "data-raw")
  key(m, "5")
  m.el.form.reset()
  await new Promise((resolve) => setTimeout(resolve, 5))
  assert.equal(m.el.value, "1,000")
  assert.equal(m.document.getElementById("amt-raw").value, "1000")
  m.unmount()
})

test("destroyed removes the listeners", () => {
  const m = mount()
  m.hook.destroyed()
  m.hook.destroyed = null
  key(m, "4")
  key(m, "000")
  assert.equal(m.el.value, "4000")
  m.unmount()
})
