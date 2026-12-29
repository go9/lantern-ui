// What only a browser can say about the parts for work that people decide on.
// PORT=4013 MIX_ENV=test mix run --no-halt test/qa/server.exs & BASE=http://127.0.0.1:4013 node test/qa/work_parts.mjs
// SHOTS=<folder> saves pictures: light, dark and phone.
import assert from "node:assert/strict"
import { launch } from "./browser.mjs"

const base = process.env.BASE || "http://127.0.0.1:4013"
const browser = await launch()
const page = await browser.newPage()
const boxes = (selector) => page.$$eval(selector, (all) => all.map((el) => {
  const { x, y, width, height, right, bottom } = el.getBoundingClientRect()
  return { x, y, width, height, right, bottom }
}))
const until = (fn, ...args) => page.waitForFunction(fn, { timeout: 3000 }, ...args)
const focused = () => page.evaluate(() => document.activeElement.closest(".lui-gantt-row")?.id)
const isOpen = (id) => until((id) => document.querySelector(".lui-gantt-row[data-open]")?.id === id, id)
const open = async (width, query = "") => {
  await page.setViewport({ width, height: 900 })
  await page.goto(`${base}/work_parts${query}`)
  await page.waitForSelector(".phx-connected")
  await until(() => document.querySelectorAll("#board .lui-gantt-axis [data-now]").length === 1)
}
const shot = async (name) => process.env.SHOTS && page.screenshot({ path: `${process.env.SHOTS}/${name}.png`, fullPage: true })
const fits = async (what) =>
  assert.equal(await page.evaluate(() => document.documentElement.scrollWidth - innerWidth), 0, `${what}: no scrolling sideways`)

