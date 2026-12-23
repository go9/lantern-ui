// Q7, Q8 and the axe half of G4 on one component's demo page, at 390 px, in light and dark.
// Every preview is measured closed and with each of its popovers opened. Page chrome is not.
// usage: node rubric/shots.mjs <demo URL> <slug> <folder for screenshots>
import { mkdirSync, readFileSync } from "node:fs"
import { createRequire } from "node:module"
import puppeteer from "puppeteer-core"

const [base, slug, out] = process.argv.slice(2)
const axe = readFileSync(createRequire(import.meta.url).resolve("axe-core/axe.min.js"), "utf8")
const executablePath = process.env.CHROME_PATH || "/usr/bin/google-chrome"
const DIALOG = '[phx-hook="LanternModal"],[phx-hook="LanternSheet"],[phx-hook="LanternCommand"]'
const TRIGGER = '[aria-haspopup],[aria-expanded="false"],[data-part="trigger"]'
const MAX_TRIGGERS = 4 // shortcut: triggers and dialogs opened per preview, raise when one has more
const sleep = (ms) => new Promise((resolve) => setTimeout(resolve, ms))
mkdirSync(out, { recursive: true })

// The previews of the component: `.stage` on its own page, `.docs-demo` in its part of an older,
// shared page. Runs in the browser, so it cannot use anything from this file.
const findPreviews = (slug) => {
  const own = [...document.querySelectorAll("article.component .stage")]
  return own.length ? own : [...document.querySelectorAll(`section[id="${slug}"] .docs-demo`)]
}

// Measures the marked preview and every overlay that opened since `closed` ran.
const measure = async (closed) => {
  const all = (selector) => [...document.querySelectorAll(selector)]
  const visible = (el) =>
    el.checkVisibility({ visibilityProperty: true, opacityProperty: true }) && el.getBoundingClientRect().width > 1
  const overlays = all("[role=listbox],[role=dialog],[role=alertdialog],[role=menu],[role=grid],[role=tooltip],[popover]").filter(visible)
  if (closed) {
    all("[data-was-open]").forEach((el) => el.removeAttribute("data-was-open"))
    overlays.forEach((el) => el.setAttribute("data-was-open", ""))
  }
  const preview = document.querySelector("[data-preview]")
  const opened = overlays.filter((el) => !el.hasAttribute("data-was-open"))
  const roots = [preview, ...opened.filter((el) => !preview.contains(el))]
  all("[data-measured]").forEach((el) => el.removeAttribute("data-measured"))
  roots.forEach((el) => el.setAttribute("data-measured", ""))

  const scrolls = (el) => {
    for (let n = el.parentElement; n && !n.hasAttribute("data-measured"); n = n.parentElement)
      if (/auto|scroll/.test(getComputedStyle(n).overflowX)) return true
    return false
  }
  const past = roots
    .flatMap((root) => [root, ...root.querySelectorAll("*")])
    .filter((el) => {
      const { left, right, height } = el.getBoundingClientRect()
      return visible(el) && height > 1 && (right > innerWidth + 1 || left < -1) && !scrolls(el)
    })
    .filter((el, _, found) => !found.includes(el.parentElement)) // the outermost is enough
    .map((el) => {
      const { left, right } = el.getBoundingClientRect()
      return `${el.tagName.toLowerCase()}.${el.classList[0]} ${Math.round(left)}..${Math.round(right)}`
    })

  const { violations } = await window.axe.run("[data-measured]", { runOnly: ["color-contrast"] })
  const contrast = violations
    .flatMap((violation) => violation.nodes)
    .filter((node) => !/\.docs-/.test(node.target.join(" "))) // the demo's own helper text
    .map((node) => `${node.target.join(" ").replace(/:nth-child\(\d+\)/g, "").slice(-50)} ${node.any[0]?.data?.contrastRatio}`)
  return { opened: opened.length, past, contrast }
}

