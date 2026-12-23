// The `--lui-*` variables for the look: documented, read by the components, and set by `beautiful`.
import assert from "node:assert/strict"
import test from "node:test"
import { readFileSync } from "node:fs"

const read = (path) => readFileSync(new URL(`../../${path}`, import.meta.url), "utf8")
const css = read("assets/css/lantern_ui.css")
const beautiful = read("assets/agent/beautiful.css")
const section = read("docs/theming.md").split("## The look of the components")[1].split("\n## ")[0]
const tokens = section.split("\n").filter((l) => l.startsWith("| `")).flatMap((l) => l.split("|")[1].match(/--lui-[\w-]+/g))

test("each documented variable is read with a default, never given a value for the whole page", () => {
  assert.ok(tokens.length > 15)
  for (const token of tokens) {
    assert.ok(css.includes(`var(${token}, `), `${token} is not read`)
    assert.ok(!css.match(/^:root \{[^}]*\}/m)[0].includes(`${token}:`), `${token} has a value in :root`)
  }
})

test("beautiful sets each of them, and nothing that no component reads", () => {
  for (const token of tokens) assert.ok(beautiful.includes(`${token}: `), `beautiful does not set ${token}`)
  for (const [, token] of beautiful.matchAll(/^\s+(--lui-(?!agent-)[\w-]+):/gm))
    assert.ok((css + beautiful).includes(`var(${token}`), `nothing reads ${token}`)
})
