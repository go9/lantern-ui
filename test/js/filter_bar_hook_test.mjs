import assert from "node:assert/strict"
import { test } from "node:test"
import { keydown, mountHook, sleep, type } from "./helpers/dom.mjs"
import { LanternFilterBar } from "../../priv/static/hooks/filter_bar.js"

const option = (id, text, attrs) => `<button type="button" role="option" id="${id}" ${attrs}>${text}</button>`
const html = `<div>
  <span class="chip"><button data-part="remove" type="button"></button></span>
  <div class="lui-popover" id="f-add">
    <div data-part="trigger"><button type="button" id="add">Filter</button></div>
    <div data-part="content">
      <button type="button" data-part="back" hidden></button><input placeholder="Add filter…">
      <div role="listbox">
        ${option("status", "Status", 'data-open="status" data-placeholder="Filter by status…"')}
        ${option("done", "Done", 'data-of="status" hidden')}${option("open", "Open", 'data-of="status" hidden')}
        ${option("owner", "Owner", 'data-open="owner" data-placeholder="Filter by owner…"')}
        ${option("mira", "Mira", 'data-of="owner" data-close hidden')}
      </div>
      <p data-part="empty" hidden></p>
    </div>
  </div></div>`

const bar = async (fn) => {
  const h = mountHook(LanternFilterBar, html)
  const $ = (sel) => h.document.querySelector(sel)
  const shown = () => [...h.document.querySelectorAll('[role="option"]')].filter((o) => !o.hidden).map((o) => o.id)
  try {
    await fn({ ...h, $, shown, field: $("input"), active: () => $("[data-active]")?.id })
  } finally {
    h.unmount()
  }
}

test("a filter opens its values, and typing filters them", () =>
  bar(({ $, shown, field, active, document }) => {
    assert.deepEqual(shown(), ["status", "owner"])
    field.focus()
    keydown(field, "Enter")
    assert.deepEqual(shown(), ["done", "open"])
    assert.equal(field.placeholder, "Filter by status…")
    assert.equal($('[data-part="back"]').hidden, false)
    assert.equal(document.activeElement, field)

    type(field, "op")
    assert.deepEqual(shown(), ["open"])
    assert.equal(active(), "open")
    assert.equal(field.getAttribute("aria-activedescendant"), "open")
    type(field, "zz")
    assert.equal($('[data-part="empty"]').hidden, false)
    assert.equal(field.getAttribute("aria-expanded"), "false")
  }))

test("Backspace, Escape and the button go back, and opening starts at the filters", () =>
  bar(({ $, shown, field }) => {
    const open = () => $("#status").click()
    field.focus()
    open()
    keydown(field, "Backspace")
    assert.deepEqual(shown(), ["status", "owner"])
    open()
    assert.equal(keydown(field, "Escape").defaultPrevented, true)
    assert.deepEqual(shown(), ["status", "owner"])
    assert.equal(keydown(field, "Escape").defaultPrevented, false, "the second one is for the popover")
    open()
    $('[data-part="back"]').click()
    assert.equal(field.placeholder, "Add filter…")
    open()
    $("#add").click()
    assert.deepEqual(shown(), ["status", "owner"])
  }))

test("a patch keeps the open filter, the text and the marked option", () =>
  bar(({ $, hook, shown, field, active }) => {
    field.focus()
    $("#status").click()
    keydown(field, "ArrowDown")
    assert.equal(active(), "open")
    for (const id of ["done", "open"]) $("#" + id).hidden = true
    $("#status").hidden = false
    hook.updated()
    assert.deepEqual(shown(), ["done", "open"])
    assert.equal(active(), "open")
  }))

test("one choice closes the popover, and the focus stays when a chip goes", () =>
  bar(async ({ $, hook, document }) => {
    let closed = 0
    $("#f-add").addEventListener("lantern:dialog:close", () => closed++)
    $("#status").click()
    $("#done").click()
    await sleep(5)
    assert.equal(closed, 0)
    $("#add").click()
    $("#owner").click()
    $("#mira").click()
    await sleep(5)
    assert.equal(closed, 1)

    const remove = $('[data-part="remove"]')
    remove.focus()
    remove.click()
    $(".chip").remove()
    hook.updated()
    assert.equal(document.activeElement.id, "add")
  }))
