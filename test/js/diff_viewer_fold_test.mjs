// The folds of diff_viewer/1 under the real LiveView client. They need no hook.
import assert from "node:assert/strict"
import { test } from "node:test"

import { live } from "./helpers/live.mjs"

const TOGGLE = `[["toggle_attr",{"attr":["aria-expanded","true","false"]}]]`

test("an open fold stays open when the server changes the text", async () => {
  let text = "one"
  let first = 1
  const page = await live({
    hooks: {},
    render: () => [[
      "<table>",
      `<tbody id="d-${first}"><tr class="lui-diff-gap"><td>
         <button type="button" aria-expanded="false" phx-click='${TOGGLE}'>4 unchanged lines</button>
       </td></tr></tbody><tbody><tr><td>${text}</td></tr></tbody>`,
      "</table>",
    ]],
  })
  const fold = () => page.document.querySelector("button").getAttribute("aria-expanded")
  page.document.querySelector("button").click()
  await page.settle()
  assert.equal(fold(), "true")

  text = "two"
  await page.patch()
  assert.match(page.document.body.textContent, /two/)
  assert.equal(fold(), "true")

  // Another part of the text in this place is another fold.
  first = 9
  await page.patch()
  assert.equal(fold(), "false")
  await page.close()
})
