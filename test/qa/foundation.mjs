// Shared hook behaviour in a real browser: node test/qa/foundation.mjs [name filter]
// BASE=http://127.0.0.1:4013 CHROME_PATH=/usr/bin/chromium (server: see server.exs)
import assert from "node:assert/strict"
import puppeteer from "puppeteer-core"

const BASE = process.env.BASE || "http://127.0.0.1:4013"
await fetch(`${BASE}/foundation`) // stop here when no server is running
const browser = await puppeteer.launch({
  executablePath: process.env.CHROME_PATH || "/usr/bin/chromium",
  headless: true,
  args: ["--no-sandbox"],
})
const checks = []
const check = (name, run, options = {}) => checks.push({ name, run, options })

async function open(page, path = "/foundation") {
  await page.goto(`${BASE}${path}`)
  await page.waitForSelector(".phx-connected")
  await page.waitForFunction(() => !document.querySelector("[data-loading]"))
  await new Promise((resolve) => setTimeout(resolve, 200))
}
const settle = () => new Promise((resolve) => setTimeout(resolve, 250))
const text = (page, selector) => page.$eval(selector, (el) => el.textContent.trim())

const pick = async (page, id, value) => {
  await page.click(`#${id}`)
  await settle()
  await page.click(`#${id}-select [data-part="item"][data-value="${value}"]`)
  await settle()
}
const formData = (page, id) =>
  page.$eval(`#${id}`, (form) => [...new FormData(form)].map(([k, v]) => `${k}=${v}`))

check("select: a first pick survives and is submitted without phx-change", async (page) => {
  await pick(page, "one", "archived")
  assert.equal(await text(page, "#one"), "Archived")
  await pick(page, "many", "active")
  await page.click('#many-select [data-part="item"][data-value="archived"]')
  await settle()
  assert.deepEqual(await formData(page, "live-form"), ["one=archived", "many[]=active", "many[]=archived"])
  await page.keyboard.press("Escape")
  await settle()
  await page.click('#live-form button[type="submit"]')
  await settle()
  assert.equal(await text(page, "#submitted"), '%{"many" => ["active", "archived"], "one" => "archived"}')
})

check("select: a first pick by keyboard survives in a plain form", async (page) => {
  await page.focus("#plain")
  await page.keyboard.press("Enter")
  await settle()
  await page.keyboard.press("ArrowDown")
  await page.keyboard.press("Enter")
  await settle()
  assert.deepEqual(await formData(page, "plain-form"), ["plain=archived"])
})

check("menus: keyboard open reaches the items, Escape returns focus to the button", async (page) => {
  for (const [trigger, root] of [["#dropdown button", "#dropdown"], ["#menu button", "#menu"]]) {
    for (const openWith of ["click", "Enter"]) {
      if (openWith === "click") await page.click(trigger)
      else {
        await page.focus(trigger)
        await page.keyboard.press(openWith)
      }
      await settle()
      assert.equal(await page.$eval(`${root} [data-part="content"]`, (el) => el.contains(document.activeElement)), true)
      await page.keyboard.press("Escape")
      await settle()
      assert.equal(await page.$eval(`${root} [data-part="content"]`, (el) => el.hidden), true)
      assert.equal(await page.$eval(trigger, (el) => el === document.activeElement), true, `${root} opened with ${openWith}`)
    }
  }
})

check("select: a controlled select follows the server", async (page) => {
  await pick(page, "controlled", "archived")
  assert.equal(await text(page, "#controlled"), "Archived")
  await page.click("#refuse")
  await pick(page, "controlled", "active")
  assert.equal(await text(page, "#controlled"), "Archived")
  assert.equal(await page.$eval('#controlled-select [data-part="hidden-select"]', (el) => el.value), "archived")
})

check("dialogs stay inside a phone screen without a host box-sizing reset", async (page) => {
  for (const id of ["modal", "alert", "command", "sheet"]) {
    await page.evaluate((id) => {
      document.getElementById(id).dispatchEvent(new CustomEvent("lantern:dialog:open"))
    }, id)
    await settle()
    const [left, right] = await page.$eval(`#${id} [role$="dialog"]`, (el) => {
      const box = el.getBoundingClientRect()
      return [box.left, box.right]
    })
    assert.ok(left >= 0 && right <= 390, `${id} spans ${left} to ${right}`)
    await page.keyboard.press("Escape")
    await settle()
  }
}, { viewport: { width: 390, height: 844 } })

check("pressed buttons fill a bookmark, not every icon", async (page) => {
  const fill = (id) => page.$eval(`#${id} .lui-icon`, (el) => getComputedStyle(el).fill)
  assert.equal(await fill("panel-toggle"), "none")
  assert.equal(await fill("pressed-other"), "none")
  assert.notEqual(await fill("pressed-bookmark"), "none")
})

let failed = 0
for (const { name, run, options } of checks.filter(({ name }) => name.includes(process.argv[2] || ""))) {
  const page = await browser.newPage()
  const errors = []
  page.on("pageerror", (error) => errors.push(error.message))
  try {
    await page.setViewport({ width: 1280, height: 900, ...options.viewport })
    if (options.media) await page.emulateMediaFeatures(options.media)
    await open(page, options.path)
    await run(page)
    assert.deepEqual(errors, [])
    console.log(`ok - ${name}`)
  } catch (error) {
    failed++
    console.log(`not ok - ${name}\n  ${error.message.split("\n").join("\n  ")}`)
  }
  await page.close()
}
await browser.close()
process.exit(failed ? 1 : 0)
