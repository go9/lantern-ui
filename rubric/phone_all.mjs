// Every docs page of the demo on a phone: 390 px wide, with touch. Says what is wider than the screen,
// what is cut off, which control a finger cannot reach, and which opener does nothing on a tap.
// usage: node rubric/phone_all.mjs <demo URL> [end of a path], with BROWSER=webkit|firefox for another engine
import { engine } from "../test/qa/browser.mjs"
import { everyPage } from "./pages.mjs"

const WIDTH = 390
const OPENER = "main :is([aria-haspopup], [aria-expanded='false'], summary, [data-part='trigger'] > button):not(:disabled, [aria-disabled='true'])"
const MAX_OPENERS = 12 // shortcut: openers tapped per page, raise when a page has more
const sleep = (ms) => new Promise((resolve) => setTimeout(resolve, ms))

// Runs in the page. With `closed` it remembers what shows, and without it looks only at what is new.
const look = ({ width, closed }) => {
  const CONTROL = "a[href], button, input:not([type=hidden]), select, textarea, summary, [role=button], [role=tab], [role=option], [role^=menuitem], [role=switch], [role=slider]"
  const shows = (el) => el.checkVisibility({ visibilityProperty: true }) && el.getClientRects().length > 0 && !el.closest("[inert]")
  const name = (el) =>
    `${el.tagName.toLowerCase()}${el.id ? `#${el.id}` : `.${[...el.classList].slice(0, 2).join(".")}`} "${(el.ariaLabel ?? el.textContent).trim().replace(/\s+/g, " ").slice(0, 24)}"`
  const up = function* (el) {
    for (let n = el.parentElement; n && n !== document.body; n = n.parentElement) yield n
  }
  const scrolls = (el) => [...up(el)].some((n) => /auto|scroll/.test(getComputedStyle(n).overflowX) && n.scrollWidth > n.clientWidth)
  const hiddenOnPurpose = (el) => [el, ...up(el)].some((n) => n.offsetWidth <= 1 || n.offsetHeight <= 1 || /inset\((50|100)%/.test(getComputedStyle(n).clipPath))

  window.seen = closed ? new WeakSet() : window.seen
  const all = [...document.body.querySelectorAll("*")].filter((el) => shows(el) && !window.seen.has(el))
  const found = []

  const wide = document.documentElement.scrollWidth - width
  if (wide > 0) found.push(`page ${wide}px too wide`)

  const past = all.filter((el) => {
    const { left, right, height, width: w } = el.getBoundingClientRect()
    return w > 1 && height > 1 && (right > width + 1 || left < -1) && !scrolls(el) && !hiddenOnPurpose(el)
  })
  for (const el of past.filter((el) => !past.includes(el.parentElement))) {
    const { left, right } = el.getBoundingClientRect()
    found.push(`past the edge ${Math.round(left)}..${Math.round(right)}: ${name(el)}`)
  }

  // Text that an ancestor cuts, without an ellipsis to say so.
  for (const el of all) {
    const text = [...el.childNodes].filter((n) => n.nodeType === 3 && n.data.trim())
    if (!text.length || hiddenOnPurpose(el)) continue
    const range = document.createRange()
    const right = Math.max(...text.map((n) => (range.selectNodeContents(n), range.getBoundingClientRect().right)))
    for (const box of [el, ...up(el)]) {
      const css = getComputedStyle(box)
      if (/auto|scroll/.test(css.overflowX) || css.textOverflow === "ellipsis" || css.webkitLineClamp !== "none" || css.maskImage !== "none") break
      if (/hidden|clip/.test(css.overflowX) && right > box.getBoundingClientRect().right + 1.5) {
        found.push(`text cut by ${Math.round(right - box.getBoundingClientRect().right)}px: ${name(el)}`)
        break
      }
    }
  }

  const [x, y] = [scrollX, scrollY]
  for (const el of all.filter((el) => el.matches(CONTROL) && !el.matches(":disabled, [aria-disabled=true]") && !el.closest("[aria-hidden=true]"))) {
    // A field hidden in a label is tapped on the label.
    const target = hiddenOnPurpose(el) || getComputedStyle(el).opacity === "0" ? (el.closest("label") ?? el.labels?.[0]) : el
    if (!target || (target === el && hiddenOnPurpose(el))) continue
    target.scrollIntoView({ block: "center", inline: "center", behavior: "instant" })
    const rect = [...target.getClientRects()].find((r) => r.width && r.height)
    if (!rect) continue
    const hit = document.elementFromPoint(rect.x + rect.width / 2, rect.y + rect.height / 2)
    const label = hit?.closest("label")
    if (!hit || !(target.contains(hit) || (label && (label.contains(el) || label.control === el)) || (hit.contains(target) && hit.matches("a, button"))))
      found.push(`no tap reaches ${name(el)}: ${hit ? name(hit) : "nothing"} is there`)
    if ([target, ...up(target)].some((n) => getComputedStyle(n).opacity < 0.1)) found.push(`invisible: ${name(el)}`)
  }
  scrollTo({ left: x, top: y, behavior: "instant" })
  if (closed) for (const el of document.body.querySelectorAll("*")) if (shows(el)) window.seen.add(el)
  return found
}

const findings = []
let taps = 0
const viewport = { width: WIDTH, height: 844, hasTouch: true, isMobile: engine !== "firefox" } // Playwright has no phone in Firefox
const paths = await everyPage(["light"], viewport, async (page, path) => {
  const note = (state, found) => found.forEach((text) => findings.push(`${path}${state}: ${text}`))
  note("", await page.evaluate(look, { width: WIDTH, closed: true }))
  const openers = (await page.$$(OPENER)).slice(0, MAX_OPENERS)
  for (const opener of openers) {
    const at = await opener.evaluate((el) => {
      if (!el.isConnected || !el.checkVisibility({ visibilityProperty: true })) return null
      el.scrollIntoView({ block: "center", inline: "center", behavior: "instant" })
      const { x, y, width, height } = el.getBoundingClientRect()
      window.opened = [el.ariaExpanded, el.parentElement.open]
      const hit = document.elementFromPoint(x + width / 2, y + height / 2)
      return el.contains(hit) ? { x: x + width / 2, y: y + height / 2, name: (el.ariaLabel ?? el.textContent).trim().slice(0, 24) || el.id } : null
    })
    if (!at) continue
    await page.touchscreen.tap(at.x, at.y)
    await sleep(400)
    taps++
    const same = await opener.evaluate((el) => el.isConnected && el.ariaExpanded !== null && el.ariaExpanded === window.opened[0])
    if (same) note(` "${at.name}"`, ["a tap opens nothing"])
    note(` open "${at.name}"`, await page.evaluate(look, { width: WIDTH, closed: false }))
    await page.keyboard.press("Escape")
    await sleep(150)
  }
})

const unique = [...new Set(findings)].sort()
for (const finding of unique) console.log(finding)
console.log(`${engine}: ${paths.length} pages, ${taps} taps, ${unique.length} findings`)
process.exitCode = unique.length ? 1 : 0
