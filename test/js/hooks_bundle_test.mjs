// Whole-bundle invariants that no per-hook test can see.

import assert from "node:assert/strict"
import { readFile, readdir } from "node:fs/promises"
import test from "node:test"

import { hooks } from "./helpers/dom.mjs"

const sources = await Promise.all(
  ["lantern_ui_hooks.js", "hooks/charts.js", "hooks/dates.js", "hooks/forms.js"].map((file) => readFile(new URL(`../../assets/js/${file}`, import.meta.url), "utf8"))
)
const standalone = await import("../../priv/static/lantern_ui_hooks.standalone.js")

test("no hook defines the same method twice", () => {
  // A duplicated key in an object literal is not an error in JavaScript: the
  // last definition silently wins and the earlier one becomes unreachable. That
  // shipped in `LanternCommand`, where a second `push` shadowed the
  // `pushEvent`/`pushEventTo` router — killing LiveComponent support and making
  // the survivor recurse into itself on every keystroke. Nothing warned: not
  // `node --check`, not the compiler, not any render-level test.
  const duplicates = []
  let hook = null
  let seen = null

  sources.join("\n").split("\n").forEach((line, index) => {
    const start = line.match(/^(?:export )?const (\w+) = \{$/)
    if (start) {
      hook = start[1]
      seen = new Map()
      return
    }
    if (line === "}") {
      hook = null
      return
    }
    if (!hook) return

    const method = line.match(/^ {2}([A-Za-z_$][\w$]*)\(/)
    if (!method) return
    const name = method[1]
    if (seen.has(name)) {
      duplicates.push(`${hook}.${name} — lines ${seen.get(name)} and ${index + 1}`)
    } else {
      seen.set(name, index + 1)
    }
  })

  assert.deepEqual(duplicates, [])
})

test("every hook in the Hooks map is also a named export", () => {
  // A hook missing from either surface is a silent no-op for whichever import
  // style the consumer chose.
  for (const name of Object.keys(hooks.default)) {
    assert.equal(hooks[name], hooks.default[name], `${name} is not exported by name`)
  }
})

test("the standalone bundle registers and exports the action bar hook", () => {
  assert.equal(standalone.Hooks.LanternActionBar, standalone.LanternActionBar)
  assert.ok(standalone.Hooks.LanternActionBar)
})

test("every hook that a component names is in the bundle", async () => {
  const dir = new URL("../../lib/lantern_ui/components/", import.meta.url)
  const files = (await readdir(dir)).filter((file) => file.endsWith(".ex"))
  const code = (await Promise.all(files.map((file) => readFile(new URL(file, dir), "utf8")))).join("\n")
  const named = new Set([...code.matchAll(/phx-hook=(?:\{[^}]*?)?"(Lantern\w+)"/g)].map((m) => m[1]))
  assert.ok(named.has("LanternSidePanel") && named.size > 20)
  assert.deepEqual([...named].filter((name) => !(name in (hooks.default ?? hooks))), [])
})
