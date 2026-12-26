// The app shell on a phone, split panes and settings pages, measured in a browser.
//   MIX_ENV=test PORT=4013 mix run --no-halt test/qa/server.exs
//   BASE=http://127.0.0.1:4013 CHROME_PATH=/path/to/chrome node test/qa/navigation.mjs [name]
// QA_NAV_SHOTS=dir  also save a screenshot per check
import assert from "node:assert/strict"
import { mkdirSync } from "node:fs"
import puppeteer from "puppeteer-core"

const BASE = process.env.BASE || "http://127.0.0.1:4013"
const SHOTS = process.env.QA_NAV_SHOTS
const only = process.argv[2]
const sleep = (ms) => new Promise((resolve) => setTimeout(resolve, ms))
if (SHOTS) mkdirSync(SHOTS, { recursive: true })

const browser = await puppeteer.launch({
  executablePath: process.env.CHROME_PATH || "/usr/bin/google-chrome",
  args: ["--no-sandbox"],
})
let failed = 0

async function check(name, query, width, run, touch = false) {
  if (only && !name.includes(only)) return
  const context = await browser.createBrowserContext()
  const page = await context.newPage()
  try {
    await page.setViewport({ width, height: 700, hasTouch: touch, isMobile: touch })
    await page.goto(`${BASE}/navigation?case=${query}`)
    await page.waitForSelector(".phx-connected")
    await sleep(200)
    await run(page)
    console.log(`ok    ${name}`)
  } catch (error) {
    failed++
    console.log(`FAIL  ${name}\n      ${error.message.replaceAll("\n", "\n      ")}`)
  }
  if (SHOTS) await page.screenshot({ path: `${SHOTS}/${name.replace(/\W+/g, "-")}.png` })
  await context.close()
}

// What a finger finds in the bar: every control at its centre, the brand's mark, and its name
// whole, cut off after a readable part, or not at all.
const bar = (page) => page.evaluate(() => {
  const centre = (el) => {
    const r = el.getBoundingClientRect()
    return document.elementFromPoint(r.x + r.width / 2, r.y + r.height / 2)
  }
  const controls = [...document.querySelectorAll(".lui-appbar :is(a, button)")]
    .filter((el) => el.checkVisibility({ visibilityProperty: true }))
  const brand = document.querySelector(".lui-appbar-brand")
  const mark = brand.querySelector("svg")
  const words = document.createTreeWalker(brand, NodeFilter.SHOW_TEXT)
  while (words.nextNode() && !words.currentNode.data.trim());
  const range = document.createRange()
  range.selectNodeContents(words.currentNode)
  const name = range.getBoundingClientRect()
  const box = brand.getBoundingClientRect()
  const inBar = name.top < box.bottom && name.top >= box.top - 1
  const start = (el) => {
    range.selectNodeContents(el)
    return range.getBoundingClientRect().left - el.getBoundingClientRect().left
  }
  return {
    headless: controls.filter((el) => el.innerText.trim() && start(el) < -0.5).map((el) => el.textContent.trim()),
    missed: controls.filter((el) => !el.contains(centre(el))).map((el) => el.ariaLabel || el.textContent.trim()),
    controls: controls.length,
    mark: !mark || mark.parentElement.contains(centre(mark)),
    whole: name.width,
    seen: inBar ? Math.min(name.right, box.right) - name.left : 0,
    below: !inBar && brand.contains(document.elementFromPoint(name.x + 5, name.y + name.height / 2)),
    wide: document.documentElement.scrollWidth,
  }
})

for (const brand of ["icon", "short", "link", "text", "span"]) {
  for (const width of [390, 900]) {
    await check(`header ${brand} ${width}`, `header-${brand}`, width, async (page) => {
      const seen = await bar(page)
      assert.deepEqual(seen.missed, [], "controls that something covers")
      assert.deepEqual(seen.headless, [], "controls that lose the start of their text")
      assert.ok(seen.controls >= 3)
      assert.ok(seen.mark, "the brand keeps its mark")
      assert.ok(!seen.below, "a name without room is gone, not below the bar")
      assert.ok(seen.seen < 1 || seen.seen >= Math.min(seen.whole - 1, 90), `the name shows ${seen.seen} of ${seen.whole} px`)
      if (width === 900) assert.ok(seen.seen >= seen.whole - 1, "with room the name is whole")
      assert.ok(seen.wide <= width, `the page is ${seen.wide} px wide`)
    })
  }
}