try {
  await open(1440)
  await shot("light")
  await fits("1440")

  // Seven equal readings, and a bar beside its words.
  const readings = await boxes("#readings .lui-dt-stat")
  assert.equal(readings.length, 7)
  assert.ok(Math.max(...readings.map((r) => r.width)) - Math.min(...readings.map((r) => r.width)) < 1)
  const [words] = await boxes("#readings .lui-dt-stat:has(.lui-dt-stat-bar) .lui-dt-stat-sub")
  const [bar] = await boxes("#readings .lui-dt-stat-bar")
  assert.ok(bar.x >= words.right && bar.right < readings[6].right && bar.width > 40, JSON.stringify({ words, bar }))

  // The rows reach the edge, and the axis is as wide as what is below it.
  const [axis] = await boxes("#board .lui-gantt-axis > div")
  const [track] = await boxes("#n3 .lui-gantt-track")
  assert.ok(Math.abs(axis.right - track.right) <= 1 && Math.abs(axis.x - track.x) <= 1)

  // Only one row is open. What opens it is its name, also from the keyboard, and it keeps the focus.
  await isOpen("n1")
  await page.focus("#n5 .lui-gantt-title button")
  await page.keyboard.press("Enter")
  await isOpen("n5")
  assert.equal(await focused(), "n5")
  assert.equal((await page.$$(".lui-gantt-row[data-open]")).length, 1)

  // The button in a row does what it says, and not what the name under it does.
  await page.click("#n3 .lui-gantt-actions .lui-btn")
  await until(() => !document.querySelector("#n3"))

  // Settled: the next question opens, and has the focus.
  await isOpen("n1")
  assert.equal(await focused(), "n1")
  await page.focus("#n1 .lui-gantt-actions .lui-btn")
  await page.keyboard.press("Enter")
  await isOpen("n2")
  assert.equal(await focused(), "n2")

  // A group folds, and a reading filters until it is pressed again.
  await page.click("#group-Done button")
  await page.waitForSelector("#d1")
  await page.click("#readings .lui-dt-stat:nth-child(3)")
  await until(() => !document.querySelector("#w1"))
  assert.equal(await page.$eval("#readings .lui-dt-stat:nth-child(3)", (el) => el.getAttribute("aria-pressed")), "true")
  await page.click("#readings .lui-dt-stat:nth-child(3)")
  await page.waitForSelector("#w1")

  // Back to a run that is not on screen.
  assert.equal(await page.$eval("#n6 .lui-gantt-ago", (el) => el.hidden), false)
  await page.click("#n6 .lui-gantt-ago")
  await until(() => document.querySelector("#n6 .lui-gantt-ago").hidden)
  const [run] = await boxes("#n6 .lui-gantt-bar")
  const [time] = await boxes("#n6 .lui-gantt-track")
  assert.ok(run.right > time.x && run.x < time.right)

  // The now line is not in the color of what waits for somebody.
  const [line, waits] = await page.evaluate(() => [
    getComputedStyle(document.querySelector("#w1 .lui-gantt-track"), "::after").backgroundColor,
    getComputedStyle(document.querySelector("#strip [data-color=primary] i")).backgroundColor,
  ])
  assert.notEqual(line, waits)

  // The arrow of a row above others is not under the name, which is a link, and turns.
  await open(1440, "?tree=1")
  const arrow = "#tree .lui-gantt-head > .lui-icon-btn-tip button"
  await page.click(arrow)
  await until((arrow) => document.querySelector(arrow).getAttribute("aria-expanded") === "true", arrow)
  assert.ok(!page.url().includes("#tree"), "the arrow is not the link")
  assert.notEqual(await page.$eval(`${arrow} svg`, (el) => getComputedStyle(el).transform), "none")
  await open(390, "?tree=1")
  const [pin] = await boxes("#tree .lui-gantt-pin")
  const [low] = await boxes("#tree .lui-gantt-track")
  assert.ok(pin.y >= low.y && pin.bottom <= low.bottom, "a pin is seen whole")

  // Before anything has run: names over the whole width. The time comes without a new page.
  for (const width of [1440, 390]) {
    await page.setViewport({ width, height: 900 })
    await page.goto(`${base}/work_parts?first=1`)
    await page.waitForSelector("#board[data-timeless]")
    await page.waitForSelector(".phx-connected")
    await shot(`first-${width}`)
    await fits(`${width} first`)
    const [list] = await boxes("#board .lui-gantt-rows")
    for (const head of await boxes("#board .lui-gantt-row > .lui-gantt-head"))
      assert.ok(Math.abs(head.width - list.width) < 1, `${width}: ${head.width} of ${list.width}`)
    assert.equal(await page.$$eval("#board .lui-gantt-track", (all) => all.filter((el) => el.offsetWidth).length), 0)
    await page.click("#board .lui-gantt-bar-top .lui-btn:nth-of-type(2)")
    await until(() => document.querySelectorAll("#board .lui-gantt-axis [data-now]").length === 1)
    const hours = await page.$eval("#board", (el) => parseFloat(el.style.getPropertyValue("--s")) / 3600)
    assert.ok(Math.abs(hours - 24.96) < 0.1, `${width}: opens on ${hours} hours`)
  }

  for (const query of ["", "?long=1", "?none=1", "?loading=1"]) {
    await open(390, query)
    if (!query) await shot("phone")
    await fits(`390 ${query}`)
  }
  await open(390)
  assert.equal(await page.$eval("#board .lui-gantt-ranges", (el) => getComputedStyle(el).display), "none")
  await page.select("#board .lui-gantt-range", "168")
  await until(() => Math.abs(parseFloat(document.querySelector("#board").style.getPropertyValue("--s")) / 3600 - 174.72) < 1)
  for (const { height } of await boxes("#board .lui-gantt-row .lui-btn, #board .lui-gantt-heading > button, #board .lui-gantt-range"))
    assert.ok(height >= 44, `${height} is too low for a finger`)

  await open(1440, "?dark=1")
  await shot("dark")
  console.log("work parts: ok")
} finally {
  await browser.close()
}
