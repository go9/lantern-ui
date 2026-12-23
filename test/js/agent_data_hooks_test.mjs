// The hooks of records_table, insight_cards and insight_chart.
import assert from "node:assert/strict"
import { afterEach, test } from "node:test"
import { mountHook } from "./helpers/dom.mjs"
import hooks from "../../priv/static/lantern_ui_agent.js"

const { LanternAgentRecords, LanternAgentInsights, LanternAgentScrub } = hooks
globalThis.ResizeObserver ??= class {
  observe() {}
  disconnect() {}
}
let h
afterEach(() => h?.unmount())
const key = (el, name) => el.dispatchEvent(new h.window.KeyboardEvent("keydown", { key: name, bubbles: true, cancelable: true }))

const head = (name) => `<th><div><button class="lui-agent-records-head">${name}</button></div>
  <span role="separator" tabindex="0" aria-valuemin="120" aria-valuemax="800"></span></th>`
const records = `<div><div role="region"><table>
  <colgroup><col data-key="name" data-width="270"><col data-key="tags" data-width="200"><col data-width="100"></colgroup>
  <thead><tr>${head("Name")}${head("Tags")}<th><input type="checkbox" data-some></th></tr></thead><tbody></tbody></table></div>
  <button data-widths="0.8">Compact</button><button data-widths="1">Reset</button></div>`
const mountRecords = () => {
  h = mountHook(LanternAgentRecords, records)
  for (const [i, th] of [...h.el.querySelectorAll("th")].entries())
    th.getBoundingClientRect = () => ({ width: [300, 220, 100][i] })
  return {
    widths: () => [...h.el.querySelectorAll("col")].map((col) => col.style.width),
    handle: h.el.querySelectorAll("[role=separator]")[1],
    press: (scale) => h.el.querySelector(`[data-widths="${scale}"]`).click(),
  }
}

test("records: arrows change one column, stop at its limits, and a patch keeps the width", () => {
  const { widths, handle } = mountRecords()
  assert.deepEqual(widths(), ["270px", "200px", "100px"])
  key(handle, "ArrowRight")
  assert.deepEqual(widths(), ["300px", "236px", "100px"]) // from what was on the screen
  assert.equal(handle.getAttribute("aria-valuenow"), "236")
  // The server renders its own width again.
  h.el.querySelectorAll("col")[1].style.width = "200px"
  handle.setAttribute("aria-valuenow", "200")
  h.hook.updated()
  assert.equal(widths()[1], "236px")
  assert.equal(handle.getAttribute("aria-valuenow"), "236")
  key(handle, "ArrowLeft")
  assert.equal(widths()[1], "220px")
  key(handle, "Home")
  assert.equal(widths()[1], "120px")
  key(handle, "End")
  assert.equal(widths()[1], "800px")
})

test("records: a column that comes after a change of width can change too", () => {
  const { widths, handle } = mountRecords()
  key(handle, "ArrowRight")
  h.el.querySelector("col:last-child").insertAdjacentHTML("beforebegin", '<col data-key="new" data-width="200">')
  h.el.querySelector("th:last-child").insertAdjacentHTML("beforebegin", head("New"))
  h.el.querySelectorAll("th")[2].getBoundingClientRect = () => ({ width: 200 })
  h.hook.updated()
  const added = h.el.querySelectorAll("[role=separator]")[2]
  key(added, "ArrowRight")
  assert.deepEqual(widths(), ["300px", "236px", "216px", "100px"])
  assert.equal(added.getAttribute("aria-valuenow"), "216")
})

test("records: compact columns and back", () => {
  const { widths, press } = mountRecords()
  press("0.8")
  assert.deepEqual(widths(), ["216px", "160px", "100px"])
  press("1")
  assert.deepEqual(widths(), ["270px", "200px", "100px"])
})

test("records: the box for all rows shows some, also after a patch", () => {
  mountRecords()
  const box = h.el.querySelector("input")
  assert.equal(box.indeterminate, true)
  delete box.dataset.some
  h.hook.updated()
  assert.equal(box.indeterminate, false)
})

test("records: the column of an open menu is marked until it closes", () => {
  mountRecords()
  const say = (open) =>
    h.el.querySelectorAll("button")[1].dispatchEvent(new h.window.CustomEvent("lantern:records:menu", { bubbles: true, detail: { open } }))
  const marked = () => [...h.el.querySelectorAll("col[data-open]")].map((col) => col.dataset.key)
  say(true)
  h.el.querySelectorAll("col")[1].removeAttribute("data-open")
  h.hook.updated()
  assert.deepEqual(marked(), ["tags"])
  say(false)
  assert.deepEqual(marked(), [])
})

const cards = (...ids) => ids.map((id, i) => `<article id="${id}"${i === 0 ? " data-current" : ""}></article>`).join("")
test("insights: pages go around, are announced, and a new card in front does not turn the page", () => {
  h = mountHook(LanternAgentInsights, `<section><span data-page></span><button data-step="-1"></button><button data-step="1"></button><div>${cards("a", "b", "c")}</div></section>`)
  const [back, next] = h.el.querySelectorAll("button")
  const current = () => [...h.el.querySelectorAll("[data-current]")].map((card) => card.id)
  back.click()
  assert.deepEqual(current(), ["c"])
  next.click()
  next.click()
  assert.deepEqual(current(), ["b"])
  assert.equal(h.el.querySelector("[data-page]").textContent, "2 of 3")
  h.el.querySelector("div").innerHTML = cards("new", "a", "b", "c")
  h.hook.updated()
  assert.deepEqual(current(), ["b"])
  h.el.querySelector("div").innerHTML = cards("new", "a")
  h.hook.updated()
  assert.deepEqual(current(), ["a"])
})

const plot = (texts, spoken) => `<div role="slider" aria-valuemax="${spoken.length - 1}" aria-valuenow="${spoken.length - 1}"
  data-texts='${JSON.stringify(texts)}' data-spoken='${JSON.stringify(spoken)}'>
  <span class="lui-agent-insight-cursor" hidden></span><span class="lui-agent-insight-tip" hidden><b></b></span></div>`
test("chart: keys and the pointer walk along the values, and a patch keeps the point", () => {
  h = mountHook(LanternAgentScrub, plot([["$1", "$2", "$3"]], ["Jan $1", "Feb $2", "Mar $3"]))
  const tip = h.el.querySelector(".lui-agent-insight-tip")
  const says = () => [tip.hidden, tip.textContent, h.el.getAttribute("aria-valuetext")]
  key(h.el, "ArrowLeft")
  assert.deepEqual(says(), [false, "$2", "Feb $2"])
  h.el.dataset.texts = '[["$1","$20","$3"]]'
  h.el.dataset.spoken = '["Jan $1","Feb $20","Mar $3"]'
  h.el.setAttribute("aria-valuetext", "Mar $3")
  tip.hidden = true
  h.hook.updated()
  assert.deepEqual(says(), [false, "$20", "Feb $20"])
  key(h.el, "Home")
  key(h.el, "ArrowLeft")
  assert.equal(tip.textContent, "$1")
  key(h.el, "Escape")
  assert.equal(tip.hidden, true)

  h.el.getBoundingClientRect = () => ({ left: 100, width: 200 })
  h.el.dispatchEvent(new h.window.MouseEvent("pointermove", { clientX: 290 }))
  assert.equal(tip.textContent, "$3")
  h.el.dispatchEvent(new h.window.MouseEvent("pointerleave"))
  assert.equal(tip.hidden, true)
})
