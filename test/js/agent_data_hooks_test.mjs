// The hooks of records_table, insight_cards and insight_chart.
import assert from "node:assert/strict"
import { afterEach, test } from "node:test"
import { mountHook } from "./helpers/dom.mjs"
import hooks from "../../priv/static/lantern_ui_agent.js"

const { LanternAgentRecords, LanternAgentInsights, LanternAgentScrub, LanternAgentSplit } = hooks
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

test("records: the column of an open menu is marked until it closes", async () => {
  mountRecords()
  const button = h.el.querySelectorAll("button")[1]
  button.outerHTML = `<div class="lui-popover"><div data-part="trigger">${button.outerHTML}</div></div>`
  const trigger = h.el.querySelector("[data-part=trigger]")
  const say = async (open) => {
    trigger.dataset.state = open ? "open" : "closed"
    await new Promise((done) => setTimeout(done))
  }
  const marked = () => [...h.el.querySelectorAll("col[data-open]")].map((col) => col.dataset.key)
  await say(true)
  h.el.querySelectorAll("col")[1].removeAttribute("data-open")
  h.hook.updated()
  assert.deepEqual(marked(), ["tags"])
  await say(false)
  assert.deepEqual(marked(), [])
})

const cards = (...ids) => ids.map((id, i) => `<article id="${id}"${i === 0 ? " data-current" : ""}></article>`).join("")
test("insights: pages go around, are announced, and a new card in front does not turn the page", () => {
  h = mountHook(LanternAgentInsights, `<section><span data-page data-text="%{page} of %{total}"></span><button data-step="-1"></button><button data-step="1"></button><div>${cards("a", "b", "c")}</div></section>`)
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

const plot = (names, texts, labels) => `<div data-names='${JSON.stringify(names)}' data-texts='${JSON.stringify(texts)}' data-labels='${JSON.stringify(labels)}'>
  <div class="lui-agent-insight-lines">${names.map((name, i) => `<button data-series="${i}" aria-pressed="true">${name}</button>`).join("")}</div>
  <div role="slider" tabindex="0" aria-valuemax="${texts[0].length - 1}" aria-valuenow="${texts[0].length - 1}">
  <svg>${names.map((_, i) => `<g data-series="${i}"></g>`).join("")}</svg>
  <span class="lui-agent-insight-cursor" hidden></span>
  <span class="lui-agent-insight-tip" hidden>${names.map((_, i) => `<span data-series="${i}"><b></b></span>`).join("")}</span></div></div>`
const mountChart = (...args) => {
  h = mountHook(LanternAgentScrub, plot(...args))
  const slider = h.el.querySelector("[role=slider]")
  const tip = h.el.querySelector(".lui-agent-insight-tip")
  return { slider, tip, says: () => [tip.hidden, tip.textContent, slider.getAttribute("aria-valuetext")] }
}

test("chart: every key of a slider, the pointer, and a patch keeps the point", () => {
  const { slider, tip, says } = mountChart(["Cost"], [["$1", "$2", "$3"]], ["Jan", "Feb", "Mar"])
  key(slider, "ArrowLeft")
  assert.deepEqual(says(), [false, "$2", "Feb, Cost $2"])
  h.el.dataset.texts = '[["$1","$20","$3"]]'
  slider.setAttribute("aria-valuetext", "Mar, Cost $3")
  tip.hidden = true
  h.hook.updated()
  assert.deepEqual(says(), [false, "$20", "Feb, Cost $20"])
  for (const [name, value] of [
    ["ArrowRight", "$3"],
    ["ArrowRight", "$3"],
    ["ArrowDown", "$20"],
    ["ArrowUp", "$3"],
    ["Home", "$1"],
    ["ArrowLeft", "$1"],
    ["End", "$3"],
  ]) {
    key(slider, name)
    assert.equal(tip.textContent, value, name)
  }

  slider.getBoundingClientRect = () => ({ left: 100, width: 200 })
  slider.dispatchEvent(new h.window.MouseEvent("pointermove", { clientX: 110 }))
  assert.equal(tip.textContent, "$1")
  slider.dispatchEvent(new h.window.MouseEvent("pointerleave"))
  assert.equal(tip.hidden, true)
})

test("chart: Escape takes the point away, and only the next one reaches a dialog around it", () => {
  const { slider, tip } = mountChart(["Cost"], [["$1", "$2"]], null)
  let heard = 0
  h.window.document.addEventListener("keydown", (event) => (heard += event.key === "Escape"), true)
  key(slider, "Home")
  key(slider, "Escape")
  assert.deepEqual([tip.hidden, heard], [true, 0])
  key(slider, "Escape")
  assert.equal(heard, 1)
})

test("chart: a line can be hidden, also for screen readers and after a patch, but not the last one", () => {
  const { slider, says } = mountChart(["Ice", "Cream"], [["1", "2"], ["3", null]], null)
  const [ice, cream] = h.el.querySelectorAll("button")
  const off = () => [...h.el.querySelectorAll("g[data-off]")].map((g) => g.dataset.series)
  key(slider, "End")
  assert.deepEqual(says(), [false, "2", "Ice 2"]) // Cream has no value there
  key(slider, "Home")
  assert.equal(says()[2], "Ice 1, Cream 3")
  ice.click()
  assert.deepEqual([off(), ice.getAttribute("aria-pressed"), says()[2]], [["0"], "false", "Cream 3"])
  cream.click()
  assert.deepEqual([off(), cream.getAttribute("aria-pressed")], [["0"], "true"])
  // The server renders all of them again.
  h.el.querySelector("g").removeAttribute("data-off")
  ice.setAttribute("aria-pressed", "true")
  h.hook.updated()
  assert.deepEqual([off(), ice.getAttribute("aria-pressed")], [["0"], "false"])
  ice.click()
  assert.deepEqual([off(), says()[2]], [[], "Ice 1, Cream 3"])
})

const parts = (...names) => `<div>${names.map((_, i) => `<b data-part="${i}"${i ? "" : " data-on"}></b>`).join("")}</div>
  <div class="lui-agent-split-parts">${names.map((name, i) => `<button data-part="${i}" data-name="${name}" aria-pressed="${!i}"></button>`).join("")}</div>
  <div><p data-part="0" data-on><button aria-pressed="true">Mine</button></p></div>`
test("split: a click chooses a part, a patch keeps it, and the first one shows when it is gone", () => {
  h = mountHook(LanternAgentSplit, `<div>${parts("Vanilla", "Mint", "Lemon")}</div>`)
  const on = () => [...h.el.querySelectorAll("[data-on]:not(p, button)")].map((el) => el.dataset.part)
  const pressed = () => [...h.el.querySelectorAll('[data-name][aria-pressed="true"]')].map((el) => el.dataset.name)
  h.el.querySelector('[data-name="Mint"]').click()
  assert.deepEqual([on(), pressed()], [["1"], ["Mint"]])
  assert.equal(h.el.querySelector("p button").getAttribute("aria-pressed"), "true") // not one of its own
  h.el.innerHTML = parts("Mint", "Lemon")
  h.hook.updated()
  assert.deepEqual([on(), pressed()], [["0"], ["Mint"]])
  h.el.innerHTML = parts("Vanilla", "Lemon")
  h.hook.updated()
  assert.deepEqual([on(), pressed()], [["0"], ["Vanilla"]])
})