for (const query of ["header-empty", "header-empty&blank=1"]) {
  await check(`${query} leaves the name whole`, query, 375, async (page) => {
    const { seen, whole, missed } = await bar(page)
    assert.deepEqual(missed, [])
    assert.ok(seen >= whole - 1, `the name shows ${seen} of ${whole} px`)
  })
}

await check("header crowded 390", "crowd", 390, async (page) => {
  const seen = await bar(page)
  assert.deepEqual(seen.missed, [], "controls that something covers")
  assert.deepEqual(seen.headless, [], "controls that lose the start of their text")
  assert.ok(seen.mark && seen.seen < 1 && !seen.below, "the mark stays, the name goes")
  const spilled = await page.$$eval(".lui-appbar button", (all) => all
    .filter((el) => el.scrollWidth > el.clientWidth + 1 && getComputedStyle(el).overflowX === "visible" && !el.matches(".lui-btn") && !el.querySelector("#dot")).map((el) => el.textContent.trim()))
  assert.deepEqual(spilled, [], "text that runs out of its button")
  assert.ok(await page.evaluate(() => {
    const r = document.querySelector("#dot").getBoundingClientRect()
    return document.elementFromPoint(r.right - 2, r.top + 2)?.id === "dot"
  }), "a badge that sticks out is not cut off")
})

await check("header compact 900", "compact", 900, async (page) => {
  const seen = await bar(page)
  assert.deepEqual(seen.missed.filter((name) => !name.startsWith("A step")), [])
  assert.ok(seen.seen >= seen.whole - 1, "the path gives way before the brand's name")
})

await check("drawer close button", "header-icon", 390, async (page) => {
  await page.click('[data-part="sidebar-toggle"]')
  await sleep(400)
  const [close, first] = await page.evaluate(() =>
    [".lui-app-sidebar-close", ".lui-app-nav .lui-nav-item"].map((s) => document.querySelector(s).getBoundingClientRect().toJSON()))
  assert.ok(close.bottom <= first.top, `the button ends at ${close.bottom}, the first item starts at ${first.top}`)
})

await check("split pane", "split", 1000, async (page) => {
  const [alone, column, block] = await page.evaluate(() => ["alone", "column", "block"].map((id) => {
    const box = document.getElementById(id).getBoundingClientRect()
    const pane = document.querySelector(`#${id} .lui-split-pane`).getBoundingClientRect()
    const line = document.querySelector(`#${id} [data-part="separator"]`).getBoundingClientRect()
    return { left: Math.round(box.bottom - pane.bottom), line: Math.round(pane.height - line.height), wide: Math.round(box.width - pane.width) }
  }))
  assert.deepEqual(alone, { left: 0, line: 0, wide: 0 }, "alone in a box it fills it")
  assert.deepEqual(column, { left: 0, line: 0, wide: 0 }, "in a column it takes what is left")
  assert.ok(block.left >= 0, `under a heading it runs ${-block.left} px over its box`)
  assert.equal(block.line, 0)
})

await check("settings page", "settings", 390, async (page) => {
  const { wide, broken, page: size } = await page.evaluate(() => {
    const broken = [...document.querySelectorAll("td")].filter((cell) => {
      const range = document.createRange()
      range.selectNodeContents(cell)
      const lines = new Set([...range.getClientRects()].map((r) => Math.round(r.top)))
      return !cell.textContent.trim().includes(" ") && !cell.querySelector("button") && lines.size > 1
    })
    const page = document.querySelector(".lui-settings-page")
    const text = [...page.querySelectorAll("h1, h2, h3, p, .lui-danger-zone-item-title")]
    return { page: document.documentElement.scrollWidth, wide: text.filter((el) => el.scrollWidth > innerWidth || el.getBoundingClientRect().right > innerWidth).map((el) => el.className), broken: broken.map((el) => el.textContent.trim()) }
  })
  assert.deepEqual(wide, [], "long titles stay inside the page")
  assert.equal(size, 390, "a wide table scrolls by itself, not the page")
  assert.deepEqual(broken, [], "words in a table stay whole")
})

await check("list rows in a narrow column", "rows", 390, async (page) => {
  const lists = await page.$$eval(".lui-list", (all) => all.map((list) => {
    // The end of the row is beside the title, not under it.
    const beside = (row) => row.lastElementChild.getBoundingClientRect().top < row.querySelector(".lui-list-row-title").getBoundingClientRect().bottom
    const rows = [...list.querySelectorAll(".lui-list-row")]
    return {
      small: rows.filter((row) => !row.matches("[data-buttons]")).map(beside),
      buttons: rows.filter((row) => row.matches("[data-buttons]")).map(beside),
      wide: rows.some((row) => row.scrollWidth > row.clientWidth),
    }
  }))
  assert.deepEqual(lists.map(({ small }) => small), Array(3).fill([true, true, true]), "an icon or the chevron on a line of its own")
  assert.deepEqual(lists.map(({ buttons }) => buttons), [[true, true], [true, false], [true, false]], "buttons go down only under a long title")
  assert.ok(lists.every(({ wide }) => !wide))
})

