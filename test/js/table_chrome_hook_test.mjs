// `LanternTableChrome` against a real DOM.
//
// The HEEx tests in `data_table_chrome_test.exs` assert on the markup the
// chrome row renders — the parts, the fields, the `data-keep-filters` payload.
// None of them can run the hook, and the hook is where the URL is actually
// built. A `searchable` filter shipped broken for exactly that reason: it
// renders a `select` component, which keeps its value on a hidden native
// `<select>`, but the hook only ever read `input[data-part="value"]` — the
// shape the datetime and autocomplete controls use. Picking an option silently
// applied nothing. These tests drive the hook and assert on the URL it patches
// to, which is the thing a user is affected by.

import assert from "node:assert/strict"
import test from "node:test"

import { hooks, mountHook } from "./helpers/dom.mjs"

const definition = hooks.LanternTableChrome

/**
 * Mount the chrome row and capture the URLs it patches to instead of letting it
 * click a `data-phx-link` anchor at a LiveSocket that is not there.
 */
function mountChrome(html, { params = {}, keepFilters = [] } = {}) {
  const attrs = [
    `data-path="/settlements"`,
    `data-params='${JSON.stringify(params)}'`,
    `data-keep-filters='${JSON.stringify(keepFilters)}'`,
  ].join(" ")

  const mount = mountHook(
    definition,
    `<div id="chrome" ${attrs}><div class="lui-dt-filterpanel-inner">${html}` +
      `<button type="button" data-part="apply-filters">Apply</button></div></div>`,
    { rootId: "chrome" }
  )
  const patched = []
  mount.hook.patch = (url) => patched.push(url)
  return { ...mount, patched, last: () => patched[patched.length - 1] }
}

/** The query string as a list of pairs, so order and repeats stay visible. */
function query(url) {
  return [...new URL(url, "http://test").searchParams.entries()]
}

function change(el) {
  el.dispatchEvent(new el.ownerDocument.defaultView.Event("change", { bubbles: true }))
}

function apply(mount) {
  mount.el.querySelector('[data-part="apply-filters"]').click()
}

const richSelect = (field, options, { op = "==", multiple = false } = {}) => `
  <div data-part="filter-rich" data-field="${field}" data-op="${op}">
    <select data-part="hidden-select" ${multiple ? "multiple" : ""} hidden>
      ${options.map((o) => `<option value="${o}">${o}</option>`).join("")}
    </select>
  </div>`

test("a rich filter applies the value on its native select", () => {
  const mount = mountChrome(richSelect("user_id", ["", "7", "15"]))
  const native = mount.el.querySelector('select[data-part="hidden-select"]')

  native.value = "15"
  change(native)
  assert.equal(mount.patched.length, 0, "panel changes are staged")
  apply(mount)

  assert.deepEqual(query(mount.last()), [
    ["filters[0][field]", "user_id"],
    ["filters[0][value]", "15"],
  ])
  mount.unmount()
})

test("a multiple rich filter sends every selected value under op=in", () => {
  const mount = mountChrome(richSelect("status", ["new", "active", "completed"], { op: "in", multiple: true }))
  const native = mount.el.querySelector('select[data-part="hidden-select"]')

  native.options[0].selected = true
  native.options[2].selected = true
  change(native)
  apply(mount)

  assert.deepEqual(query(mount.last()), [
    ["filters[0][field]", "status"],
    ["filters[0][op]", "in"],
    ["filters[0][value][]", "new"],
    ["filters[0][value][]", "completed"],
  ])
  mount.unmount()
})

test("an unset rich filter contributes nothing", () => {
  const mount = mountChrome(
    `<input data-part="search" data-field="search" data-op="ilike" value="" />` +
      richSelect("user_id", ["", "7"])
  )
  const native = mount.el.querySelector('select[data-part="hidden-select"]')

  native.value = ""
  change(native)
  apply(mount)

  assert.deepEqual(query(mount.last()), [])
  mount.unmount()
})

