// What only a browser can say about the parts of a table page: sizes, what is cut off, and focus.
// PORT=4013 MIX_ENV=test mix run --no-halt test/qa/server.exs & BASE=http://127.0.0.1:4013 node test/qa/table_parts.mjs
import assert from "node:assert/strict"
import { launch } from "./browser.mjs"

const base = process.env.BASE || "http://127.0.0.1:4013"
const browser = await launch()
const page = await browser.newPage()
const box = (selector) => page.$$eval(selector, (all) => all.map((el) => {
  const { x, width, height } = el.getBoundingClientRect()
  return { x, width, height }
}))
const style = (selector, name) => page.$eval(selector, (el, key) => getComputedStyle(el)[key], name)
const open = async (query = "") => {
  await page.goto(`${base}/table_parts${query}`)
  await page.waitForSelector(".phx-connected")
}
const clear = "rgba(0, 0, 0, 0)"

try {
  await page.setViewport({ width: 1440, height: 900 })
  await open()

  // The first row has no menu and no checkbox. The others are as high, but for the line below the last.
  const heights = (await box("#parts .lui-tbody > tr")).map(({ height }) => height)
  assert.ok(Math.max(...heights) - Math.min(...heights) <= 1, `rows are ${heights} high`)

  const [title, note] = await box("#parts .lui-tbody > tr:first-child > .lui-td-truncate")
  assert.ok(Math.abs(title.width - note.width) < title.width / 5, `two long columns: ${title.width} and ${note.width}`)

  // One press applies a filter, and the last chip hands the focus on.
  await page.click("#parts-filters button")
  await page.waitForSelector("#parts-filters-state", { visible: true })
  assert.ok((await box("#foot"))[0].height > 0, "the foot shows under the list of filters")
  await page.click("#parts-filters-state")
  await page.waitForSelector("#parts-filters-state-open", { visible: true })
  assert.equal((await box("#foot"))[0].height, 0, "and not under the values of one")
  await page.click("#parts-filters-state-open")
  await page.waitForSelector("#parts .lui-dt-chip")
  const [row] = await box("#parts .lui-dt-chromerow")
  const [chips] = await box("#parts .lui-dt-chips")
  assert.equal(Math.round(chips.width), Math.round(row.width), "chips have a line of their own")
  await page.focus("#parts .lui-dt-chip")
  await page.keyboard.press("Enter")
  await page.waitForFunction(() => !document.querySelector("#parts .lui-dt-chip"))
  await page.waitForFunction(() => document.activeElement.closest("#parts-filters"), { timeout: 2000 })

  assert.equal(await style("#quiet", "borderTopColor"), clear)
  assert.notEqual(await style("#quiet", "backgroundColor"), await style("#soft", "backgroundColor"))
  assert.notEqual(await style("#grey", "color"), await style("#green", "color"))
  await open("?view=board")
  assert.equal(await style("#parts .lui-board-column", "backgroundColor"), clear)
  assert.equal(await style("#parts .lui-board-column", "borderTopWidth"), "0px")

  await page.setViewport({ width: 390, height: 844, isMobile: true, hasTouch: true })
  await open()
  assert.equal(await style("#parts .lui-td-check", "display"), "none")
  assert.equal(await style("#parts .lui-dt-columns", "display"), "none")
  assert.ok(await page.$eval("body", (el) => el.scrollWidth <= innerWidth), "nothing is wider than the phone")

  const bars = (await box("#loading .lui-dt-places .lui-skeleton")).map(({ width }) => width)
  assert.equal(bars.length, 6)
  assert.ok(Math.min(...bars) > 24, `the bars of rows that load are ${bars} wide`)

  // The arrow is inside what clips it, and 22px above and below its middle a tap is still its own.
  const arrow = await page.$eval('#parts [data-row="3"] [data-part=tree-toggle]', (el) => {
    const icon = el.querySelector("svg, .lui-icon").getBoundingClientRect()
    const { left, width, top, height } = el.getBoundingClientRect()
    const mine = (y) => el.contains(document.elementFromPoint(left + width / 2, top + height / 2 + y))
    return { icon: icon.left - el.closest(".lui-table-wrap").getBoundingClientRect().left, box: left - el.closest(".lui-tree-cell").getBoundingClientRect().left, taps: mine(-21) && mine(21) }
  })
  assert.ok(arrow.icon >= 0 && arrow.box >= 0, `the arrow starts at ${arrow.box}`)
  assert.ok(arrow.taps, "the arrow takes the taps around it")

  for (const { width, height } of await box("#parts > .lui-dt-chromerow :is(.lui-btn, .lui-tab, .lui-dt-search), #parts > .lui-dt-pagination :is(.lui-pg, .lui-btn)"))
    if (width) assert.ok(width >= 44 && height >= 44, `a control is ${width} by ${height}`)
  console.log("Rows, columns, picker, focus, board, quiet parts and the phone passed")
} finally {
  await browser.close()
}
