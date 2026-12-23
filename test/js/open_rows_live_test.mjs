// What people opened or were shown stays when the server changes the page around it.
import assert from "node:assert/strict"
import { test } from "node:test"
import { live } from "./helpers/live.mjs"
import { LanternSecretDialog } from "../../assets/js/hooks/secret_dialog.js"

const mounted = `phx-mounted='[["ignore_attrs",{"attrs":["open"]}]]'`
const row = (id) => `<details class="lui-list-fold" id="${id}" ${mounted}><summary>${id}</summary><div>Why</div></details>`

test("an open list_row stays open, and stays the same row, when a new one comes on top", async () => {
  let ids = ["a", "b"]
  const page = await live({ hooks: {}, render: () => [["<div>", ids.map(row).join(""), "</div>"]] })
  const opened = page.document.getElementById("b")
  opened.open = true
  ids = ["new", "a", "b"]
  await page.patch()
  assert.equal(page.document.getElementById("b"), opened)
  assert.deepEqual([...page.document.querySelectorAll("details")].map((el) => el.open), [false, false, true])
  await page.close()
})

test("a secret_dialog keeps the secret on the screen when the page changes, and forgets it when it closes", async () => {
  let title = "Your key"
  const page = await live({
    // The window itself has its own tests; here it only opens.
    hooks: { LanternSecretDialog, LanternModal: { mounted() { this.el.addEventListener("lantern:dialog:open", () => { this.el.hidden = false }) } } },
    render: () => [[
      `<div id="key" phx-hook="LanternModal" phx-mounted='[["ignore_attrs",{"attrs":["hidden"]}]]' hidden>`,
      `<h2>${title}</h2><div id="key-secret" phx-hook="LanternSecretDialog"><code id="key-value" data-secret phx-update="ignore"></code><span class="lui-copy"></span></div>`,
      "</div>",
    ]],
  })
  const code = page.document.getElementById("key-value")
  const dialog = page.document.getElementById("key")
  page.window.dispatchEvent(new page.window.CustomEvent("phx:lantern:secret", { detail: { id: "key", value: "sk_1" } }))
  assert.equal(dialog.hidden, false)
  title = "Copy your key"
  await page.patch()
  assert.equal(page.document.querySelector("h2").textContent, title)
  assert.equal(page.document.getElementById("key-value"), code)
  assert.equal(code.textContent, "sk_1")
  assert.equal(dialog.hidden, false)
  dialog.hidden = true
  await page.settle()
  assert.equal(code.textContent, "")
  await page.close()
})
