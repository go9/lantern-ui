import assert from "node:assert/strict"
import { afterEach, test } from "node:test"

import { hooks, keydown, mountHook } from "./helpers/dom.mjs"

const { LanternTabs } = hooks

let harness = null
afterEach(() => {
  harness?.unmount()
  harness = null
})

test("LanternTabs arrow keys move and click the next segment", () => {
  harness = mountHook(
    LanternTabs,
    `<div id="scope" role="radiogroup">
      <button type="button" data-part="segment" data-value="all">All</button>
      <button type="button" data-part="segment" data-value="active">Active</button>
      <button type="button" data-part="segment" data-value="backlog">Backlog</button>
    </div>`,
    { rootId: "scope" }
  )

  const clicks = []
  const segs = [...harness.el.querySelectorAll("[data-part=segment]")]
  segs.forEach((el) => el.addEventListener("click", () => clicks.push(el.dataset.value)))
  segs[0].focus()
  keydown(segs[0], "ArrowRight")

  assert.equal(harness.document.activeElement, segs[1])
  assert.deepEqual(clicks, ["active"])

  keydown(segs[1], "End")
  assert.equal(harness.document.activeElement, segs[2])
  assert.deepEqual(clicks, ["active", "backlog"])
})