test("filters the row does not own survive a rich filter change", () => {
  const mount = mountChrome(richSelect("user_id", ["", "15"]), {
    params: { "order_by[]": "inserted_at" },
    keepFilters: [{ field: "status", op: "==", value: "completed" }],
  })
  const native = mount.el.querySelector('select[data-part="hidden-select"]')

  native.value = "15"
  change(native)
  apply(mount)

  // The tab's filter is kept, and the sort. The server leaves the page out.
  assert.deepEqual(query(mount.last()), [
    ["order_by[]", "inserted_at"],
    ["filters[0][field]", "status"],
    ["filters[0][value]", "completed"],
    ["filters[1][field]", "user_id"],
    ["filters[1][value]", "15"],
  ])
  mount.unmount()
})

const search = `<input data-part="search" data-field="title" data-op="ilike" value="" />`
const statusSelect = `<select data-part="filter" data-field="status" data-op="==">
  <option value="">All</option><option value="todo">To do</option></select>`

async function typeSearch(mount, value) {
  const input = mount.el.querySelector('[data-part="search"]')
  input.value = value
  input.dispatchEvent(new input.ownerDocument.defaultView.Event("input", { bubbles: true }))
  await new Promise((resolve) => setTimeout(resolve, 350))
}

test("typing a search keeps the status chip, even when its panel select cannot show it", async () => {
  // The chip set status=in_progress, but the panel select has no such option, so
  // it reads "" — the filter would be silently dropped if the select were trusted.
  const mount = mountChrome(search + statusSelect, {
    keepFilters: [{ field: "status", op: null, value: "in_progress", owned: true }],
  })

  await typeSearch(mount, "abc")

  assert.deepEqual(query(mount.last()), [
    ["filters[0][field]", "status"],
    ["filters[0][value]", "in_progress"],
    ["filters[1][field]", "title"],
    ["filters[1][op]", "ilike"],
    ["filters[1][value]", "abc"],
  ])
  mount.unmount()
})

test("a panel control that has a value overrides the kept filter for its field", async () => {
  const mount = mountChrome(search + statusSelect, {
    keepFilters: [{ field: "status", op: null, value: "in_progress", owned: true }],
  })
  const select = mount.el.querySelector("select")

  select.value = "todo"
  change(select)
  apply(mount)

  assert.deepEqual(query(mount.last()), [
    ["filters[0][field]", "status"],
    ["filters[0][value]", "todo"],
  ])
  mount.unmount()
})

test("clearing the panel select drops its own filter but keeps unowned chips", () => {
  const mount = mountChrome(search + statusSelect, {
    keepFilters: [
      { field: "status", op: null, value: "todo", owned: true },
      { field: "kind", op: null, value: "bug", owned: false },
    ],
  })
  const select = mount.el.querySelector("select")

  select.value = ""
  change(select)
  apply(mount)

  assert.deepEqual(query(mount.last()), [
    ["filters[0][field]", "kind"],
    ["filters[0][value]", "bug"],
  ])
  mount.unmount()
})

const nameFilter = `<input data-part="filter" data-field="title" data-op="ilike" value="">`

test("clearing the search removes it, whatever a panel filter on its field says", async () => {
  const mount = mountChrome(search + nameFilter)
  mount.el.querySelector('[data-part="filter"]').value = "not applied"

  await typeSearch(mount, "abc")
  assert.deepEqual(query(mount.last()), [
    ["filters[0][field]", "title"],
    ["filters[0][op]", "ilike"],
    ["filters[0][value]", "abc"],
  ])
  await typeSearch(mount, "")
  assert.deepEqual(query(mount.last()), [])
  mount.unmount()
})

test("a panel filter like the search replaces it, and one with another operator joins it", () => {
  const mount = mountChrome(search + nameFilter)
  const filter = mount.el.querySelector('[data-part="filter"]')
  mount.el.querySelector('[data-part="search"]').value = "abc"
  filter.value = "xyz"
  apply(mount)
  assert.deepEqual(query(mount.last()).map(([, value]) => value), ["title", "ilike", "xyz"])

  filter.dataset.op = "not_ilike"
  apply(mount)
  assert.deepEqual(query(mount.last()).map(([, value]) => value), ["title", "ilike", "abc", "title", "not_ilike", "xyz"])
  mount.unmount()
})

test("a table with the answer still to come has a link that says so", () => {
  const mount = mountChrome(search)
  delete mount.hook.patch
  document.addEventListener("click", (event) => event.preventDefault())
  mount.hook.patch("/settlements?a=1")
  assert.equal(mount.el.querySelectorAll("a.phx-click-loading").length, 1)
  window.dispatchEvent(new window.Event("phx:page-loading-stop"))
  assert.equal(mount.el.querySelectorAll("a").length, 0)
  mount.unmount()
})

