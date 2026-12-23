// What an app imports: every hook is in it, and those of a component load when a page shows it.
import assert from "node:assert/strict"
import { readFileSync } from "node:fs"
import { test } from "node:test"
import { mountHook } from "./helpers/dom.mjs"
import { waitFor } from "./helpers/zag_mount.mjs"
import source from "./helpers/agent.mjs"
import bundle from "../../priv/static/lantern_ui_agent.js"

test("the bundle has every hook, under the name that its file exports", async () => {
  assert.deepEqual(Object.keys(bundle).sort(), Object.keys(source).sort())

  const index = readFileSync(new URL("../../assets/agent/index.js", import.meta.url), "utf8")
  const onDemand = [...index.matchAll(/import\("\.\/(\w+\.js)"\), (.*)\),/g)].flatMap(([, file, names]) =>
    names.match(/\w+/g).map((name) => [file, name]),
  )
  const direct = Object.keys(bundle).filter((name) => !("disconnected" in bundle[name]))
  assert.equal(onDemand.length + direct.length, Object.keys(bundle).length)
  for (const [file, name] of onDemand) {
    assert.ok((await import(`../../assets/agent/${file}`))[name], `${name} in ${file}`)
  }
})

test("a hook of a component loads when it is mounted", async () => {
  const h = mountHook(bundle.LanternAgentScreen, `<dialog><button data-part="close"></button></dialog>`)
  globalThis.ResizeObserver = class { observe() {} disconnect() {} }
  await waitFor(() => h.hook._zagDelegate?.observer)
  h.unmount()
})
