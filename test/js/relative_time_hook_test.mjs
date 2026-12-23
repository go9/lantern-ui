import assert from "node:assert/strict"
import { afterEach, mock, test } from "node:test"
import { mountHook } from "./helpers/dom.mjs"
import { LanternRelativeTime, relativeTime } from "../../assets/js/hooks/relative_time.js"

let ctx
afterEach(() => {
  ctx?.unmount()
  mock.timers.reset()
})

const mount = (ago) => {
  mock.timers.enable({ apis: ["Date", "setInterval"], now: Date.parse("2026-12-22T14:03:00Z") })
  const iso = new Date(Date.now() - ago * 1000).toISOString()
  ctx = mountHook(LanternRelativeTime, `<time datetime="${iso}">server<span>, server</span></time>`)
  return ctx.el
}

test("the same words as the server", () => {
  const cases = {
    "-59": "now", "-60": "1 min ago", "-220": "3 min ago", "-7200": "2 hr ago", "-86400": "1 day ago",
    "-2505600": "29 days ago", "-7776000": "3 mo ago", "-69120000": "2 yr ago", 130: "in 2 min", 345610: "in 4 days",
  }
  for (const [seconds, words] of Object.entries(cases)) assert.equal(relativeTime(+seconds), words)
  assert.equal(relativeTime(-86400, "de"), "vor 1 Tag")
})

test("counts on while the page is open, and stops when it is gone", () => {
  const el = mount(50)
  assert.equal(el.firstChild.data, "now")
  mock.timers.tick(15000)
  assert.equal(el.firstChild.data, "1 min ago")
  ctx.hook.destroyed()
  mock.timers.tick(120000)
  assert.equal(el.firstChild.data, "1 min ago")
})

test("a patch that puts the words of the server back is corrected at once", () => {
  const el = mount(180)
  el.innerHTML = "server<span>, server</span>"
  el.setAttribute("datetime", "2026-12-22T13:03:00Z")
  ctx.hook.updated()
  assert.equal(el.firstChild.data, "1 hr ago")
  assert.match(el.title, /^December 22, 2026 at \d+:03/)
  assert.equal(el.lastElementChild.textContent, `, ${el.title}`)
})
