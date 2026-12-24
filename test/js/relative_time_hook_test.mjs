import assert from "node:assert/strict"
import { afterEach, mock, test } from "node:test"
import { mountHook } from "./helpers/dom.mjs"
import { elapsed } from "../../assets/js/elapsed.js"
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

  const short = { "-59": "now", "-220": "3m ago", "-7200": "2h ago", "-86400": "1d ago", "-7776000": "3mo ago", "-69120000": "2y ago", 130: "in 2m" }
  for (const [seconds, words] of Object.entries(short)) assert.equal(relativeTime(+seconds, "en", "narrow"), words)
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

test("counts the time since then every second, and not after it ended", () => {
  const cases = { "-5": "0s", 12: "12s", 184: "3m 4s", 3840: "1h 4m", 183600: "2d 3h", 86400: "1d 0h" }
  for (const [seconds, words] of Object.entries(cases)) assert.equal(elapsed(+seconds), words)

  mock.timers.enable({ apis: ["Date", "setInterval"], now: Date.parse("2026-12-22T14:03:00Z") })
  ctx = mountHook(LanternRelativeTime, `<time datetime="2026-12-22T14:02:50Z" data-format="elapsed">10s</time>`)
  mock.timers.tick(2000)
  assert.equal(ctx.el.textContent, "12s")
  ctx.el.dataset.until = "2026-12-22T14:02:55Z"
  ctx.hook.updated()
  mock.timers.tick(2000)
  assert.equal(ctx.el.textContent, "5s")
})

test("numeric dates are the browser's own", () => {
  mock.timers.enable({ apis: ["Date", "setInterval"], now: Date.parse("2026-12-24T14:03:00Z") })
  const date = new Date("2026-12-22T14:02:50Z")
  for (const [format, text] of [["numeric", date.toLocaleDateString("en")], ["numeric_full", date.toLocaleString("en")]]) {
    const time = mountHook(LanternRelativeTime, `<time datetime="2026-12-22T14:02:50Z" data-format="${format}">server</time>`)
    assert.equal(time.el.textContent, text)
    time.unmount()
  }
  ctx = null
})
