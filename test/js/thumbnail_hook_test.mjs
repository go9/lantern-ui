import assert from "node:assert/strict"
import test from "node:test"

import { hooks, mountHook } from "./helpers/dom.mjs"
import { sleep } from "./helpers/zag_mount.mjs"

const thumbnail = (src = "https://x.test/a.png") =>
  mountHook(hooks.LanternThumbnail, `<button id="th" class="lui-thumbnail"><img src="${src}" alt=""></button>`, { rootId: "th" })

// The place of the larger image is worked out a moment later.
const close = (m) => sleep(10).then(() => m.unmount())

const preview = (m) => m.document.querySelector(".lui-thumbnail-preview")
const send = (m, type, init) => m.el.dispatchEvent(new m.window.KeyboardEvent(type, init))

test("the larger image shows on hover and on focus, and goes again", async () => {
  const m = thumbnail()
  for (const [on, off] of [["mouseenter", "mouseleave"], ["focus", "blur"]]) {
    send(m, on)
    assert.equal(preview(m).querySelector("img").src, "https://x.test/a.png")
    assert.equal(preview(m).getAttribute("aria-hidden"), "true")
    send(m, off)
    assert.equal(preview(m), null)
  }
  await close(m)
})

test("Escape closes it, other keys do not, and a removed row takes it along", async () => {
  const m = thumbnail()
  send(m, "focus")
  send(m, "keydown", { key: "a" })
  assert.ok(preview(m))
  send(m, "keydown", { key: "Escape" })
  assert.equal(preview(m), null)
  send(m, "focus")
  m.hook.destroyed()
  assert.equal(preview(m), null)
  await close(m)
})

test("focus on a hovered thumbnail makes no second one", async () => {
  const m = thumbnail()
  send(m, "mouseenter")
  send(m, "focus")
  assert.equal(m.document.querySelectorAll(".lui-thumbnail-preview").length, 1)
  await close(m)
})

test("an open one follows a new source", async () => {
  const m = thumbnail()
  send(m, "mouseenter")
  m.el.querySelector("img").src = "https://x.test/b.png"
  m.hook.updated()
  assert.equal(preview(m).querySelector("img").src, "https://x.test/b.png")
  await close(m)
})

test("an image that does not load has no larger one, also after a patch, until it has a new source", async () => {
  const m = thumbnail()
  send(m, "mouseenter")
  m.el.querySelector("img").dispatchEvent(new m.window.Event("error"))
  assert.equal(m.el.hasAttribute("data-broken"), true)
  assert.equal(preview(m), null)
  send(m, "mouseenter")
  assert.equal(preview(m), null)

  m.el.removeAttribute("data-broken") // A patch drops what the server did not render.
  m.hook.updated()
  assert.equal(m.el.hasAttribute("data-broken"), true)

  m.el.innerHTML = '<img src="https://x.test/b.png" alt="">'
  m.hook.updated()
  assert.equal(m.el.hasAttribute("data-broken"), false)
  m.el.querySelector("img").dispatchEvent(new m.window.Event("error"))
  assert.equal(m.el.hasAttribute("data-broken"), true)
  await close(m)
})
