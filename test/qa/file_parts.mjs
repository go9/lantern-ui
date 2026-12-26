// What only a browser can say about files on their way in a table, and about the parts beside them.
// PORT=4013 MIX_ENV=test mix run --no-halt test/qa/server.exs & BASE=http://127.0.0.1:4013 node test/qa/file_parts.mjs
import assert from "node:assert/strict"
import { launch } from "./browser.mjs"

const base = process.env.BASE || "http://127.0.0.1:4013"
const browser = await launch()
const page = await browser.newPage()
const wait = (test, ...args) => page.waitForFunction(test, { timeout: 8000 }, ...args)
const add = (area, files) => page.evaluate((id, list) => {
  const input = document.querySelector(`${id} input[type=file]`)
  const data = new DataTransfer()
  for (const [name, size] of list) data.items.add(new File([new Uint8Array(size)], name))
  input.files = data.files
  input.dispatchEvent(new Event("input", { bubbles: true }))
  input.dispatchEvent(new Event("change", { bubbles: true }))
}, area, files)

try {
  for (const width of [1440, 390]) {
    await page.setViewport({ width, height: 900 })
    await page.goto(`${base}/file_parts`)
    await page.waitForSelector(".phx-connected")
    const narrow = width === 390

    // Every column starts with its name, and no name is over a box.
    const flow = await page.evaluate(() => [...document.querySelectorAll("#flow .lui-flow-column")].map((name) => {
      const at = name.getBoundingClientRect()
      const boxes = [...document.querySelectorAll("#flow .lui-flow-node")].map((el) => el.getBoundingClientRect())
      return { under: boxes.filter((box) => Math.abs(box.x - at.x) < 1 && box.y >= at.bottom).length, over: boxes.some((box) => box.y < at.bottom) }
    }))
    assert.deepEqual(flow, Array(3).fill({ under: 2, over: false }))

    // Two files on their way: one is stopped, the other arrives and is marked. A patch does not mark it again.
    await add("#drop", [["stop.bin", 900_000], ["arrives.bin", 20_000], ["large.bin", 4_000_000]])
    await wait(() => document.querySelectorAll("#files .lui-tr-upload").length >= 2)
    await wait(() => document.querySelector('#files button[aria-label="Stop stop.bin"]'))
    await page.focus('#files button[aria-label="Stop stop.bin"]')
    await page.keyboard.press("Enter")
    await wait(() => !document.querySelector("#files").textContent.includes("stop.bin"))
    assert.equal(await page.evaluate(() => !!document.activeElement.closest("#drop")), true, "the focus stays at the files")
    const height = (row) => page.$eval(`#files ${row}`, (el) => el.offsetHeight)
    const sending = await height(".lui-tr-upload")
    await wait(() => document.querySelector("#files .lui-tr-arrived"))
    if (!narrow) assert.ok(Math.abs(sending - await height(".lui-tr-arrived")) <= 1, "a row keeps its height when its file arrives")
    await wait(() => document.querySelectorAll("#files .lui-tr-upload").length === 1)

    // In a data_table the name stands below its title, beside the checkboxes.
    await add("#drop-more", [["more.bin", 300_000]])
    await wait(() => document.querySelector("#data .lui-tr-upload"))
    if (!narrow) {
      const cell = await page.$eval("#data tbody:last-of-type .lui-td[data-main]", (el) => el.getBoundingClientRect().x)
      assert.ok(Math.abs((await page.$eval("#data .lui-tr-upload [data-main]", (el) => el.getBoundingClientRect().x)) - cell) < 1, "the name is in its column")
    }
    await wait(() => document.querySelector("#data .lui-tr-arrived"))
    assert.match(await page.$eval("#files .lui-tr-upload", (el) => el.textContent), /large\.bin.*too large/s)
    const started = () => page.evaluate(() => {
      const row = document.querySelector("#files .lui-tr-arrived")
      return Math.max(0, ...[row, ...row.children].flatMap((el) => el.getAnimations()).map((a) => a.currentTime))
    })
    const before = await started()
    await page.evaluate(() => document.querySelector("#tick").click())
    await wait(() => document.querySelector("#tick").textContent.includes("Patch 1"))
    const after = await started()
    assert.ok(after === 0 || after >= before, `the tint goes on: ${before} and ${after}`)

    // The picture of the chosen option has the ring, and the arrows choose.
    const ring = () => page.$$eval("#themes label", (all) => all.map((el) => getComputedStyle(el.lastElementChild).outlineStyle))
    assert.deepEqual(await ring(), ["solid", "none", "none"])
    await page.focus("#themes input[value=light]")
    await page.keyboard.press("ArrowRight")
    await wait(() => document.querySelector("#themes input[value=dark]").checked)
    assert.deepEqual(await ring(), ["none", "solid", "none"])

    // On a phone the titles of a CSV file stay, because nothing else names the values.
    assert.ok(await page.$eval("#csv th", (el) => el.getBoundingClientRect().height > 0))
    const pdf = await page.$eval("#pdf object", (el) => el.getBoundingClientRect().height)
    assert.ok(pdf > 300 && pdf <= 720, `the PDF has the height of a page: ${pdf}`)
    assert.equal(await page.evaluate(() => document.documentElement.scrollWidth), width, "nothing is wider than the page")
    console.log(`file_parts ${narrow ? "390" : "1440"}: ok`)
  }
} finally {
  await browser.close()
}
