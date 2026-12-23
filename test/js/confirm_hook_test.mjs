import assert from "node:assert/strict"
import { readFileSync, readdirSync } from "node:fs"
import { afterEach, test } from "node:test"
import { hooks, mountHook, sleep } from "./helpers/dom.mjs"
import { LanternConfirm } from "../../assets/js/hooks/confirm.js"

let ctx
afterEach(() => {
  ctx?.unmount()
  ctx = null
})

test("unlocks on the exact name, keeps it over a patch, forgets it on close", async () => {
  ctx = mountHook(LanternConfirm, `<div id="d" phx-hook="LanternModal"><div id="d-answer" data-answer="Website">
    <form id="d-form"><input name="confirm" value=""></form>
    <span class="lui-alert-dialog-cancel"><button id="keep">Keep</button></span>
    <span class="lui-alert-dialog-action"><button id="go">Delete</button></span></div></div>`, { rootId: "d-answer" })
  const [input, go, keep] = ["input", "#go", "#keep"].map((s) => ctx.document.querySelector(s))
  const type = (text) => {
    input.value = text
    input.dispatchEvent(new ctx.window.Event("input", { bubbles: true }))
  }
  assert.ok(go.disabled)
  assert.equal(go.form, input.form)
  assert.equal(keep.disabled, false)
  assert.equal(keep.form, null)
  for (const wrong of ["website", "Website2"]) {
    type(wrong)
    assert.ok(go.disabled)
  }
  type("Website")
  assert.equal(go.disabled, false)

  // The server refuses: the patch empties the field and brings an error.
  ctx.el.dispatchEvent(new ctx.window.Event("submit"))
  input.value = ""
  go.disabled = true
  input.setAttribute("aria-invalid", "true")
  input.ariaInvalid = "true"
  ctx.hook.updated()
  assert.equal(input.value, "Website")
  assert.equal(go.disabled, false)
  assert.equal(ctx.document.activeElement, input)

  ctx.document.getElementById("d").hidden = true
  await sleep(0)
  assert.equal(input.value, "")
  assert.ok(go.disabled)
})

test("a hook loaded on demand may leave out callbacks, or a patch would stop halfway", async () => {
  ctx = mountHook(hooks.LanternShortcut, `<button data-key="c"></button>`)
  await sleep(50)
  ctx.hook.beforeUpdate()
  ctx.hook.updated()
  ctx.hook.disconnected()
})

// Every Phoenix app loads phoenix_html, which reacts to these names on whatever is clicked.
test("no part of Lantern has a data attribute that phoenix_html acts on, unless the app asks for it", () => {
  const script = readFileSync(new URL("../../deps/phoenix_html/priv/static/phoenix_html.js", import.meta.url), "utf8")
  // `data-to` does nothing without `data-method`.
  const names = [...new Set([...script.matchAll(/getAttribute\("(data-[\w-]+)"\)/g)].map((m) => m[1]))].filter((name) => name !== "data-to")
  assert.ok(names.includes("data-confirm") && names.includes("data-method"))
  const ours = new RegExp(`\\b(${names.join("|")})=(?!\\{(action|value)\\b)`, "g")
  const lib = new URL("../../lib/lantern_ui/", import.meta.url)
  for (const file of readdirSync(lib, { recursive: true }).filter((name) => name.endsWith(".ex"))) {
    // The docs and the lint rules may show the attribute to an app.
    const markup = [...readFileSync(new URL(file, lib), "utf8").matchAll(/~H"""[\s\S]*?"""/g)].join("\n")
    assert.deepEqual(markup.match(ours), null, file)
  }
})
