// Every page of the demo on a phone: 390 px wide, with touch. Says what is wider than the screen,
// what is cut off, which control a finger cannot reach, and which opener does nothing on a tap.
// usage: node rubric/phone_all.mjs <demo URL> [end of a path], with BROWSER=webkit|firefox for another engine
import { engine } from "../test/qa/browser.mjs"
import { everyPage } from "./pages.mjs"

const WIDTH = 390
const OPENER = ":is(main, body:not(:has(main))) :is([aria-haspopup], [aria-expanded='false']:not([role=treeitem]), summary, [data-part='trigger'] > button):not(:disabled, [aria-disabled='true'])"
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
  // The time line of a gantt moves under the finger, which is its way to scroll.
  const scrolls = (el) => el.closest("[phx-hook=LanternGantt]") || [...up(el)].some((n) => /auto|scroll/.test(getComputedStyle(n).overflowX) && n.scrollWidth > n.clientWidth)
  const hiddenOnPurpose = (el) => [el, ...up(el)].some((n) => ((n.offsetWidth <= 1 || n.offsetHeight <= 1) && getComputedStyle(n).overflow !== "visible") || /inset\((50|100)%/.test(getComputedStyle(n).clipPath))

  window.seen = closed ? new WeakSet() : window.seen
  const all = [...document.body.querySelectorAll("*")].filter((el) => shows(el) && !window.seen.has(el))
  const found = []

  const wide = document.documentElement.scrollWidth - width
  if (wide > 0) found.push(`page ${wide}px too wide`)

  // All of it outside a box that cuts: nobody sees it.
  const gone = (el) => {
    const { left, right } = el.getBoundingClientRect()
    return [...up(el)].some((n) => {
      const box = n.getBoundingClientRect()
      return /hidden|clip/.test(getComputedStyle(n).overflowX) && (right <= box.left || left >= box.right)
    })
  }
  // A skip link comes into the window with the focus.
  const comes = (el) => {
    if (!el.matches("a[href^='#']")) return false
    el.focus({ preventScroll: true })
    const { left } = el.getBoundingClientRect()
    el.blur()
    return left >= 0
  }
  const past = all.filter((el) => {
    const { left, right, height, width: w } = el.getBoundingClientRect()
    return w > 1 && height > 1 && (right > width + 1 || left < -1) && !scrolls(el) && !hiddenOnPurpose(el) && !gone(el) && !comes(el)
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
    if (scrolls(el)) continue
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
  // A field hidden in a label is tapped on the label.
  const controls = all
    .filter((el) => el.matches(CONTROL) && !el.matches(":disabled, [aria-disabled=true]") && !el.closest("[aria-hidden=true]"))
    .map((el) => [el, hiddenOnPurpose(el) || getComputedStyle(el).opacity === "0" ? (el.closest("label") ?? el.labels?.[0]) : el])
    .filter(([, target]) => target && !hiddenOnPurpose(target))
  // Any part of it will do: a card behind another one shows only its edge.
  const there = new Map()
  const points = [0.5, 0.2, 0.8, 0.02, 0.98]
  const reached = ([el, target]) => {
    const rect = [...target.getClientRects()].find((r) => r.width && r.height)
    return rect && points.some((fy) => points.some((fx) => {
      const at = document.elementFromPoint(rect.x + rect.width * fx, rect.y + rect.height * fy)
      if (at) there.set(el, there.get(el) ?? at)
      const label = at?.closest("label")
      return at && (target.contains(at) || (label && (label.contains(el) || label.control === el)) || (at.contains(target) && at.matches("a, button")))
    }))
  }
  // First without scrolling, which moves the page away under an open panel. Then with it, to three
  // places: a column that sticks covers the middle of a wide one until people scroll on.
  for (const control of controls.filter((control) => !reached(control))) {
    const [el, target] = control
    const seen = ["center", "end", "start"].some((inline) => {
      target.scrollIntoView({ block: "center", inline, behavior: "instant" })
      return reached(control)
    })
    const hit = there.get(el)
    // What lies behind an open dialog is not for now.
    const behind = hit && !hit.contains(target) && hit.closest("[role=dialog], [class*=backdrop]") && !el.closest("[role=dialog]")
    if (!seen && !behind && !comes(el)) found.push(`no tap reaches ${name(el)}: ${hit ? name(hit) : "nothing"} is there`)
  }
  for (const [el, target] of controls)
    if ([target, ...up(target)].some((n) => getComputedStyle(n).opacity < 0.1)) found.push(`invisible: ${name(el)}`)
  scrollTo({ left: x, top: y, behavior: "instant" })
  if (closed) for (const el of document.body.querySelectorAll("*")) if (shows(el)) window.seen.add(el)
  return found
}

// Until what glides or fades has arrived.
const calm = (page) =>
  page.evaluate(() =>
    Promise.race([
      Promise.allSettled(document.getAnimations().filter((a) => a.effect.getComputedTiming().endTime < 5000).map((a) => a.finished)),
      new Promise((resolve) => setTimeout(resolve, 3000)),
    ]).then(() => {}))

// Until an example that plays by itself is done: it moves the page away under the finger. A page that
// never stands still, such as one with a clock, is checked after 20 seconds.
const played = (page) =>
  page.evaluate(() =>
    new Promise((resolve) => {
      let quiet = setTimeout(resolve, 1500)
      new MutationObserver(() => (clearTimeout(quiet), (quiet = setTimeout(resolve, 1500))))
        .observe(document.body, { subtree: true, childList: true, characterData: true })
      setTimeout(resolve, 20000)
    }))

// Twice, because some examples play by themselves: what is wrong stays wrong.
const check = async (page, closed) => {
  await calm(page)
  const first = await page.evaluate(look, { width: WIDTH, closed })
  if (!first.length) return first
  await sleep(1000)
  const again = await page.evaluate(look, { width: WIDTH, closed })
  return first.filter((text) => again.includes(text))
}

const findings = []
let taps = 0
const viewport = { width: WIDTH, height: 844, hasTouch: true, isMobile: engine !== "firefox" } // Playwright has no phone in Firefox
// `livecode` is another package; its coloured code moves with the field over it.
const paths = await everyPage(/^(?!\/livecode)/, ["light"], viewport, async (page, path) => {
  const note = (state, found) => found.forEach((text) => findings.push(`${path}${state}: ${text}`))
  await played(page)
  note("", await check(page, true))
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
    const same = await opener.evaluate((el) => el.isConnected && el.checkVisibility({ visibilityProperty: true }) && el.role !== "combobox" && el.ariaExpanded !== null && el.ariaExpanded === window.opened[0])
    if (same) note(` "${at.name}"`, ["a tap opens nothing"])
    note(` open "${at.name}"`, await check(page, false))
    await page.keyboard.press("Escape")
    await sleep(150)
  }
})

const unique = [...new Set(findings)].sort()
for (const finding of unique) console.log(finding)
console.log(`${engine}: ${paths.length} pages, ${taps} taps, ${unique.length} findings`)
process.exitCode = unique.length ? 1 : 0
