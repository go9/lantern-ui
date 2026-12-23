// The gestures of flow_canvas with real pointers, keys and touches: node test/qa/flow_canvas.mjs [name]
// BASE=http://127.0.0.1:4013 CHROME_PATH=/usr/bin/chromium (server: see server.exs)
import assert from "node:assert/strict"
import puppeteer from "puppeteer-core"

import { watchNetwork } from "./idle.mjs"

const BASE = process.env.BASE || "http://127.0.0.1:4013"
const sleep = (ms) => new Promise((resolve) => setTimeout(resolve, ms))
const browser = await puppeteer.launch({
  executablePath: process.env.CHROME_PATH || "/usr/bin/chromium",
  headless: true,
  args: ["--no-sandbox"],
})

// One open page with short names for what every test does.
async function visit(query = "", { width = 1000, height = 700, touch = false, script = true, motion = "reduce", early } = {}) {
  const page = await browser.newPage()
  const idle = watchNetwork(page)
  const errors = []
  page.on("pageerror", (error) => errors.push(error.message))
  await page.setJavaScriptEnabled(script)
  if (early) await page.evaluateOnNewDocument(early)
  await page.emulateMediaFeatures([{ name: "prefers-reduced-motion", value: motion }])
  await page.setViewport({ width, height, hasTouch: touch, isMobile: touch })
  await page.goto(`${BASE}/flow_canvas?${query}`)
  if (script) {
    await page.waitForSelector(".phx-connected")
    await idle()
  }
  const box = (id, part = "", canvas = "flow") =>
    page.$eval(`#${canvas} [data-node="${id}"] ${part}`, (el) => {
      const { x, y, width, height } = el.getBoundingClientRect()
      return { x: x + width / 2, y: y + height / 2, left: x, top: y, width, height }
    })
  const t = {
    page, errors, box,
    out: (id, canvas) => box(id, '[data-part="output"]', canvas),
    log: () => page.$eval("#log", (el) => el.textContent),
    // Waits until the server has logged this.
    logged: (text) =>
      page
        .waitForFunction((text) => document.querySelector("#log").textContent.match(text), { timeout: 3000 }, text)
        .catch(async () => assert.fail(`"${await t.log()}" does not match ${text}`)),
    status: () => page.$eval('#flow [data-part="status"]', (el) => el.textContent),
    draft: () => page.$eval('#flow [data-part="draft"]', (el) => el.getAttribute("d") || ""),
    can: () => page.$$eval("#flow [data-can]", (els) => els.map((el) => `${el.dataset.node}:${el.dataset.can}`).join(" ")),
    line: (from, to) => page.$(`#flow [data-source="${from}"][data-target="${to}"]`),
    // A click by script moves no pointer and no focus.
    server: async (what) => {
      await page.$eval(`#${what}`, (el) => el.click())
      await sleep(120)
    },
    press: async (...keys) => {
      for (const key of keys) await page.keyboard.press(key)
      await sleep(60)
    },
    grab: async ({ x, y }, dx = 12, dy = 0) => {
      await page.mouse.move(x, y)
      await page.mouse.down()
      await page.mouse.move(x + dx, y + dy, { steps: 3 })
    },
    drop: async ({ x, y }) => {
      await page.mouse.move(x, y, { steps: 6 })
      await page.mouse.up()
      await sleep(120)
    },
  }
  return t
}

const near = (a, b, by = 1.5, what = "") => assert.ok(Math.abs(a - b) <= by, `${what} ${a} is not ${b}`)
const same = (a, b, what) => ["left", "top", "width"].forEach((key) => near(a[key], b[key], 0.75, `${what} ${key}`))

