// collapsible/1 under the real LiveView client. It needs no hook.
import assert from "node:assert/strict"
import { test } from "node:test"

import { live } from "./helpers/live.mjs"

test("a patch leaves it the way people left it", async () => {
  let text = "one"
  const page = await live({
    hooks: {},
    // As `collapsible_test.exs` checks that it renders.
    render: () => [[
      "<div>",
      `<details id="more" class="c-${text}" phx-mounted='[["ignore_attrs",{"attrs":["open"]}]]'><summary>More</summary>${text}</details>
       <details id="less" class="c-${text}" open phx-mounted='[["ignore_attrs",{"attrs":["open"]}]]'><summary>Less</summary>${text}</details>`,
      "</div>",
    ]],
  })
  const [more, less] = ["more", "less"].map((id) => page.document.getElementById(id))
  more.open = true
  less.open = false

  text = "two"
  await page.patch()
  assert.equal(more.className, "c-two")
  assert.equal(page.document.getElementById("more"), more)
  assert.deepEqual([more.open, less.open], [true, false])
  await page.close()
})