const seriousFindings = async () => {
  const { violations } = await window.axe.run(document, { resultTypes: ["violations"] })
  return violations
    .filter(({ id, impact }) => id !== "color-contrast" && /critical|serious/.test(impact))
    .flatMap(({ id, nodes }) => nodes.map((node) => `${id} ${node.target.join(" ").slice(-60)}`))
}

// Its own browser for each scheme: only the front window has focus.
async function walk(scheme) {
  const found = { url: "", previews: 0, states: 0, past: [], contrast: [], axe: [] }
  const browser = await puppeteer.launch({ executablePath, headless: true, args: ["--no-sandbox"] })
  try {
    const page = await browser.newPage()
    await page.setBypassCSP(true)
    await page.emulateMediaFeatures([
      { name: "prefers-color-scheme", value: scheme },
      { name: "prefers-reduced-motion", value: "reduce" },
    ])
    await page.setViewport({ width: 390, height: 844 })
    const response = await page.goto(`${base}/components/${slug}`, { waitUntil: "networkidle2", timeout: 30000 })
    if (!response.ok()) throw new Error(`${base}/components/${slug} answers ${response.status()}`)
    await sleep(600)
    await page.evaluate(axe)
    found.url = page.url()
    found.axe = await page.evaluate(seriousFindings)
    const previews = await (await page.evaluateHandle(findPreviews, slug)).getProperties()

    for (const handle of previews.values()) {
      const preview = handle.asElement()
      const name = `${slug}-${scheme}-${++found.previews}`
      await page.evaluate((el) => {
        document.querySelector("[data-preview]")?.removeAttribute("data-preview")
        el.setAttribute("data-preview", "")
        el.scrollIntoView({ block: "center" })
      }, preview)

      const record = async (state, { past, contrast }) => {
        await page.screenshot({ path: `${out}/${name}-${state}.png` })
        found.states++
        found.past.push(...past.map((text) => `${scheme} preview ${found.previews} ${state}: ${text}`))
        found.contrast.push(...contrast.map((text) => `${scheme} ${text}`))
      }
      await record("closed", await page.evaluate(measure, true))

      const openers = [...(await preview.$$(TRIGGER)), ...(await preview.$$(DIALOG))].slice(0, MAX_TRIGGERS)
      for (const [index, opener] of openers.entries()) {
        const isDialog = await opener.evaluate((el, dialog) => el.matches(dialog), DIALOG)
        const send = async (event) => {
          if (isDialog) await opener.evaluate((el, name) => el.dispatchEvent(new CustomEvent(name)), `lantern:dialog:${event}`)
          else {
            // Centred, so that a sticky page header cannot take the click.
            await opener.evaluate((el) => el.scrollIntoView({ block: "center" }))
            await opener.click()
          }
          await sleep(350)
        }
        try {
          await send("open")
        } catch {
          continue // hidden, for instance inside a closed panel
        }
        const result = await page.evaluate(measure, false)
        if (result.opened) await record(`open-${index + 1}`, result)
        await page.keyboard.press("Escape")
        await sleep(250)
        if ((await page.evaluate(measure, false)).opened) await send("close").catch(() => {})
      }
    }
  } finally {
    await browser.close()
  }
  return found
}

const [light, dark] = await Promise.all(["light", "dark"].map(walk))
const both = (key) => [...new Set([...light[key], ...dark[key]])]
const list = (items) => items.map((item) => `\n    ${item}`).join("")
const verdict = (items, yes = "yes") => (light.previews && !items.length ? yes : "no")
const [past, contrast, serious] = [both("past"), both("contrast"), both("axe")]

console.log(`Q6 page ${light.url}: ${light.previews} previews`)
console.log(`G4 axe findings on the page, critical or serious, without contrast: ${serious.length} -> ${verdict(serious)}${list(serious)}`)
console.log(`Q7 elements past the 390 px edges in ${light.states + dark.states} states: ${past.length} -> ${verdict(past, "yes, if nothing is cut off in the screenshots")}${list(past)}`)
console.log(`Q8 contrast violations: ${contrast.length} -> ${verdict(contrast)}${list(contrast)}`)
