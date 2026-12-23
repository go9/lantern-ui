import assert from "node:assert/strict"
import { afterEach, test } from "node:test"
import { keydown, mountHook } from "./helpers/dom.mjs"
import { LanternTags } from "../../assets/js/hooks/tags_input.js"

let ctx, sent
afterEach(() => ctx.unmount())

const li = (tag) => `<li><span>${tag}</span><button aria-label="Remove ${tag}"></button><input type="hidden" name="t[]" value="${tag}"></li>`
function mount(...tags) {
  ctx = mountHook(LanternTags, `<div data-added="%{tags} added" data-removed="%{tags} removed" data-there="%{tags} is already there" data-value='${JSON.stringify(tags)}'><div class="lui-input-wrap"><input type="hidden" name="t[]" value="">
    <ul>${tags.map(li).join("")}</ul><template>${li("%{tag}")}</template><input type="text"></div><span role="status"></span></div>`)
  globalThis.Event = ctx.window.Event
  sent = 0
  ctx.window.addEventListener("input", () => sent++)
  return ctx.el.querySelector("[type=text]")
}
const tags = () => [...ctx.el.querySelectorAll("ul input")].map((i) => i.value)
const status = () => ctx.el.querySelector("[role=status]").textContent
const type = (input, value, init = {}) => {
  input.value = value
  input.dispatchEvent(new ctx.window.InputEvent("input", { bubbles: true, ...init }))
}

test("Enter and a comma add, once, and the text itself is not sent", () => {
  const input = mount("bug")
  type(input, "urgent")
  assert.equal(sent, 0)
  assert.ok(keydown(input, "Enter").defaultPrevented)
  assert.deepEqual(tags(), ["bug", "urgent"])
  assert.equal(sent, 1)
  assert.equal(status(), "urgent added")
  assert.equal(ctx.el.querySelector("li:last-child button").getAttribute("aria-label"), "Remove urgent")
  type(input, " later ,")
  assert.deepEqual(tags(), ["bug", "urgent", "later"])
  assert.equal(input.value, "")
  type(input, "bug,")
  assert.equal(tags().length, 3)
  assert.equal(status(), "bug is already there")
  assert.ok(!keydown(input, "Enter").defaultPrevented) // empty: the form may submit
})

test("not while composing, such as Japanese", () => {
  const input = mount()
  type(input, "日,", { isComposing: true })
  keydown(input, "Enter", { isComposing: true })
  assert.deepEqual(tags(), [])
})

test("Backspace removes the last, only in an empty field and not when held", () => {
  const input = mount("a", "b")
  type(input, "x")
  keydown(input, "Backspace")
  input.value = ""
  keydown(input, "Backspace", { repeat: true })
  assert.deepEqual(tags(), ["a", "b"])
  keydown(input, "Backspace")
  assert.deepEqual(tags(), ["a"])
  assert.equal(status(), "b removed")
})

test("pasting splits, and leaving the field keeps what was typed", () => {
  const input = mount()
  const paste = new ctx.window.Event("paste", { bubbles: true, cancelable: true })
  paste.clipboardData = { getData: () => "a, b\nc\td,,a" }
  input.dispatchEvent(paste)
  assert.deepEqual(tags(), ["a", "b", "c", "d"])
  input.value = "e"
  input.dispatchEvent(new ctx.window.Event("focusout", { bubbles: true }))
  assert.deepEqual(tags(), ["a", "b", "c", "d", "e"])
})

test("the arrows reach a tag to remove it, and focus stays near", () => {
  const input = mount("a", "b", "c")
  const at = () => ctx.document.activeElement.getAttribute("aria-label")
  input.focus()
  keydown(input, "ArrowLeft")
  keydown(ctx.document.activeElement, "ArrowLeft")
  assert.equal(at(), "Remove b")
  keydown(ctx.document.activeElement, "Delete")
  assert.deepEqual(tags(), ["a", "c"])
  assert.equal(at(), "Remove c")
  keydown(ctx.document.activeElement, "ArrowRight")
  assert.equal(ctx.document.activeElement, input)
  ctx.el.querySelector("button").click()
  assert.deepEqual(tags(), ["c"])
  assert.equal(ctx.document.activeElement, input)
})

test("a patch keeps the tags, unless the server has another list", () => {
  const input = mount("a")
  type(input, "b,")
  ctx.hook.updated()
  assert.deepEqual(tags(), ["a", "b"])
  const button = ctx.el.querySelector("button")
  ctx.el.dataset.value = '["a","b"]'
  ctx.hook.updated()
  assert.equal(ctx.el.querySelector("button"), button) // the same list keeps the focus
  ctx.el.dataset.value = '["x"]'
  ctx.hook.updated()
  assert.deepEqual(tags(), ["x"])
})

test("the cross removes its tag while there is text in the field", () => {
  const input = mount("a", "b")
  input.focus()
  type(input, "new")
  const cross = ctx.el.querySelector("li button")
  // The browser moves the focus on mousedown, and clicks what is still there on mouseup.
  const down = new ctx.window.MouseEvent("mousedown", { bubbles: true, cancelable: true })
  if (cross.dispatchEvent(down)) input.dispatchEvent(new ctx.window.Event("focusout", { bubbles: true }))
  cross.click()
  assert.deepEqual(tags(), ["b"])
  assert.equal(input.value, "new")
})