test("non-table Sort patches the server-generated sort URL and destroys cleanly", () => {
  const path = '/projects?view=cards&order_by[]=tickets&order_directions[]=asc&filters[0][value]=open'
  const mount = mountChrome(`<select data-part="sort"><option value="tickets" data-sort-path="${path.replaceAll('&', '&amp;')}">Tickets</option></select>`)
  change(mount.el.querySelector('select'))
  assert.equal(mount.last(), path)
  mount.unmount()
})

// jsdom has no constructed stylesheets. This one keeps its rules, as in a browser.
class StyleSheet {
  rules = []
  insertRule(rule) { this.rules.push(rule) }
}

function mountColumns() {
  const mount = mountHook(definition, columns, { rootId: "chrome" })
  globalThis.CSSStyleSheet = StyleSheet
  globalThis.CSS = { escape: (id) => id }
  const other = new StyleSheet()
  other.insertRule("another table")
  document.adoptedStyleSheets = [other]
  const rules = () => document.adoptedStyleSheets.flatMap((sheet) => sheet.rules)
  return { ...mount, rules, total: mount.el.querySelector('[data-column="total"]') }
}

const columns = `<div id="chrome" data-path="/items" data-table-id="items">
  <input type="checkbox" data-part="column-toggle" data-column="status" data-cell="2" checked>
  <input type="checkbox" data-part="column-toggle" data-column="total" data-cell="3" checked>
</div>`

const rule = (cell) =>
  `#items > .lui-table-wrap > .lui-table > * > tr > :nth-child(${cell}):not([colspan]) { display: none }`

test("an unchecked column is hidden, stays hidden after a patch and on the next visit", () => {
  const { hook, rules, total, unmount } = mountColumns()

  total.checked = false
  change(total)
  assert.deepEqual(rules(), ["another table", rule(3)])

  // The server does not know the choice, so it renders the box checked.
  total.checked = true
  hook.updated()
  assert.equal(total.checked, false)
  assert.deepEqual(rules(), ["another table", rule(3)])

  hook.destroyed()
  assert.deepEqual(rules(), ["another table"], "leaving the page leaves nothing behind")
  total.checked = true
  hook.mounted()
  assert.equal(total.checked, false)
  assert.deepEqual(rules(), ["another table", rule(3)])

  total.checked = true
  change(total)
  assert.deepEqual(rules(), ["another table"])
  unmount()
})

test("a column that starts hidden shows once it is asked for, and the choice wins from then on", () => {
  const { hook, rules, total, unmount } = mountColumns()
  const shown = rule(3).replace("display: none", "--lui-dt-shown: table-cell")
  total.defaultChecked = false
  hook.updated()
  assert.equal(total.checked, false)
  assert.deepEqual(rules(), ["another table", rule(3)])

  total.checked = true
  change(total)
  assert.deepEqual(rules(), ["another table", shown])
  total.checked = false // as the server renders it
  hook.updated()
  assert.equal(total.checked, true)
  assert.deepEqual(rules(), ["another table", shown])
  unmount()
})

test("what an older version remembered still counts, and says nothing about a column that starts hidden", () => {
  const { hook, el, rules, total, unmount } = mountColumns()
  localStorage.setItem("lui-columns:items", '["status"]')
  total.defaultChecked = false
  hook.updated()
  assert.equal(el.querySelector('[data-column="status"]').checked, false)
  assert.deepEqual(rules(), ["another table", rule(2), rule(3)])
  unmount()
})

test("nonsense in storage hides nothing", () => {
  const { hook, rules, total, unmount } = mountColumns()
  localStorage.setItem("lui-columns:items", "{")
  hook.updated()
  assert.equal(total.checked, true)
  assert.deepEqual(rules(), ["another table"])
  unmount()
})

const fields = `<div class="lui-dt-filters"><button data-part="trigger">Filters</button>
  <div class="lui-dt-addfilter">
    <input data-part="filter-search">
    <button data-part="add-filter" data-field="status">Status</button>
    <button data-part="add-filter" data-field="owner">Owner</button>
  </div>
  <div data-filter-editor="status" hidden><select data-part="filter-op"><option value="==">is</option><option value="!=">is not</option></select>
    <input data-part="filter" data-field="status" data-op="=="></div>
  <div data-filter-editor="owner" hidden><input data-part="filter" data-field="owner"></div></div>`