for (const width of [1200, 390]) await check(`flush has no frame at ${width}`, "flush", width, async (page) => {
  await page.$$eval(".lui-show-more", (all) => all.forEach((el) => { el.open = true }))
  const [framed, flush] = await page.evaluate(() => [false, true].map((on) => {
    const all = (what) => [...document.querySelectorAll(`#flush-${on} ${what}`)]
    // A border, a fill, a line or a shadow that shows.
    const seen = (el) => {
      const s = getComputedStyle(el)
      return parseFloat(s.borderTopWidth) > 0 && s.borderTopColor !== "rgba(0, 0, 0, 0)" || s.backgroundColor !== "rgba(0, 0, 0, 0)" ||
        s.boxShadow !== "none" && !s.boxShadow.startsWith("rgba(0, 0, 0, 0)")
    }
    const rows = all(".lui-list-row")
    return {
      seen: ["", "-footer"].flatMap((part) => all(`.lui-list${part}`)).concat(all(".lui-table-wrap"), all(".lui-avatar")).filter(seen).length,
      left: new Set(rows.map((row) => row.getBoundingClientRect().left)).size,
      wide: rows.some((row) => row.scrollWidth > row.clientWidth),
      stuck: getComputedStyle(all(".lui-table-sticky .lui-th")[0]).backgroundColor,
    }
  }))
  assert.equal(framed.seen, 6, "the frames of the others stay")
  assert.equal(framed.left, 1, "columns need flush")
  assert.equal(flush.seen, 0, "a frame or a fill")
  assert.equal(flush.left, width === 1200 ? 2 : 1, "two columns where there is room, also behind show_more")
  assert.equal(flush.wide, false)
  assert.notEqual(flush.stuck, "rgba(0, 0, 0, 0)", "rows show through a header that sticks")
  await page.hover("#flush-true .lui-list-row")
  await sleep(300)
  const row = await page.$eval("#flush-true .lui-list-row", (el) => [getComputedStyle(el).backgroundColor, getComputedStyle(el).borderRadius])
  assert.ok(row[0] !== "rgba(0, 0, 0, 0)" && row[1] !== "0px", "no shape under the pointer")
})

for (const width of [1200, 390]) await check(`flush lines up with its heading at ${width}`, "lined", width, async (page) => {
  // The preset has a small page title.
  await page.evaluate(() => { document.documentElement.dataset.lanternTheme = "beautiful" })
  await page.$$eval(".lui-show-more", (all) => all.forEach((el) => { el.open = true }))
  const lists = await page.evaluate(() => ["#c1", "#c2"].map((id) => {
    const box = (el) => el.getBoundingClientRect()
    const list = document.querySelector(id).closest(".lui-list")
    const rows = [...list.querySelectorAll(".lui-list-row")]
    const words = document.createRange()
    words.selectNodeContents(list.querySelector("summary > :last-child"))
    const left = box(list.closest("section").querySelector("h3")).left
    return {
      rows: box(rows[0].firstElementChild).left - left,
      less: box(words).left - left,
      below: box(words).top > box(rows.at(-1)).bottom - 1,
      lines: rows.map((row) => getComputedStyle(row).boxShadow.includes("inset")),
    }
  }))
  const two = width === 1200
  assert.deepEqual(lists, [false, two].map((two) => ({ rows: 0, less: 0, below: true, lines: [false, !two, true, false, true, true, true] })), "the fourth is selected: it has a fill for a line")
  const sizes = await page.evaluate(() => {
    const px = (what, name) => parseFloat(getComputedStyle(document.querySelector(what))[name])
    return [px("[data-size=lg] .lui-page-section-title", "fontSize"), px(".lui-page-section-leading svg", "width"), px("#c1 .lui-list-row:nth-child(3) .lui-avatar", "fontSize")]
  })
  assert.deepEqual(sizes, [22, 48, 19.2], "the title, an icon and a letter are large")
  await page.hover("#c1 .lui-list-row")
  const [selected, hover] = await page.evaluate(() => [4, 1].map((n) => {
    const s = getComputedStyle(document.querySelector(`#c1 .lui-list-row:nth-child(${n})`))
    return s.boxShadow.split(s.backgroundColor).length - 1
  }))
  assert.deepEqual([selected, hover], [2, 2], "the fill goes out at both sides in its own color")
  assert.equal(await page.evaluate(() => document.documentElement.scrollWidth), width, "and makes the page no wider")
  await page.focus("#c1 .lui-list-row")
  await page.keyboard.press("Tab")
  assert.match(await page.evaluate(() => { const s = getComputedStyle(document.activeElement); return `${s.outlineStyle} ${s.outlineOffset}` }), /^solid 2px$/)
})

