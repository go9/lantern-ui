// What only a browser can say about the parts of a page about one thing and of a settings page.
// PORT=4013 MIX_ENV=test mix run --no-halt test/qa/server.exs & BASE=http://127.0.0.1:4013 node test/qa/page_parts.mjs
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
const focused = (id) => page.waitForFunction((name) => document.activeElement.id === name, { timeout: 3000 }, id)
const gone = (selector) => page.waitForSelector(selector, { hidden: true, timeout: 3000 })
const open = async (width) => {
  await page.setViewport({ width, height: 900 })
  await page.goto(`${base}/page_parts`)
  await page.waitForSelector(".phx-connected")
}

try {
  await open(1440)

  // A name to type: the focus goes in, the button unlocks, a refusal keeps what was typed, and a yes gives the focus back.
  await page.click("#open-delete")
  await focused("delete-confirm")
  assert.equal(await page.$eval("#delete [data-part=submit]", (el) => el.disabled), true)
  await page.keyboard.type("Website")
  assert.equal(await page.$eval("#delete [data-part=submit]", (el) => el.disabled), false)
  const [label, field, button] = [await box("#delete .lui-label"), await box("#delete .lui-input-wrap"), await box("#delete [data-part=submit]")]
  assert.ok(label.bottom < field.y, "the label is above the field")
  assert.ok(Math.abs(button.y - field.y) <= 2, `the button is beside the field: ${button.y} and ${field.y}`)
  await page.keyboard.press("Enter")
  await page.waitForSelector("#delete .lui-error")
  await focused("delete-confirm")
  assert.equal(await page.$eval("#delete-confirm", (el) => el.value), "Website")
  await page.keyboard.press("Enter")
  await gone("#delete")
  await focused("open-delete")

  // Escape closes a list in the form first, then the form.
  await page.click("#open-new")
  await page.waitForFunction(() => document.activeElement.name === "name")
  await page.click("#ends")
  await page.waitForSelector("#ends[aria-expanded=true]")
  await page.keyboard.press("Escape")
  await page.waitForSelector("#ends[aria-expanded=false]")
  await focused("ends")
  assert.ok(await page.$("#new-form"), "the form is still there")
  await page.keyboard.press("Escape")
  await gone("#new-form")
  await focused("open-new")

  // The secret takes no room before it is there, takes the focus, and is forgotten.
  assert.equal(await style("#key", "display"), "none")
  await page.click("#open-new")
  await page.waitForSelector("#new-form")
  await page.click("#new-form [data-part=submit]")
  await page.waitForSelector("#key", { visible: true })
  assert.equal(await page.$eval("#key-value", (el) => el.textContent), "sk_live_51H8")
  await page.waitForFunction(() => document.activeElement.closest("#key-copy"), { timeout: 3000 })
  await page.click("#key > button")
  await gone("#key")
  assert.equal(await page.$eval("#key-value", (el) => el.textContent), "")
  await focused("open-new")

  // In a dialog, Escape is only the question's.
  await page.click("#open-around")
  await page.waitForSelector("#inside", { visible: true })
  await page.focus("#inside [data-part=submit]")
  const before = await page.$eval("#n", (el) => el.textContent)
  await page.keyboard.press("Escape")
  await page.waitForFunction((was) => document.querySelector("#n").textContent !== was, {}, before)
  assert.ok((await box("#inside")).width > 0, "the dialog stays open")
  await page.click("#reveal")
  await page.waitForSelector("#inside-key", { visible: true })
  assert.equal(await page.$eval("#inside-key-value", (el) => el.textContent), "sk_live_51H8")
  await page.click("#inside-key > button")
  await gone("#inside-key")
  assert.ok((await box("#inside")).width > 0, "the dialog stays open around a secret that closes")
  await page.keyboard.press("Tab")

  // The window closes around a secret, and it is gone when the window opens again.
  await page.click("#reveal")
  await page.waitForSelector("#inside-key", { visible: true })
  await page.focus("#inside-key-copy button")
  await page.keyboard.press("Escape")
  await gone("#around")
  assert.equal(await page.$eval("#inside-key-value", (el) => el.textContent), "")
  await page.click("#open-around")
  await page.waitForSelector("#inside", { visible: true })
  assert.equal((await box("#inside-key")).height, 0, "the secret does not come back")

  await open(1440)
  // Columns: the names line up, the button has a column of its own.
  const cells = await page.$$eval("#settings .lui-setting-row", (rows) => rows.map((row) => [...row.cells].map((cell) => Math.round(cell.getBoundingClientRect().x))))
  for (const row of cells) assert.deepEqual(row, cells[0])
  assert.ok((await box("#settings .lui-setting-row > td:last-child")).width > 100, "the third column has room")

  // "Saved" is in the row that was changed.
  await page.click("#two")
  await page.waitForSelector("#settings tr:nth-child(3) .lui-setting-status > span", { visible: true })

  // Large steps stand beside each other.
  const steps = await page.$$eval("#steps li", (all) => all.map((el) => el.getBoundingClientRect().y))
  assert.equal(new Set(steps).size, 1)

  // The bars of small steps are as wide as each other, whatever word is under them.
  const bars = await page.$$eval(".lui-steps-bars li", (all) => all.map((el) => el.getBoundingClientRect().width))
  assert.ok(bars.every((width) => width === 16), `bars of ${bars}`)

  // The bar is grey, and the target stands out of it.
  assert.equal(await style("#settings .lui-meter-fill", "backgroundColor"), await style("#settings th", "color"))
  assert.ok((await box("#settings .lui-meter-target")).height > (await box("#settings .lui-meter")).height)

  // The list is wider than its button, and on the screen.
  await page.click("#model")
  await page.waitForSelector("#model[aria-expanded=true]")
  await new Promise((done) => setTimeout(done, 300))
  const list = await box("#model-select [data-part=content]")
  assert.ok(list.width > (await box("#model")).width + 20, `the list is ${list.width} wide`)
  assert.ok(list.x >= 0 && list.right <= 1440, "the list is on the screen")

  await open(360)
  const [label360, value360] = [await box("#settings tr:nth-child(1) > td:first-child"), await box("#settings tr:nth-child(1) > td:nth-child(2)")]
  assert.ok(value360.y < label360.bottom, "a field is beside its name on a small phone")
  await open(390)
  assert.ok((await page.evaluate(() => document.documentElement.scrollWidth)) <= 390, "nothing is wider than a phone")
  // The name at the left and the value at the right, in one line.
  for (const row of [2, 3, 4, 5]) {
    const [name, value] = [await box(`#settings tr:nth-child(${row}) > td:first-child`), await box(`#settings tr:nth-child(${row}) > td:nth-child(2)`)]
    assert.ok(name.right <= value.x + 1 && Math.abs(name.y + name.height / 2 - value.y - value.height / 2) < 3, `row ${row} is one line`)
  }
  // The label of a cell stays whole beside a long text.
  const note = await page.$eval("#kinds [data-label]", (el) => {
    const range = document.createRange()
    range.selectNodeContents(el)
    const text = range.getClientRects()
    return { start: text[0].x - el.getBoundingClientRect().x, left: Math.min(...[...text].map(({ x }) => x)) - el.getBoundingClientRect().x, lines: text.length }
  })
  assert.ok(note.lines > 1 && note.left > 20, `the text starts ${note.left}px after its label`)
  // The fields of a form have the whole width.
  await page.click("#open-new")
  await page.waitForSelector("#new-form")
  assert.ok((await box("#new-form .lui-input-wrap")).width > 300)
  console.log("Forms, question, secret, focus, settings table, steps, meter and list passed")
} finally {
  await browser.close()
}
