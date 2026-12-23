import assert from "node:assert/strict"
import { afterEach, test } from "node:test"
import { mountHook } from "./helpers/dom.mjs"

const { LanternBrowserStorage } = await import(new URL("../../priv/static/lantern_ui_hooks.js", import.meta.url))

let ctx
afterEach(() => ctx.unmount())

const mount = (storage) => {
  globalThis.localStorage = storage
  ctx = mountHook(LanternBrowserStorage, `<span data-key="news" data-on-load="kept"></span>`)
  const { pushEventTo: sent, serverPush } = ctx
  return {
    sent,
    store: (key, value) => serverPush("lantern:store", { key, value }),
  }
}

test("sends what was kept, again after a lost connection, and nothing when there is nothing", () => {
  const kept = new Map()
  const storage = {
    getItem: (key) => kept.get(key) ?? null,
    setItem: (key, value) => kept.set(key, value),
    removeItem: (key) => kept.delete(key),
  }
  let page = mount(storage)
  assert.deepEqual(page.sent, [])
  page.store("other", ["b"])
  page.store("news", ["a"])
  ctx.unmount()

  page = mount(storage)
  assert.deepEqual(page.sent.map(({ event, payload }) => [event, payload]), [["kept", { key: "news", value: ["a"] }]])
  ctx.hook.reconnected()
  assert.equal(page.sent.length, 2)

  page.store("news", null)
  ctx.hook.reconnected()
  assert.equal(page.sent.length, 2)
  assert.equal(kept.size, 0)
})