await check("flush stays out of what is in it", "nested", 1200, async (page) => {
  const high = () => page.$eval("#beside", (el) => el.getBoundingClientRect().height)
  const before = await high()
  await page.click("#opens > summary")
  await sleep(300)
  assert.ok(await page.$eval("#opens", (el) => el.open))
  assert.equal(await high(), before, "an open row makes the one beside it higher")
  const inner = await page.$$eval("#opens .lui-list .lui-list-row", (rows) => rows.map((el) => [getComputedStyle(el).borderRadius, getComputedStyle(el).boxShadow.startsWith("rgba(0, 0, 0, 0)")]))
  assert.deepEqual(inner, [["0px", false], ["0px", false]], "a list with a frame has straight rows and lines")
  assert.equal(await page.$eval(".lui-avatar[data-flush] > img", (el) => getComputedStyle(el).objectFit), "contain")
})

await check("cards of a pinned group stand in the columns of the others", "rows", 1440, async (page) => {
  await page.goto(`${BASE}/table_bands?view=cards`)
  const cards = await page.$$eval(".lui-dt-card-band > :not(.lui-dt-band)", (all) => all.map((el) => el.getBoundingClientRect().width))
  assert.ok(cards.length === 3 && cards.every((width) => width < 300), `cards are ${cards} wide`)
})

for (const width of [1200, 390]) await check(`numbered steps and a title with a logo at ${width}`, "steps", width, async (page) => {
  const got = await page.evaluate(() => {
    const box = (el) => el.getBoundingClientRect()
    const items = [...document.querySelectorAll(".lui-steps > li")]
    return {
      page: document.documentElement.scrollWidth,
      cut: [...document.querySelectorAll(".lui-steps *, .lui-page-section *")].filter((el) => !el.matches(".lui-sr-only, svg *") && box(el).right > innerWidth).length,
      marks: new Set(items.map((li) => box(li.firstElementChild).left + box(li.firstElementChild).width)).size,
      beside: items.every((li) => box(li.lastElementChild).left > box(li.firstElementChild).right),
      logo: box(document.querySelector(".lui-page-section-leading")).right <= box(document.querySelector(".lui-page-section-title")).left,
      line: items.map((li) => parseFloat(getComputedStyle(li, "::after").height) > 10),
    }
  })
  assert.deepEqual(got, { page: width, cut: 0, marks: 1, beside: true, logo: true, line: [true, true, false] })
})

await check("a hidden input takes over from a date field", "dates", 390, async (page) => {
  for (const type of ["hidden", "text", "hidden"]) {
    page.click("#none").catch(() => {}) // a page that hangs does not answer
    await sleep(600)
    const due = page.$eval("#due", (el) => [el.type, el.value])
    assert.deepEqual(await Promise.race([due, sleep(2000)]), [type, "2027-01-24"])
  }
})

await check("date fields show whole digits", "dates", 390, async (page) => {
  const cut = await page.evaluate(() => {
    const parts = [...document.querySelectorAll("#due-picker [data-key]")]
    const cut = []
    // With the reset that most apps have, and without.
    for (const box of ["border-box", "content-box"]) {
      const reset = new CSSStyleSheet()
      reset.replaceSync(`@layer base { * { box-sizing: ${box} } }`)
      document.adoptedStyleSheets = [reset]
      for (const font of ["system-ui", "serif", "sans-serif", "monospace"])
        for (const size of [13, 16, 20]) {
          document.querySelector("#due-picker .lui-input-wrap").style.font = `${size}px ${font}`
          for (const el of parts) if (el.scrollWidth > el.clientWidth) cut.push(`${box} ${size}px ${font}: ${el.value}`)
        }
    }
    return cut
  })
  assert.deepEqual(cut, [])
})

for (const width of [390, 1440]) {
  await check(`table with a selection ${width}`, "table&fill=1&flush=1&pick=1", width, async (page) => {
    assert.ok(await page.$(".lui-dt-bulkbar"))
    assert.equal(await page.evaluate(() => document.documentElement.scrollHeight - innerHeight), 0, "an empty screen below the page")
  })
}