const tests = {
  "the page is right before the script, and the script moves nothing": async () => {
    for (const width of [1000, 390]) {
      const plain = await visit("", { width, script: false })
      const t = await visit("", { width })
      for (const id of ["repo", "web", "main", "logs"]) same(await t.box(id), await plain.box(id), `${id} at ${width}`)
      // The first view in the script is the one in the style sheet.
      await t.server("tick")
      for (const page of [t.page, plain.page]) await page.setViewport({ width: width - 40, height: 700 })
      await sleep(100)
      for (const id of ["repo", "main"]) same(await t.box(id), await plain.box(id), `${id} after a resize from ${width}`)
      await plain.page.close()
      await t.page.close()
    }
  },

  "nothing slides or jumps while the page loads": async () => {
    // The place of the canvas in every frame, read after the frame has been drawn.
    const early = () => {
      window.places = []
      const { port1, port2 } = new MessageChannel()
      port1.onmessage = () => {
        const world = document.querySelector('#flow [data-part="world"]')
        const at = world && getComputedStyle(world).transform
        if (at && window.places.at(-1) !== at) window.places.push(at)
        requestAnimationFrame(() => port2.postMessage(0))
      }
      port2.postMessage(0)
    }
    for (let i = 0; i < 3; i++) {
      const t = await visit("many=1", { motion: "no-preference", early })
      await sleep(250)
      const places = await t.page.evaluate(() => window.places)
      assert.equal(places.length, 1, places.join("  "))
      await t.page.close()
    }
  },

  "dragging from an output to anywhere on a box connects": async () => {
    const t = await visit()
    await t.grab(await t.out("repo"))
    assert.equal(await t.can(), "web:false worker:true main:false logs:false")
    assert.match(await t.draft(), /^M/)
    const { left, top } = await t.box("worker")
    await t.drop({ x: left + 60, y: top + 8 })
    await t.logged(String.raw`connect repo worker`)
    assert.ok(await t.line("repo", "worker"))
    assert.equal(await t.draft(), "")
    assert.equal(await t.can(), "")
    assert.doesNotMatch(await t.log(), /select/)
    return t
  },

  "near the input handle is near enough": async () => {
    const t = await visit()
    await t.grab(await t.out("worker"))
    const { left, y } = await t.box("main")
    await t.drop({ x: left - 14, y: y + 6 })
    await t.logged(String.raw`connect worker main`)
    return t
  },

  "a box that cannot take it says so": async () => {
    const t = await visit()
    await t.grab(await t.out("repo"))
    const main = await t.box("main")
    await t.page.mouse.move(main.x, main.y, { steps: 4 })
    assert.equal(await t.status(), "repo cannot connect to main.")
    assert.equal(await t.log(), "", "before the server hears of it")
    await t.drop(main)
    await t.logged(String.raw`refuse source=repo target=main`)
    assert.equal(await t.status(), "repo cannot connect to main.")
    assert.equal(await t.draft(), "")
    await t.grab(await t.out("repo"))
    await t.drop(await t.box("web"))
    assert.equal(await t.status(), "repo is already connected to web.")
    return t
  },

  "the empty canvas tells where the line ended": async () => {
    const t = await visit()
    await t.grab(await t.out("worker"))
    const { left, top, height } = await t.box("logs")
    await t.drop({ x: left, y: top + height + 60 })
    const [, x] = (await t.log()).match(/empty source=worker x=(-?\d+) y=-?\d+/)
    near(Number(x), Number(await t.page.$eval('#flow [data-node="logs"]', (el) => el.style.getPropertyValue("--x"))), 2)
    return t
  },

  "the line goes away when the server adds no edge": async () => {
    const t = await visit("ask=1")
    await t.grab(await t.out("repo"))
    await t.drop(await t.box("worker"))
    await t.logged(String.raw`connect repo worker`)
    assert.equal(await t.draft(), "")
    assert.equal(await t.line("repo", "worker"), null)
    return t
  },

  "keys: Enter starts, Tab chooses, Enter connects, Escape stops": async () => {
    const t = await visit()
    const focus = () => t.page.evaluate(() => `${document.activeElement.closest("[data-node]")?.dataset.node} ${document.activeElement.dataset.part}`)
    await t.page.focus('#flow [data-node="worker"] [data-part="output"]')
    await t.press("Enter")
    assert.match(await t.status(), /Connect worker: Tab goes through the boxes that can take it, Enter connects, Escape stops/)
    await t.press("Tab")
    assert.equal(await focus(), "logs box")
    assert.match(await t.status(), /logs, 1 of 2/)
    await t.press("ArrowDown")
    assert.equal(await focus(), "main box")
    await t.press("Escape")
    assert.equal(await focus(), "worker output")
    assert.equal(await t.can(), "")
    await t.press("Enter", "Tab", "Enter")
    await t.logged(String.raw`^connect worker logs$`)
    assert.equal(await focus(), "worker output")
    await t.press("Enter", "Enter")
    await t.logged(String.raw`empty source=worker`)
    return t
  },

  "one tab stop for each control": async () => {
    const t = await visit()
    await t.page.focus('#flow [data-part="view"]')
    const stops = []
    for (let i = 0; i < 12; i++) {
      await t.page.keyboard.press("Tab")
      stops.push(await t.page.evaluate(() => `${document.activeElement.closest("[data-node]")?.dataset.node ?? ""}.${document.activeElement.dataset.part ?? document.activeElement.id}`))
    }
    assert.equal(stops.join(" "), "repo.box repo.output web.box web.output worker.box worker.output main.box logs.box logs.own .zoom-out .zoom-in .fit")
    return t
  },

  "a press selects, a drag moves, and neither does both": async () => {
    const t = await visit()
    const before = await t.box("web")
    await t.grab(before)
    await t.drop({ x: before.x + 40, y: before.y - 60 })
    assert.equal(await t.log(), "")
    const moved = await t.box("web")
    near(moved.x, before.x + 40)
    near(moved.y, before.y - 60)
    const reset = () => t.page.$eval('#flow [data-part="reset"]', (el) => el.checkVisibility())
    assert.equal(await reset(), true)
    await t.server("tick")
    await t.server("connect-worker")
    same(await t.box("web"), moved, "after a patch")
    await t.page.mouse.click(moved.x, moved.y)
    await t.logged('^select "web"$')
    assert.equal(await t.page.$eval('#flow [data-node="web"] [data-part="box"]', (el) => el.getAttribute("aria-pressed")), "true")
    assert.equal(await t.page.$$eval("#flow [data-lit]", (els) => els.length), 2)
    await t.page.click('#flow [data-part="reset"]')
    await sleep(60)
    assert.equal(await reset(), false)
    await t.page.reload()
    await t.page.waitForSelector(".phx-connected")
    await t.server("tick")
    const plain = await visit("", { script: false })
    const [ours, lines] = await Promise.all([t, plain].map(({ page }) => page.$$eval("#flow [data-source] path", (els) => els.map((el) => el.getAttribute("d")).join())))
    assert.equal(ours, lines, "the script draws the lines of the server")
    await plain.page.close()
    return t
  },

  "arrows move the box that has the focus": async () => {
    const t = await visit("keep=1")
    const before = await t.box("web")
    await t.page.focus('#flow [data-node="web"] [data-part="box"]')
    await t.press("ArrowDown", "ArrowDown")
    await t.page.keyboard.down("Shift")
    await t.press("ArrowRight")
    await t.page.keyboard.up("Shift")
    const z = before.width / 200
    near((await t.box("web")).y, before.y + 20 * z)
    near((await t.box("web")).x, before.x + 50 * z)
    await sleep(400)
    assert.equal((await t.log()).split("\n").length, 1, "one event for a run of keys")
    return t
  },

  "a place kept on the server never flickers": async () => {
    const t = await visit("keep=1", { motion: "no-preference" })
    const { x, y } = await t.box("web")
    await t.grab({ x, y })
    await t.page.mouse.move(x + 30, y + 70, { steps: 4 })
    await t.page.evaluate(() => {
      window.seen = []
      const look = () => {
        window.seen.push(Math.round(document.querySelector('#flow [data-node="web"]').getBoundingClientRect().top))
        requestAnimationFrame(look)
      }
      look()
    })
    await t.page.mouse.up()
    await sleep(500)
    await t.logged(String.raw`^move web -?\d+ -?\d+$`)
    const seen = await t.page.evaluate(() => window.seen)
    assert.equal(new Set(seen).size, 1, seen.join())
    await t.page.click('#flow [data-part="reset"]')
    await t.logged(String.raw`reset$`)
    // It glides back, on a busy machine a little later.
    for (let i = 0; i < 20 && Math.abs((await t.box("web")).y - y) > 2; i++) await sleep(100)
    near((await t.box("web")).y, y, 2)
    return t
  },

  "pan and zoom": async () => {
    const t = await visit()
    const web = await t.box("web")
    const empty = { x: web.x, y: web.top - 70 }
    await t.grab(empty)
    await t.drop({ x: empty.x + 60, y: empty.y + 30 })
    const panned = await t.box("web")
    near(panned.x, web.x + 60)
    near(panned.y, web.y + 30)
    assert.equal(await t.log(), "", "a pan is no click")

    // The corner of the box stays under the pointer.
    await t.page.mouse.move(panned.left, panned.top)
    await t.page.keyboard.down("Control")
    await t.page.mouse.wheel({ deltaY: -30 })
    await t.page.mouse.wheel({ deltaY: -30 })
    await sleep(100)
    await t.page.keyboard.up("Control")
    const zoomed = await t.box("web")
    assert.ok(zoomed.width > panned.width * 1.2)
    near(zoomed.left, panned.left)
    near(zoomed.top, panned.top)

    assert.equal(await t.page.evaluate(() => scrollY), 0)
    await t.page.mouse.wheel({ deltaY: 100 })
    await sleep(200)
    assert.equal(await t.page.evaluate(() => scrollY), 100, "the plain wheel scrolls the page")
    same({ ...(await t.box("web")), top: (await t.box("web")).top + 100 }, zoomed, "and not the canvas")

    await t.page.focus('#flow [data-part="view"]')
    await t.press("0")
    near((await t.box("web")).width, web.width)
    await t.press("ArrowRight")
    near((await t.box("web")).x, web.x - 50)
    await t.press("+")
    assert.ok((await t.box("web")).width > web.width)
    await t.page.click('#flow [data-part="fit"]')
    await sleep(60)
    near((await t.box("web")).x, web.x)
    return t
  },

  "Escape clears the selection": async () => {
    const t = await visit()
    const { x, y } = await t.box("web")
    await t.page.mouse.click(x, y)
    await t.logged("web")
    await t.press("Escape")
    await t.logged("nil")
    await t.press("Escape")
    await sleep(60)
    assert.equal(await t.log(), 'select "web"\nselect nil')
    return t
  },

  "the server patches while a box is held": async () => {
    const t = await visit()
    const { x, y } = await t.box("web")
    await t.grab({ x, y })
    for (const what of ["tick", "add", "relabel", "resize", "connect-worker"]) {
      await t.server(what)
      await t.page.mouse.move(x + 20, y + 40)
      const now = await t.box("web")
      near(now.left + 100 * (now.width / 200), x + 20, 2, what)
      assert.ok(await t.page.$('#flow [data-node="web"][data-held]'), what)
    }
    await t.server("remove-web")
    assert.equal(await t.page.$("#flow[data-busy]"), null)
    await t.page.mouse.move(x, y)
    await t.page.mouse.up()
    await t.grab(await t.box("main"))
    assert.ok(await t.page.$('#flow [data-node="main"][data-held]'), "the next drag works")
    await t.page.mouse.up()
    return t
  },

  "the server patches while a line is drawn": async () => {
    const t = await visit()
    await t.grab(await t.out("web"))
    const logs = await t.box("logs")
    await t.page.mouse.move(logs.x, logs.y, { steps: 4 })
    const line = await t.draft()
    for (const what of ["tick", "relabel"]) {
      await t.server(what)
      assert.equal(await t.draft(), line, what)
      assert.match(await t.can(), /logs:true/, what)
    }
    await t.server("add")
    assert.match(await t.can(), /new:true/)
    await t.server("remove-web")
    assert.equal(await t.draft(), "")
    assert.equal(await t.can(), "")
    await t.page.mouse.up()
    assert.equal(await t.log(), "")
    return t
  },

  "a dropped socket": async () => {
    const t = await visit("keep=1")
    const { x, y } = await t.box("web")
    await t.grab({ x, y })
    await t.page.evaluate(() => window.liveSocket.disconnect())
    await t.drop({ x: x + 40, y: y + 80 })
    near((await t.box("web")).y, y + 80)
    await t.grab(await t.out("repo"))
    await t.drop(await t.box("worker"))
    assert.match(await t.status(), /Not connected/)
    assert.equal(await t.draft(), "")
    await t.page.evaluate(() => window.liveSocket.connect())
    await t.page.waitForFunction(() => document.querySelector("#log").textContent.includes("move web"))
    near((await t.box("web")).y, y + 80, 2)
    return t
  },

  "a canvas in a dialog, and two on a page": async () => {
    const t = await visit()
    await t.page.$eval("#modal", (el) => el.dispatchEvent(new CustomEvent("lantern:dialog:open")))
    await sleep(500)
    const open = () => t.page.$eval('#modal [role="dialog"]', (el) => el.checkVisibility())
    assert.ok((await t.box("web", "", "inner")).left < 700, "the dialog has the width of the canvas")
    await t.grab(await t.out("repo", "inner"))
    await t.press("Escape")
    assert.equal(await open(), true, "Escape stops the line first")
    await t.page.mouse.up()
    await t.page.focus('#inner [data-part="view"]')
    await t.press("Escape")
    await t.logged(String.raw`inner-select id=`)
    assert.equal(await open(), true, "then the selection")
    await t.grab(await t.out("repo", "inner"))
    await t.drop(await t.box("worker", "", "inner"))
    await t.logged(String.raw`connect repo worker`)
    assert.equal(await t.page.$("#second [data-can], #flow [data-can]"), null)
    return t
  },

  "right to left": async () => {
    const t = await visit("dir=rtl")
    assert.ok((await t.box("repo")).x > (await t.box("web")).x)
    const end = await t.page.$eval('#flow [data-source="repo"][data-target="web"] path', (el) => el.getBoundingClientRect().left)
    const web = await t.box("web")
    near(end, web.left + web.width, 6, "the line ends at the box")
    await t.grab(web)
    await t.drop({ x: web.x - 50, y: web.y + 60 })
    near((await t.box("web")).x, web.x - 50)
    await t.grab(await t.out("worker"))
    const logs = await t.box("logs")
    await t.drop(logs)
    await t.logged(String.raw`connect worker logs`)
    const before = await t.box("logs")
    await t.grab({ x: before.x, y: before.top + before.height + 50 })
    await t.drop({ x: before.x + 30, y: before.top + before.height + 50 })
    near((await t.box("logs")).x, before.x + 30)
    return t
  },

  "fingers: swipe scrolls, hold moves, handle connects": async () => {
    const t = await visit("", { width: 390, height: 800, touch: true })
    const { touchscreen } = t.page
    const slide = async (from, to, wait = 0) => {
      await touchscreen.touchStart(from.x, from.y)
      await sleep(wait)
      for (let i = 1; i <= 8; i++) {
        await touchscreen.touchMove(from.x + ((to.x - from.x) * i) / 8, from.y + ((to.y - from.y) * i) / 8)
        await sleep(16)
      }
      await touchscreen.touchEnd()
      await sleep(100)
      await still()
    }
    // A quick swipe rolls on after the finger is gone, for as long as it likes, also through a scrollTo.
    const still = () =>
      t.page.evaluate(async () => {
        for (let same = 0, last = scrollY; same < 15; last = scrollY) {
          await new Promise(requestAnimationFrame)
          same = scrollY === last ? same + 1 : 0
        }
      })
    const repo = await t.box("repo")
    await slide(repo, { x: repo.x, y: repo.y - 120 })
    assert.ok((await t.page.evaluate(() => scrollY)) > 60, "a swipe on a box scrolls the page")
    await t.page.evaluate(() => scrollTo(0, 0))
    await sleep(100)

    const start = await t.box("repo")
    await slide(start, { x: start.x + 10, y: start.y - 60 }, 450)
    near((await t.box("repo")).y, start.y - 60, 2, "held")
    assert.equal(await t.page.evaluate(() => scrollY), 0)

    const out = await t.out("repo")
    assert.ok(out.width >= 43.5, `the handle is ${out.width} px wide`)
    const worker = await t.box("worker")
    await slide(out, { x: worker.left + 30, y: worker.y })
    await t.logged(String.raw`connect repo worker`)

    const web = await t.box("web")
    await slide({ x: 200, y: 300 }, { x: 60, y: 300 })
    near((await t.box("web")).x, web.x - 140, 12, "a swipe sideways pans")

    const handle = await t.out("worker")
    await touchscreen.tap(handle.x, handle.y)
    await sleep(200)
    assert.equal(await t.status(), "Connect worker to…")
    const logs = await t.box("logs")
    await touchscreen.tap(logs.left + logs.width - 30, logs.y - 16)
    await sleep(200)
    await t.logged(String.raw`connect worker logs`)
    return t
  },

  "two fingers pinch": async () => {
    const t = await visit("", { width: 390, height: 800, touch: true })
    const before = await t.box("web")
    const one = await t.page.touchscreen.touchStart(100, 150)
    const two = await t.page.touchscreen.touchStart(200, 150)
    for (let i = 1; i <= 6; i++) {
      await one.move(100 - i * 5, 150)
      await two.move(200 + i * 5, 150)
    }
    near((await t.box("web")).width, before.width * 1.6, 3)
    await one.end()
    await two.end()
    return t
  },

  "the canvas follows a line to its edge": async () => {
    const t = await visit("", { width: 390 })
    await t.grab(await t.out("repo"))
    const before = await t.box("web")
    await t.page.mouse.move(365, 200)
    // It moves with each frame, so a busy computer needs longer.
    for (let i = 0; i < 40 && (await t.box("web")).x >= before.x - 60; i++) await sleep(100)
    assert.ok((await t.box("web")).x < before.x - 60)
    await t.press("Escape")
    await t.page.mouse.up()
    assert.equal(await t.log(), "")
    return t
  },

  "sixty boxes": async () => {
    const t = await visit("many=1", { motion: "no-preference" })
    const boxes = await t.page.$$eval("#flow [data-node]", (els) => els.map((el) => el.getBoundingClientRect().toJSON()))
    assert.equal(boxes.length, 60)
    for (const [i, a] of boxes.entries())
      for (const b of boxes.slice(i + 1))
        assert.ok(a.right <= b.left || b.right <= a.left || a.bottom <= b.top || b.bottom <= a.top, "two boxes overlap")
    const first = await t.page.$$eval("#flow [data-node]", (els) => {
      const inside = document.querySelector("#flow").getBoundingClientRect()
      return els.map((el) => el.getBoundingClientRect()).filter((r) => r.left >= inside.left && r.top >= inside.top && r.bottom <= inside.bottom && r.right <= inside.right).length
    })
    assert.ok(first >= 3, `${first} boxes in the first view`)
    await t.page.evaluate(() => {
      window.frames = []
      let last = performance.now()
      const tick = (now) => (window.frames.push(now - last), (last = now), requestAnimationFrame(tick))
      requestAnimationFrame(tick)
    })
    await t.grab({ x: 500, y: 40 }, 0, 12)
    for (let i = 0; i < 40; i++) await t.page.mouse.move(500 + Math.sin(i / 5) * 120, 100 + i * 2)
    await t.page.mouse.up()
    const frames = (await t.page.evaluate(() => window.frames)).sort((a, b) => a - b)
    const cost = await t.page.metrics()
    console.log(`   80 moves: script ${(cost.ScriptDuration * 1000).toFixed()} ms, style ${(cost.RecalcStyleDuration * 1000).toFixed()} ms, layout ${(cost.LayoutDuration * 1000).toFixed()} ms since load`)
    console.log(`   pan with 60 boxes: median frame ${frames[frames.length >> 1].toFixed(1)} ms, p95 ${frames[Math.floor(frames.length * 0.95)].toFixed(1)} ms`)
    return t
  },

  "letting go outside the canvas joins nothing": async () => {
    const t = await visit("", { width: 390 })
    const { left: edge, width } = await t.page.$eval("#flow", (el) => el.getBoundingClientRect().toJSON())
    const logs = await t.box("logs")
    const empty = { x: 200, y: 60 }
    await t.grab(empty)
    await t.drop({ x: empty.x + edge + width + 4 - logs.left, y: empty.y })
    const hidden = await t.box("logs")
    assert.ok(hidden.left > edge + width, "the input is just outside")
    const out = await t.out("worker")
    // Without frames the canvas does not follow the line, as with a quick hand.
    await t.page.evaluate(() => ([window.frame, window.requestAnimationFrame] = [window.requestAnimationFrame, () => 0]))
    await t.page.mouse.move(out.x, out.y)
    await t.page.mouse.down()
    await t.page.mouse.move(edge + width + 6, hidden.y)
    await t.page.mouse.up()
    await t.page.evaluate(() => (window.requestAnimationFrame = window.frame))
    await sleep(200)
    assert.equal(await t.log(), "")
    assert.equal(await t.draft(), "")
    return t
  },

  "Enter again while the server is slow, or held down, makes no box": async () => {
    const t = await visit("ask=1")
    await t.page.evaluate(() => window.liveSocket.enableLatencySim(600))
    await t.page.focus('#flow [data-node="worker"] [data-part="output"]')
    await t.press("Enter", "Tab", "Enter", "Enter")
    await sleep(1500)
    assert.equal(await t.log(), "connect worker logs")
    await t.page.evaluate(() => window.liveSocket.disableLatencySim())
    for (let i = 0; i < 4; i++) await t.page.keyboard.down("Enter")
    await t.page.keyboard.up("Enter")
    await sleep(200)
    assert.equal(await t.log(), "connect worker logs")
    assert.match(await t.status(), /^Connect worker/)
    return t
  },

  "on_move: the box goes where the server says": async () => {
    for (const how of ["snap", "stuck"]) {
      const t = await visit(`keep=1&${how}=1`)
      const start = await t.box("web")
      await t.grab(start)
      await t.drop({ x: start.x + 37, y: start.y + 90 })
      await t.logged(how === "snap" ? "move web" : "stuck web")
      await sleep(100)
      const at = await t.page.$eval('#flow [data-node="web"]', (el) => [el.style.getPropertyValue("--x"), el.style.getPropertyValue("--y"), el.style.translate])
      assert.equal(at[2], "", "nothing over the place of the server")
      if (how === "snap") assert.equal(Number(at[0]) % 100 + Number(at[1]), 200)
      else same(await t.box("web"), start, "a move the server ignores")
      await t.page.close()
    }
  },

  "Fit to view and 0 show everything": async () => {
    const t = await visit("many=1")
    const inside = () => t.page.$$eval("#flow [data-node]", (els) => {
      const all = document.querySelector("#flow").getBoundingClientRect()
      return els.map((el) => el.getBoundingClientRect()).filter((r) => r.left >= all.left && r.top >= all.top && r.bottom <= all.bottom && r.right <= all.right).length
    })
    await t.page.focus('#flow [data-part="view"]')
    await t.press("0")
    assert.equal(await inside(), 60)
    const { width } = await t.box("n1")
    await t.press("-")
    assert.ok((await t.box("n1")).width <= width, "zooming out from there never zooms in")
    await t.press("+", "+", "+", "+")
    await t.page.click('#flow [data-part="fit"]')
    await sleep(60)
    assert.equal(await inside(), 60)
    return t
  },

  "a clicked line ends when people go elsewhere": async () => {
    const t = await visit()
    const click = async () => {
      const { x, y } = await t.out("worker")
      await t.page.mouse.click(x, y)
      assert.match(await t.can(), /logs:true/)
    }
    await click()
    const { x, y } = await t.box("main")
    await t.page.mouse.move(x, y - 60)
    assert.match(await t.draft(), /^M/)
    const other = await t.page.$eval("#other", (el) => el.getBoundingClientRect().toJSON())
    await t.page.mouse.move(other.x + 9, other.y + 9)
    assert.equal(await t.draft(), "", "it does not follow the pointer off the canvas")
    await t.page.mouse.move(x, y - 60)
    assert.match(await t.draft(), /^M/, "and is back with it")
    await t.page.mouse.click(other.x + 9, other.y + 9)
    assert.equal(await t.can(), "", "a click elsewhere ends it")
    await click()
    await t.page.evaluate(() => {
      document.querySelector("#other").addEventListener("keydown", (event) => (window.heard = event.key))
      document.querySelector("#other").focus()
    })
    await t.press("Escape")
    assert.equal(await t.page.evaluate(() => window.heard), "Escape", "the field gets its own Escape")
    return t
  },

  "Escape during a drag undoes it and nothing else": async () => {
    const t = await visit()
    const web = await t.box("web")
    await t.page.mouse.click(web.x, web.y)
    await t.logged("web")
    for (const from of [web, { x: web.x, y: web.top - 70 }, await t.out("web")]) {
      await t.grab(from, 30, 10)
      await t.press("Escape")
      await t.page.mouse.up()
      await sleep(80)
    }
    assert.equal(await t.log(), 'select "web"')
    await t.page.mouse.click(web.x, web.top - 70)
    await t.logged("nil")
    return t
  },

  "a server that says no gives the reason": async () => {
    const t = await visit("deny=1")
    await t.grab(await t.out("worker"))
    await t.drop(await t.box("logs"))
    await t.page.waitForFunction(() => document.querySelector('#flow [data-part="status"]').textContent === "logs is read-only.")
    assert.equal(await t.draft(), "")
    return t
  },

  "a new line moves no box, and a new box finds room": async () => {
    const t = await visit()
    const ids = ["repo", "web", "worker", "main", "logs"]
    const all = async () => JSON.stringify(await Promise.all(ids.map((id) => t.box(id))))
    const before = await all()
    await t.grab(await t.out("worker"))
    await t.drop(await t.box("logs"))
    await t.logged("connect worker logs")
    assert.equal(await all(), before)
    await t.page.focus('#flow [data-node="repo"] [data-part="output"]')
    await t.press("Enter", "Tab", "Enter")
    await t.logged("connect repo worker")
    assert.equal(await all(), before)
    await t.server("add")
    assert.equal(await all(), before)
    const added = await t.box("new")
    for (const id of ids) {
      const { left, top, width, height } = await t.box(id)
      assert.ok(added.left >= left + width || added.left + added.width <= left || added.top >= top + height || added.top + added.height <= top, `the new box covers ${id}`)
    }
    return t
  },

  "a line is selected and removed, with the pointer and with keys": async () => {
    const t = await visit("cut=1")
    const picked = () => t.page.$$eval("#flow [data-picked]", (els) => els.map((el) => `${el.dataset.source} ${el.dataset.target}`).join())
    const cut = () => t.page.$eval('#flow [data-part="cut"]', (el) => el.checkVisibility() && el.getBoundingClientRect().toJSON())
    const middle = async (from, to) => {
      const [a, b] = [await t.out(from), await t.box(to)]
      return { x: a.x + 22, y: a.y + 2, end: b.left }
    }
    const at = await middle("repo", "web")
    await t.page.mouse.click(at.x, at.y)
    assert.equal(await picked(), "repo web")
    const button = await cut()
    near(button.width, 24, 8, "the same size at every zoom")
    await t.press("Escape")
    assert.equal(await picked(), "")
    assert.equal(await cut(), false)

    await t.page.mouse.click(at.x, at.y)
    await t.page.mouse.click(button.x + button.width / 2, button.y + button.height / 2)
    await t.logged("^disconnect repo web$")
    await sleep(60)
    assert.equal(await t.line("repo", "web"), null)
    assert.equal(await cut(), false)
    assert.equal(await t.page.evaluate(() => document.activeElement.dataset.part), "view")

    // The lines come after the buttons, and the last one of the canvas is left.
    await t.page.focus('#flow [data-part="fit"]')
    await t.press("Tab")
    assert.equal(await picked(), "web main")
    assert.ok(await cut())
    await t.press("Delete")
    await t.logged("disconnect web main")
    await t.press("Delete")
    await sleep(60)
    assert.equal((await t.log()).match(/disconnect/g).length, 2)

    const plain = await visit()
    await plain.page.mouse.click(at.x, at.y)
    assert.equal(await plain.page.$("#flow [data-picked]"), null)
    assert.equal(await plain.page.$('#flow [data-part="line"]'), null)
    await plain.page.close()
    return t
  },

  "a dashed or live line can be hit anywhere": async () => {
    const t = await visit("cut=1")
    const missed = await t.page.$$eval("#flow [data-source]", (lines) => lines.flatMap((line) => {
      const path = line.querySelector(".lui-flow-hit")
      const [length, screen] = [path.getTotalLength(), path.getScreenCTM()]
      // Not at the ends: the handles are there.
      return Array.from({ length: 60 }, (_, i) => path.getPointAtLength(20 + ((length - 40) * i) / 59).matrixTransform(screen))
        .filter(({ x, y }) => document.elementFromPoint(x, y)?.closest("[data-source]") !== line)
        .map(({ x }) => `${line.dataset.line} at ${Math.round(x)}`)
    }))
    assert.deepEqual(missed, [])
    return t
  },

  "readonly: only the view and the selection": async () => {
    const t = await visit("readonly=1&cut=1&keep=1")
    assert.equal(await t.page.$('#flow :is([data-part="output"], [data-part="input"], [data-part="cut"], [data-part="line"])'), null)
    const web = await t.box("web")
    await t.grab(web)
    await t.drop({ x: web.x + 40, y: web.y + 30 })
    const [now, main] = [await t.box("web"), await t.box("main")]
    near(now.x, web.x + 40, 2, "a drag on a box pans")
    await t.page.focus('#flow [data-node="web"] [data-part="box"]')
    await t.press("ArrowDown")
    near((await t.box("main")).y, main.y - 50, 2, "and so do the arrows")
    await t.press("Enter")
    await t.logged('^select "web"$')
    return t
  },

  "a second finger does not end what the first one holds": async () => {
    const t = await visit("", { width: 390, height: 800, touch: true })
    const out = await t.out("worker")
    const one = await t.page.touchscreen.touchStart(out.x, out.y)
    await one.move(out.x + 12, out.y + 60)
    assert.match(await t.draft(), /^M/)
    const palm = await t.page.touchscreen.touchStart(60, 60)
    await palm.move(64, 66)
    await palm.end()
    assert.match(await t.draft(), /^M/)
    const logs = await t.box("logs")
    await one.move(logs.left + 20, logs.y)
    await one.end()
    await t.logged("connect worker logs")
    return t
  },

  "the caller's own button in a box": async () => {
    const t = await visit()
    await t.page.click("#own")
    await t.logged(String.raw`^own`)
    assert.doesNotMatch(await t.log(), /select/)
    return t
  },
}

let failed = 0
const names = Object.keys(tests).filter((name) => name.includes(process.argv[2] || ""))
for (const name of names) {
  try {
    const t = await tests[name]()
    if (t) {
      assert.deepEqual(t.errors, [])
      await t.page.close()
    }
    console.log(`ok   ${name}`)
  } catch (error) {
    failed++
    console.log(`FAIL ${name}\n     ${error.message.split("\n").slice(0, 8).join("\n     ")}\n     ${error.stack.match(/flow_canvas\.mjs:\d+/g)?.slice(-3).join(" ")}`)
  }
}
await browser.close()
console.log(`flow_canvas: ${names.length - failed} of ${names.length} passed`)
process.exit(failed ? 1 : 0)
