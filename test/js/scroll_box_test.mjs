// A static box that scrolls does not cut off `.lui-sr-only` text (absolute): the page itself gets wider or longer.
import assert from "node:assert/strict"
import test from "node:test"
import { readFileSync } from "node:fs"

const read = (path) => readFileSync(new URL(`../../assets/${path}`, import.meta.url), "utf8")

for (const [file, selector] of [
  ["css/lantern_ui.css", '.lui-board > [data-part="columns"]'],
  ["css/lantern_ui.css", ".lui-board-column > .lui-sortable"],
  ["css/lantern_ui.css", ".lui-popover-panel, .lui-dropdown-menu"],
  ["css/lantern_ui.css", ".lui-message-scroller-viewport"],
  ["agent/records_table.css", '.lui-agent-records > [role="region"]'],
])
  test(`${selector} holds the hidden texts in it`, () => {
    const css = read(file)
    const at = css.indexOf(`\n${selector} {`)
    assert.ok(at >= 0, "the rule is gone")
    const rule = css.slice(at, css.indexOf("}", at))
    assert.match(rule, /overflow(-[xy])?: auto/)
    assert.match(rule, /position: relative/)
  })

// A class of a Tailwind app is in a layer and Lantern is not: whatever Lantern sets, a caller cannot change.
test("a copy button leaves its position to the caller, and still holds its hidden text", () => {
  const css = read("css/lantern_ui.css")
  const rules = [...css.matchAll(/([^{}]+)\{([^{}]*)\}/g)].map(([, selector, body]) => [selector.replace(/\/\*[\s\S]*?\*\//g, "").trim(), body])
  for (const [selector, body] of rules)
    if (selector.split(/,\s*/).includes(".lui-copy")) assert.doesNotMatch(body, /position:/, selector)
  const hidden = rules.find(([selector]) => selector === ".lui-copy > .lui-sr-only")
  assert.match(hidden?.[1] ?? "", /position: static/)
})
