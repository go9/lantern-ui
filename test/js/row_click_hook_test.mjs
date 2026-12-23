// `LanternRowClick` — data_table's `row_click`: the whole row runs a JS command,
// but a click on something interactive inside the row belongs to that thing.

import assert from "node:assert/strict"
import test from "node:test"

import { hooks, keydown, mountHook } from "./helpers/dom.mjs"

const CMD = '[["push",{"event":"open"}]]'

function mountRows() {
  const mount = mountHook(
    hooks.LanternRowClick,
    `<table id="t"><tbody>
      <tr id="row" data-row-click='${CMD}' tabindex="0">
        <td><input id="check" type="checkbox"></td>
        <td id="plain">Ada</td>
        <td><a id="link" href="/x">x</a></td>
        <td><button id="menu" type="button"><span id="icon">⋯</span></button></td>
        <td><span id="ignored" data-row-ignore>i</span></td>
      </tr>
      <tr id="inert"><td id="inert-cell">no command</td></tr>
    </tbody></table>`,
    { rootId: "t" }
  )
  const ran = []
  mount.hook.liveSocket = { execJS: (el, code) => ran.push({ id: el.id, code }) }
  return { ...mount, ran }
}

function click(el, init = {}) {
  const win = el.ownerDocument.defaultView
  el.dispatchEvent(new win.MouseEvent("click", { bubbles: true, cancelable: true, button: 0, ...init }))
}

test("clicking the row body runs its command", () => {
  const m = mountRows()
  click(m.document.getElementById("plain"))
  assert.deepEqual(m.ran, [{ id: "row", code: CMD }])
  m.unmount()
})

test("clicks on checkboxes, links, buttons (and their children) and data-row-ignore are ignored", () => {
  const m = mountRows()
  for (const id of ["check", "link", "menu", "icon", "ignored"]) click(m.document.getElementById(id))
  assert.deepEqual(m.ran, [])
  m.unmount()
})

test("rows without a command and non-primary clicks do nothing", () => {
  const m = mountRows()
  click(m.document.getElementById("inert-cell"))
  click(m.document.getElementById("plain"), { button: 1 })
  assert.deepEqual(m.ran, [])
  m.unmount()
})

test("Enter on the focused row runs the command; Enter inside a child does not", () => {
  const m = mountRows()
  keydown(m.document.getElementById("check"), "Enter")
  assert.deepEqual(m.ran, [])
  keydown(m.document.getElementById("row"), "Enter")
  assert.deepEqual(m.ran, [{ id: "row", code: CMD }])
  m.unmount()
})

function mountBoxes(some = "") {
  const box = (id) => `<tr><td><input type="checkbox" class="lui-dt-check" phx-click="toggle_select" phx-value-id="${id}"></td></tr>`
  const mount = mountHook(
    hooks.LanternRowClick,
    `<table id="t"><thead><tr><th class="lui-th-check"><input type="checkbox" ${some}></th></tr></thead>
      <tbody>${["a", "b", "c", "d", "e"].map(box).join("")}</tbody></table>`,
    { rootId: "t" }
  )
  const sent = []
  mount.hook.liveSocket = { execJS: (el, code) => sent.push([el.getAttribute("phx-value-id"), JSON.parse(code)]) }
  const boxes = [...mount.el.querySelectorAll(".lui-dt-check")]
  let seen = 0 // clicks that LiveView gets to see
  mount.document.addEventListener("click", () => { seen += 1 })
  return { ...mount, sent, boxes, seen: () => seen, checked: () => boxes.map((one) => +one.checked).join("") }
}

test("Shift-click gives every row from the last box the state of this one, in one event", () => {
  const m = mountBoxes()
  click(m.boxes[3])
  assert.deepEqual([m.sent.length, m.seen()], [0, 1])

  click(m.boxes[1], { shiftKey: true })
  assert.deepEqual(m.sent, [["b", [["push", { event: "toggle_select", value: { ids: ["b", "c", "d"] } }]]]])
  assert.equal(m.seen(), 1)
  assert.equal(m.checked(), "01110")

  click(m.boxes[2], { shiftKey: true })
  assert.deepEqual(m.sent[1][1][0][1].value.ids, ["b", "c"])
  assert.equal(m.checked(), "00010")
  m.unmount()
})

test("Shift-click selects one row when the last box is on another page", () => {
  const m = mountBoxes()
  click(m.boxes[0])
  m.boxes.forEach((box, i) => box.setAttribute("phx-value-id", `page-2-${i}`))
  click(m.boxes[4], { shiftKey: true })
  assert.deepEqual([m.sent.length, m.seen()], [0, 2])
  m.unmount()
})

test("the header box shows that some rows are selected, also after a patch", () => {
  const m = mountBoxes("data-some")
  const all = m.el.querySelector("th input")
  assert.equal(all.indeterminate, true)
  all.removeAttribute("data-some")
  m.hook.updated()
  assert.equal(all.indeterminate, false)
  m.unmount()
})
