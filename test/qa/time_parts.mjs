// What only a browser can say about the parts that draw time.
// PORT=4013 MIX_ENV=test mix run --no-halt test/qa/server.exs & BASE=http://127.0.0.1:4013 node test/qa/time_parts.mjs
// SHOTS=<folder> saves pictures: light, dark, ember and phone.
import assert from "node:assert/strict"
import { launch } from "./browser.mjs"

const base = process.env.BASE || "http://127.0.0.1:4013"
const browser = await launch()
const page = await browser.newPage()
const box = (selector) => page.$eval(selector, (el) => {
  const { x, y, width, height, right, bottom } = el.getBoundingClientRect()
  return { x, y, width, height, right, bottom }
})
const style = (selector, name) => page.$eval(selector, (el, key) => getComputedStyle(el)[key], name)
const part = () => page.$eval("#part", (el) => el.textContent)
const until = (fn, ...args) => page.waitForFunction(fn, { timeout: 3000 }, ...args)
const open = async (width, query = "") => {
  await page.setViewport({ width, height: 900 })
  await page.goto(`${base}/time_parts${query}`)
  await page.waitForSelector(".phx-connected")
  await until(() => document.querySelectorAll("#strip [data-part=axis] > span").length > 1)
}
const drag = async (from, to) => {
  const run = await box("#strip [data-part=run]")
  const y = run.y + run.height / 2
  await page.mouse.move(run.x + run.width * from, y)
  await page.mouse.down()
  await page.mouse.move(run.x + run.width * ((from + to) / 2), y)
  await page.mouse.move(run.x + run.width * to, y)
}
const shot = async (name) => process.env.SHOTS && page.screenshot({ path: `${process.env.SHOTS}/${name}.png`, fullPage: true })

try {
  await open(1440)
  await shot("light")

  // A drag draws a frame at once, the server's own takes its place, and the drag presses no step.
  await drag(0.7, 0.3)
  const drawn = await box("#strip [data-part=drag]")
  await page.mouse.up()
  await until(() => document.querySelector("#part").textContent !== "nil")
  await until(() => document.querySelector("#strip [data-part=drag]").hidden)
  const chosen = await box("#strip .lui-time-strip-range:not([data-part])")
  assert.ok(Math.abs(chosen.x - drawn.x) < 2 && Math.abs(chosen.width - drawn.width) < 2, `the same part: ${JSON.stringify([drawn, chosen])}`)
  const run = await box("#strip [data-part=run]")
  assert.ok(Math.abs(chosen.width / run.width - 0.4) < 0.01)
  await new Promise((done) => setTimeout(done, 200))
  assert.equal((await page.$$("#strip [aria-pressed=true]")).length, 0, "the drag pressed no step")

  // A patch of something else leaves it.
  await page.click("#tick")
  await until(() => document.querySelector("#tick").textContent.trim() === "1")
  assert.ok(await page.$("#strip .lui-time-strip-range:not([data-part])"))
  assert.ok((await page.$$("#strip [data-part=axis] > span")).length > 1, "the clock is still there")

  // A drag that ends below the strip, and then Enter on a step: the first press counts.
  const strip = await box("#strip [data-part=run]")
  await drag(0.2, 0.5)
  await page.mouse.move(strip.x + strip.width / 2, strip.bottom + 300)
  await page.mouse.up()
  await until(() => document.querySelector("#strip [data-part=drag]").hidden)
  await page.focus("#strip li:nth-child(2) button")
  await page.keyboard.press("Enter")
  await page.waitForSelector("#strip li:nth-child(2) [aria-pressed=true]")

  // Escape lets go of a drag.
  const before = await part()
  await drag(0.1, 0.2)
  await page.keyboard.press("Escape")
  assert.equal(await page.$eval("#strip [data-part=drag]", (el) => el.hidden), true)
  await page.mouse.up()
  await new Promise((done) => setTimeout(done, 200))
  assert.equal(await part(), before)

  // The steps answer the keyboard: Enter chooses one, and once more the whole.
  await page.focus("#strip li:nth-child(3) button")
  await page.keyboard.press("Enter")
  await page.waitForSelector("#strip li:nth-child(3) [aria-pressed=true]")
  await page.keyboard.press("Enter")
  await until(() => document.querySelector("#part").textContent === "nil")

  // Words only where they fit, and never outside their step.
  assert.equal(await style("#strip li:nth-child(4) [aria-hidden]", "display"), "none", "20 seconds are too narrow for a name")
  assert.notEqual(await style("#strip li:nth-child(3) small", "display"), "none")

  // The bars of the log start and end on one axis.
  for (const log of ["#log", "#words"]) {
    const bars = await page.$$eval(`${log} .lui-log-line-bar`, (all) => all.map((el) => [el.getBoundingClientRect().x, el.getBoundingClientRect().width]))
    assert.ok(bars.length > 1)
    assert.equal(new Set(bars.map(String)).size, 1, `one axis in ${log}: ${JSON.stringify(bars)}`)
    assert.ok(bars[0][1] > 100)
    assert.ok(await page.$eval(log, (el) => el.scrollWidth <= el.clientWidth), `${log} does not scroll sideways`)
  }

  // Colors: striped and soft reach the meter, and the legend of the chart is in view.
  assert.match(await style(".lui-meter-fill[data-variant=striped]", "backgroundImage"), /gradient/)
  assert.notEqual(await style(".lui-meter-fill[data-variant=soft]", "backgroundColor"), await style(".lui-meter-fill:not([data-variant])", "backgroundColor"))
  assert.equal((await page.$$("#chart .lui-gantt-key li")).length, 4)

  await page.setViewport({ width: 390, height: 900 })
  await open(390)
  await shot("phone")
  assert.equal(await page.evaluate(() => document.documentElement.scrollWidth), 390, "nothing is wider than a phone")
  assert.equal(await style("#log .lui-log-line-bar", "display"), "none")
  assert.equal(await style("#chart .lui-gantt-key", "display"), "none")

  await open(390, "?long=1")
  assert.equal(await page.evaluate(() => document.documentElement.scrollWidth), 390, "a long word in the legend breaks")

  for (const [name, query] of [["dark", "?dark=1"], ["ember", "?theme=ember"], ["ember-dark", "?theme=ember&dark=1"]]) {
    await open(1440, query)
    await shot(name)
  }
  console.log("time_parts ok")
} finally {
  await browser.close()
}