test("a field in the filter panel opens its editor, and the button starts over", () => {
  const mount = mountChrome(fields)
  const $ = (selector) => mount.el.querySelector(selector)
  const search = $('[data-part="filter-search"]')
  search.value = "own"
  search.dispatchEvent(new window.Event("input", { bubbles: true }))
  assert.equal($('[data-part="add-filter"][data-field="status"]').hidden, true)

  $('[data-part="add-filter"][data-field="owner"]').click()
  assert.equal($('[data-filter-editor="owner"]').hidden, false)
  assert.equal($('[data-filter-editor="status"]').hidden, true)
  assert.equal($(".lui-dt-addfilter").hidden, true)
  assert.equal($('[data-part="apply-filters"]').hidden, false)
  assert.equal(document.activeElement, $('[data-filter-editor="owner"] input'))
  // The value comes before the operator, which has a good default.
  $('[data-part="add-filter"][data-field="status"]').click()
  assert.equal(document.activeElement, $('[data-filter-editor="status"] input'))

  $('[data-part="trigger"]').click()
  assert.equal($(".lui-dt-addfilter").hidden, false)
  assert.equal($('[data-filter-editor="owner"]').hidden, true)
  assert.equal($('[data-part="apply-filters"]').hidden, true)
  mount.unmount()
})

test("a panel with one filter has no list to go back to", () => {
  const mount = mountChrome(`<div class="lui-dt-filters"><button data-part="trigger">Filters</button>
    <div data-filter-editor="status">${statusSelect}</div></div>`)
  mount.el.querySelector('[data-part="trigger"]').click()
  assert.equal(mount.el.querySelector("[data-filter-editor]").hidden, false)
  mount.unmount()
})

test("the operator and Enter reach the URL, and Apply closes the panel", () => {
  const mount = mountChrome(fields)
  const panel = mount.el.querySelector(".lui-dt-filters")
  panel.append(mount.el.querySelector('[data-part="apply-filters"]'))
  let closed
  panel.addEventListener("lantern:dialog:close", () => { closed = true })
  mount.el.querySelector('[data-part="add-filter"][data-field="status"]').click()

  const op = mount.el.querySelector('[data-part="filter-op"]')
  op.value = "!="
  change(op)
  const value = mount.el.querySelector('[data-part="filter"][data-field="status"]')
  value.value = "paid"
  value.dispatchEvent(new window.KeyboardEvent("keydown", { key: "Enter", bubbles: true }))

  assert.deepEqual(query(mount.last()), [
    ["filters[0][field]", "status"],
    ["filters[0][op]", "!="],
    ["filters[0][value]", "paid"],
  ])
  assert.equal(closed, true)
  mount.unmount()
})

test("a search that waits is dropped when the page goes away", async () => {
  const mount = mountChrome(search)
  const input = mount.el.querySelector('[data-part="search"]')
  input.value = "abc"
  input.dispatchEvent(new window.Event("input", { bubbles: true }))
  mount.unmount()
  await new Promise((resolve) => setTimeout(resolve, 350))
  assert.deepEqual(mount.patched, [])
})

test("Enter in the panel of another table applies nothing here", () => {
  const m = mountChrome(`<input data-part="filter" data-field="a" value="1">`)
  const other = m.document.createElement("div")
  other.className = "lui-dt-filters"
  other.innerHTML = "<input>"
  m.document.body.append(other)
  other.firstChild.dispatchEvent(new m.window.KeyboardEvent("keydown", { key: "Enter", bubbles: true }))
  assert.deepEqual(m.patched, [])
  m.unmount()
})

test("when the last chip goes, the filter button gets its focus", () => {
  const m = mountChrome(`<div class="lui-dt-picker"><button id="add"></button></div>
    <div class="lui-dt-chips"><a href="#" tabindex="0">x</a></div>`)
  const chip = m.el.querySelector(".lui-dt-chips a")
  chip.focus()
  chip.click()
  m.hook.updated()
  assert.equal(m.document.activeElement, chip)
  m.el.querySelector(".lui-dt-chips").remove()
  m.hook.updated()
  assert.equal(m.document.activeElement.id, "add")
  m.unmount()
})
