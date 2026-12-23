// tags_input/1 under the real LiveView client, with a server that has the last word.
import assert from "node:assert/strict"
import { test } from "node:test"
import { hooks, keydown } from "./helpers/dom.mjs"
import { live } from "./helpers/live.mjs"

const li = (tag) => `<li><span>${tag}</span><button aria-label="Remove ${tag}"></button><input type="hidden" name="t[]" value="${tag}"></li>`

test("a tag that the server refuses goes away", async () => {
  let asked = ""
  let list = ["a", "b", "c"]
  const page = await live({
    hooks,
    render: () => [[
      `<form id="f" phx-change="validate">`,
      `<div id="t-tags" phx-hook="LanternTags" data-added="%{tags} added" data-removed="%{tags} removed" data-there="%{tags} is already there" data-value='${JSON.stringify(list)}'><div class="lui-input-wrap">
        <input type="hidden" name="t[]" value=""><ul id="t-list" phx-update="ignore">${list.map(li).join("")}</ul>
        <template>${li("%{tag}")}</template><input type="text" id="t"></div>
        <span id="t-status" role="status" phx-update="ignore"></span><p>${asked} asked</p></div>`,
      "</form>",
    ]],
    handle: (_event, value) => {
      asked = value
      list = new URLSearchParams(value).getAll("t[]").filter(Boolean).slice(0, 3)
    },
  })
  const sent = () => [...page.document.querySelectorAll("ul input")].map((i) => i.value)
  const add = (tag) => {
    const input = page.document.getElementById("t")
    input.value = tag
    keydown(input, "Enter")
  }
  await page.settle()
  add("d")
  assert.deepEqual(sent(), ["a", "b", "c", "d"])
  await page.answer()
  assert.deepEqual(sent(), ["a", "b", "c"])
  assert.equal(page.document.querySelector("[role=status]").textContent, "d removed")
  await page.close()
})
