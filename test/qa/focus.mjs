// The focus goes back to the button that opened a dialog, also when a field in it has `autofocus`.
// node test/qa/focus.mjs
// BASE=http://127.0.0.1:4013 CHROME_PATH=/usr/bin/chromium (server: see server.exs)
import puppeteer from "puppeteer-core"

const BASE = process.env.BASE || "http://127.0.0.1:4013"
const browser = await puppeteer.launch({
  executablePath: process.env.CHROME_PATH || "/usr/bin/chromium",
  headless: true,
  args: ["--no-sandbox"],
})
let failed = 0
try {
  const page = await browser.newPage()
  page.setDefaultTimeout(5000)
  const focused = () => page.evaluate(() => document.activeElement.id || document.activeElement.tagName)
  // Focus moves a frame or an answer later. What counts is where it stays.
  const rest = async (wanted) => {
    for (let i = 0; i < 30 && (await focused()) !== wanted; i++) await new Promise((r) => setTimeout(r, 50))
    await new Promise((r) => setTimeout(r, 250))
    return focused()
  }
  const check = (name, got, wanted) => {
    if (got !== wanted) failed++
    console.log(got === wanted ? `ok   ${name}` : `FAIL ${name}: the focus is on ${got}, not on ${wanted}`)
  }
  const load = async () => {
    await page.goto(`${BASE}/focus`)
    await page.waitForSelector(".phx-connected")
    await page.waitForNetworkIdle({ idleTime: 200 })
  }
  for (const kind of ["modal", "alert", "sheet", "beside", "command"])
    for (const id of [kind, `server-${kind}`]) {
      await load()
      const opener = `open-${id}`
      await page.focus(`#${opener}`)
      // The buttons around it must hear nothing of the focus coming back too early.
      await page.evaluate((id) => {
        window.heard = 0
        document.getElementById(id).addEventListener("focus", () => window.heard++)
      }, opener)
      await page.keyboard.press("Enter")
      const at = await rest(`${id}-field`)
      // An alert starts on Cancel, a command on the first thing in it.
      if (["alert", "command"].includes(kind)) check(`${id}: opens`, at, "BUTTON")
      else check(`${id}: opens on its field`, at, `${id}-field`)
      check(`${id}: the opener keeps still`, await page.evaluate(() => String(window.heard)), "0")
      await page.keyboard.press("Escape")
      check(`${id}: closes to its opener`, await rest(opener), opener)
    }
  await load()
  await page.focus("#menu button")
  await page.keyboard.press("Enter")
  await new Promise((r) => setTimeout(r, 400))
  await page.keyboard.press("Enter")
  check("from a menu: opens on its field", await rest("modal-field"), "modal-field")
  await page.keyboard.press("Escape")
  const button = await page.$eval("#menu button", (el) => el.id || el.tagName)
  check("from a menu: closes to the button of the menu", await rest(button), button)
} finally {
  await browser.close()
}
console.log(`${failed} failed`)
process.exit(failed ? 1 : 0)
