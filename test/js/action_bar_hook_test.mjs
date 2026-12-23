import assert from "node:assert/strict"
import test from "node:test"

import { hooks, mountHook } from "./helpers/dom.mjs"

const mount = (key) =>
  mountHook(
    hooks.LanternActionBar,
    `<div id="notice" data-dismissal-key="${key}"><p>News</p><button data-part="dismiss"><i>x</i></button></div>`,
    { rootId: "notice" },
  )

test("a closed notice stays closed after a patch and on the next visit; another one shows", () => {
  const m = mount("bar:one")
  m.el.querySelector("p").click()
  assert.equal(m.el.hidden, false)
  m.el.querySelector("i").click()
  assert.equal(m.el.hidden, true)

  m.el.hidden = false // A patch renders it again.
  m.hook.updated()
  assert.equal(m.el.hidden, true)

  m.el.hidden = false
  m.el.dataset.dismissalKey = "bar:two"
  m.hook.updated()
  assert.equal(m.el.hidden, false)

  const kept = m.window.localStorage.getItem("lantern:notice:bar:one")
  m.unmount()
  assert.equal(kept, "dismissed")
})

test("the next visit hides what was closed before", () => {
  const storage = Object.getOwnPropertyDescriptor(globalThis, "localStorage")
  Object.defineProperty(globalThis, "localStorage", { configurable: true, writable: true, value: { getItem: (key) => (key === "lantern:notice:bar:one" ? "dismissed" : null) } })
  const m = mount("bar:one")
  assert.equal(m.el.hidden, true)
  m.unmount()
  if (storage) Object.defineProperty(globalThis, "localStorage", storage)
})