for (const [how, touch] of [["touch", true], ["mouse", false]]) {
  await check(`table header on two lines ${how}`, "table&flush=1", 390, async (page) => {
    const { lines, covered, left } = await page.evaluate(() => {
      const links = [...document.querySelectorAll(".lui-th-sort")]
      const boxes = links.map((el) => el.getBoundingClientRect())
      const at = (r, y) => document.elementFromPoint(r.x + r.width / 2, y)
      // Top, middle and bottom of the text.
      const covered = links.filter((el, i) => ![1, boxes[i].height / 2, boxes[i].height - 1].every((y) => el.contains(at(boxes[i], boxes[i].y + y))))
      const left = document.querySelector("thead").getBoundingClientRect().bottom - boxes.at(-1).bottom
      return { lines: new Set(boxes.map((r) => r.y)).size, covered: covered.map((el) => el.textContent.trim()), left }
    })
    assert.equal(lines, 2)
    assert.deepEqual(covered, [])
    assert.ok(left < 16, `the titles that do not sort leave ${left} px empty`)
  }, touch)
}

// A finger leaves :hover behind on the row it tapped.
for (const [how, width, touch] of [["tap", 390, true], ["mouse", 390, false], ["mouse", 1440, false]]) {
  await check(`the open row shows it ${how} ${width}`, "table&current=1", width, async (page) => {
    const look = () => page.$eval(".lui-row-current", (row) => [row.cells[1], row].map((el) => getComputedStyle(el).backgroundColor).find((c) => c !== "rgba(0, 0, 0, 0)"))
    const colour = await look()
    assert.ok(colour, "it has a colour")
    const row = await page.$(".lui-row-current")
    await (touch ? row.tap() : row.hover())
    await sleep(300)
    assert.ok(await row.evaluate((el) => el.matches(":hover")))
    if (width === 390) assert.equal(await look(), colour)
    const edge = await row.evaluate((row) => [row, ...row.cells].find((el) => getComputedStyle(el).boxShadow !== "none").getBoundingClientRect().left - row.getBoundingClientRect().left)
    assert.equal(edge, 0, "the line is at the edge of the row")
  }, touch)
  await check(`a selected row keeps its colour ${how} ${width}`, "table&pick=1", width, async (page) => {
    const colour = (n) => page.$eval(`tbody tr:nth-child(${n})`, (row) =>
      [row.cells[1], row].map((el) => getComputedStyle(el).backgroundColor).find((c) => c !== "rgba(0, 0, 0, 0)"))
    const selected = await colour(1)
    assert.ok(selected && selected !== (await colour(3)), "it has one")
    const row = await page.$("tbody tr")
    await (touch ? row.tap() : row.hover())
    await sleep(300)
    assert.ok(await row.evaluate((el) => el.matches(":hover")))
    assert.equal(await colour(1), selected)
  }, touch)
}

await check("lines of a stacked row start at one edge", "table&flush=1", 390, async (page) => {
  const [first, second] = await page.evaluate(() => {
    const [check, , tickets] = document.querySelector("tbody tr").cells
    const text = document.createRange()
    text.selectNodeContents(tickets)
    return [check.querySelector("input"), text].map((el) => Math.round(el.getBoundingClientRect().left))
  })
  assert.equal(first, second)
})

await check("settings forms after a reconnect", "forms", 1000, async (page) => {
  await page.type('[name="user[email]"]', "a@b.c")
  await page.type('[name="user[password]"]', "secret")
  await sleep(300)
  await page.evaluate(() => { liveSocket.disconnect(); setTimeout(() => liveSocket.connect(), 200) })
  await sleep(1500)
  assert.deepEqual(await page.$$eval("form", (all) => all.map((el) => el.id)), ["email", "password"])
  assert.deepEqual(await page.$$eval("input[type=text]", (all) => all.map((el) => el.value)), ["a@b.c", "secret"])
  const got = await page.$eval("#got", (el) => JSON.parse(el.textContent))
  assert.deepEqual(got.map((user) => user.email ?? user.password).sort(), ["a@b.c", "secret"], "one draft of each form")
})

await check("folded by the server", "fold", 1100, async (page) => {
  const folded = () => page.$eval("#qa-fold", (el) => el.hasAttribute("data-collapsed"))
  await page.click("#fold")
  await sleep(300)
  assert.equal(await folded(), true)
  await page.reload()
  await page.waitForSelector(".phx-connected")
  assert.equal(await folded(), false, "the next page asks for an open sidebar")
  await page.click('[data-part="sidebar-collapse"]')
  await page.reload()
  await page.waitForSelector(".phx-connected")
  assert.equal(await folded(), true, "a person's click is kept")
})

await browser.close()
if (failed) process.exit(1)
