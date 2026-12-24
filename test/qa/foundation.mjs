// Shared hook behaviour in a real browser: node test/qa/foundation.mjs [name filter]
// BASE=http://127.0.0.1:4013 CHROME_PATH=/usr/bin/chromium (server: see server.exs)
import assert from "node:assert/strict"
import puppeteer from "puppeteer-core"

const BASE = process.env.BASE || "http://127.0.0.1:4013"
assert.equal((await fetch(`${BASE}/foundation`)).status, 200) // no server, or a page that cannot render
const checks = []
const check = (name, run, options = {}) => checks.push({ name, run, options })

async function open(page, path = "/foundation") {
  await page.goto(`${BASE}${path}`)
  await page.waitForSelector(".phx-connected")
  await page.waitForFunction(() => !document.querySelector("[data-loading]"))
  // The machines load on demand; a click before that is lost.
  await page.waitForFunction(() =>
    [...document.querySelectorAll("[data-zag]")].every((el) => Object.keys(el).some((key) => key.startsWith("__lantern"))),
    { timeout: 30000 }
  )
  await new Promise((resolve) => setTimeout(resolve, 200))
}
const settle = () => new Promise((resolve) => setTimeout(resolve, 250))
const text = (page, selector) => page.$eval(selector, (el) => el.textContent.trim())

const pick = async (page, id, value) => {
  await page.click(`#${id}`)
  const option = `#${id}-select [data-part="item"][data-value="${value}"]`
  await page.waitForSelector(option, { visible: true })
  await settle()
  await page.click(option)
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

check("dropdown: items with an id keep it, their text and the keyboard after a patch", async (page) => {
  const items = () =>
    page.$$eval("#own-ids [role=menuitem]", (els) => els.map((el) => `${el.id} ${el.textContent.trim()}`))
  await page.click("#own-ids button")
  await settle()
  for (const tick of [0, 1]) {
    assert.deepEqual(await items(), ["item-a Apple", "item-b Banana", `item-c Cherry ${tick}`, "item-d Date"])
    await page.keyboard.press("End")
    await page.keyboard.press("ArrowUp")
    await settle()
    const list = '#own-ids [role="menu"]'
    assert.equal(await page.$eval(list, (el) => el.getAttribute("aria-activedescendant")), "item-c")
    assert.equal(await page.$eval("#item-c", (el) => el.hasAttribute("data-highlighted")), true)
    await page.$eval("#tick", (el) => el.click())
    await settle()
  }
})

check("popups: the button that opens one does not submit the form around it", async (page) => {
  for (const id of ["form-dropdown", "form-popover"]) {
    for (const _patched of [0, 1]) {
      await page.click(`#${id} button`)
      await settle()
      assert.equal(await page.$eval(`#${id} [data-part="content"]`, (el) => el.hidden), false, id)
      assert.equal(await text(page, "#submitted"), "")
      await page.keyboard.press("Escape")
      await settle()
      await page.$eval("#tick", (el) => el.click())
      await settle()
    }
  }
})

check("dropdown: keyboard open reaches the items, Escape returns focus to the button", async (page) => {
  const [trigger, list] = ["#dropdown button", '#dropdown [data-part="content"]']
  for (const openWith of ["click", "Enter"]) {
    if (openWith === "click") await page.click(trigger)
    else {
      await page.focus(trigger)
      await page.keyboard.press(openWith)
    }
    await settle()
    assert.equal(await page.$eval(list, (el) => el.contains(document.activeElement)), true)
    await page.keyboard.press("Escape")
    await settle()
    assert.equal(await page.$eval(list, (el) => el.hidden), true)
    assert.equal(await page.$eval(trigger, (el) => el === document.activeElement), true, openWith)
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

check("layers: a hand-rolled modal opened over the palette takes Escape first", async (page) => {
  const hidden = () => page.evaluate(() => ["legacy", "palette"].map((id) => document.getElementById(id).hidden))
  for (const id of ["palette", "legacy"]) {
    await page.evaluate((el) => document.getElementById(el).dispatchEvent(new CustomEvent("lantern:dialog:open")), id)
    await settle()
  }
  await page.keyboard.press("Escape")
  assert.deepEqual(await hidden(), [true, false])
  await page.keyboard.press("Escape")
  assert.deepEqual(await hidden(), [true, true])
})

check("loader: a hook that loads on demand reaches its LiveComponent", async (page) => {
  assert.equal(await text(page, "#board-order"), "one,two |")
  await page.focus("#card-one")
  await page.keyboard.down("Alt")
  await page.keyboard.press("ArrowRight")
  await page.keyboard.up("Alt")
  await settle()
  assert.equal(await text(page, "#board-order"), "two | one")
  assert.equal(await page.$eval("#card-one", (el) => el.closest("[phx-hook]").id), "board-done")
  assert.equal(await page.evaluate(() => document.activeElement.id), "card-one")
})

check("scope: a tree leaves attributes outside it to the server", async (page) => {
  await page.click("#other")
  await settle()
  assert.equal(await page.$eval("#outsider", (el) => el.getAttribute("aria-selected")), "true")
})

check("scope: a radio, a slider, accordion, tabs and pager follow the server", async (page) => {
  await page.click("#other")
  await settle()
  const state = await page.evaluate(() => ({
    radio: document.querySelector('#radio input[value="b"]').checked,
    slider: document.querySelector("#slider").value,
    accordion: [...document.querySelectorAll("#accordion button")].map((b) => b.getAttribute("aria-expanded")),
    tabs: [...document.querySelectorAll("#tabs [role=tab]")].map((tab) => tab.getAttribute("aria-selected")),
    pager: document.querySelector("#pager [aria-current=page]")?.textContent.trim(),
  }))
  assert.deepEqual(state, { radio: true, slider: "70", accordion: ["false", "true"], tabs: ["false", "true"], pager: "3" })
})

check("tabs: names get shorter before the row scrolls, and the open one is always in sight", async (page) => {
  // What of the open tab is out of the row or under its fade, and whether there is more to see.
  const row = () => page.$eval("#chats", (el) => {
    const [list, tab] = [el, el.querySelector('[aria-selected="true"]')].map((e) => e.getBoundingClientRect())
    const more = el.scrollWidth - el.clientWidth
    const [left, right] = [el.scrollLeft > 0 ? 40 : 0, el.scrollLeft < more - 1 ? 40 : 0]
    // A row that scrolls fades where there is more, and only then.
    const style = getComputedStyle(el), fade = parseFloat(style.getPropertyValue("--lui-fade-start")) + parseFloat(style.getPropertyValue("--lui-fade-end")) > 1
    return { more: more > 0, fade, hidden: Math.max(0, Math.round(list.left + left - tab.left), Math.round(tab.right - list.right + right)) }
  })
  // On the body, as a patch takes a style from the elements of the page.
  const narrow = (width) => page.evaluate((width) => {
    const box = document.querySelector("#chats-box")
    document.body.style.width = `${document.body.offsetWidth + width - box.offsetWidth}px`
    if (box.offsetWidth !== width) throw new Error(`${box.offsetWidth}px`)
  }, width)
  for (const [width, count, more] of [[497, 8, true], [497, 5, false], [390, 5, true], [390, 8, true]]) {
    await narrow(width)
    await page.evaluate((count) => document.querySelector(`#chats-${count}`).click(), count)
    for (const n of [1, 3, count, 4]) {
      await page.evaluate((n) => document.querySelector(`#chats [data-value="${n}"]`).click(), n)
      await settle()
      assert.deepEqual(await row(), { more, fade: more, hidden: 0 }, `tab ${n} of ${count} at ${width}px`)
    }
  }
  // Also when the row gets narrower, and at first when the page opens.
  await page.evaluate(() => document.querySelector('#chats [data-value="6"]').click())
  await settle()
  await narrow(250)
  await settle()
  assert.equal((await row()).hidden, 0)
})

check("tabs: the open one is in sight when the page opens", async (page) => {
  const [list, tab] = await page.evaluate(() => ["#chats", '#chats [aria-selected="true"]'].map((s) => document.querySelector(s).getBoundingClientRect().right))
  assert.ok(tab <= list, `${tab} > ${list}`)
}, { viewport: { width: 390 } })

// A patch from elsewhere: a script click moves no focus and dismisses nothing.
const patch = async (page) => {
  await page.evaluate(() => document.querySelector("#tick").click())
  await settle()
}
const focused = (page) => page.evaluate(() => document.activeElement.closest("[phx-hook], fieldset")?.id)

check("patch: a slider keeps focus and its value", async (page) => {
  await page.focus("#free-slider")
  await page.keyboard.press("ArrowRight")
  await settle()
  await patch(page)
  assert.equal(await focused(page), "free-slider")
  await page.keyboard.press("ArrowRight")
  await settle()
  assert.equal(await page.$eval("#free-slider", (el) => el.value), "22")
})

for (const [name, selector, keys] of [
  ["slider", "#c-slider", ["ArrowRight"]],
  ["radio", "#c-radio input[type=radio]", ["ArrowDown"]],
  ["switch", "#c-switch", ["Space"]],
  ["checkbox", "#c-checkbox", ["Space"]],
  ["select", "#c-select", ["Enter", "ArrowDown", "Enter"]],
  ["search", "#c-search", ["Enter", "ArrowDown", "Enter"]],
  ["who", "#c-who", ["ArrowDown", "Enter"]],
  ["date", "#c-date-fieldset [data-segment=day], #c-date-fieldset [role=spinbutton]", ["ArrowUp"]],
]) {
  check(`form: ${name} keeps keyboard focus when its own change patches it`, async (page) => {
    const submitted = () => formData(page, "change-form")
    const before = await submitted()
    await page.focus(selector)
    for (const key of keys) {
      await page.keyboard.press(key)
      await settle()
    }
    assert.notDeepEqual(await submitted(), before)
    assert.equal(await page.evaluate((s) => document.activeElement.matches(s), selector), true)
  })
}

check("names: every label a widget points at exists", async (page) => {
  const dangling = await page.$$eval("[phx-hook] [aria-labelledby], [phx-hook][aria-labelledby]", (els) =>
    els
      .filter((el) => el.checkVisibility())
      .filter((el) => el.getAttribute("aria-labelledby").split(" ").some((id) => !document.getElementById(id)))
      .map((el) => `${el.closest("[phx-hook]").id} ${el.dataset.part}: ${el.getAttribute("aria-labelledby")}`))
  assert.deepEqual(dangling, [])
})

check("names: a labelled slider has an accessible name", async (page) => {
  const thumb = await page.$("#c-slider")
  assert.equal((await page.accessibility.snapshot({ root: thumb })).name, "Volume")
})

check("command: typing highlights the first result, and Enter picks it", async (page) => {
  await page.evaluate(() => document.querySelector("#palette").dispatchEvent(new CustomEvent("lantern:dialog:open")))
  await settle()
  await page.keyboard.type("b")
  await page.waitForFunction(() => document.querySelectorAll("#palette [data-part=item]").length === 1)
  await settle()
  assert.equal(await page.$eval("#result-Beta", (el) => el.getAttribute("aria-selected")), "true")
  await page.keyboard.press("Enter")
  await settle()
  assert.equal(await text(page, "#submitted"), "Beta")
})

check("patch: an open dropdown stays open and keeps the keyboard", async (page) => {
  await page.focus("#dropdown [data-part=trigger] button")
  await page.keyboard.press("Enter")
  await settle()
  await patch(page)
  assert.equal(await focused(page), "dropdown")
  assert.equal(await page.$eval("#dropdown [data-part=content]", (el) => el.checkVisibility()), true)
  await page.keyboard.press("ArrowDown")
  await settle()
  assert.equal(await page.$eval("#dropdown [data-part=item]", (el) => el.hasAttribute("data-highlighted")), true)
})

check("patch: a radio keeps focus", async (page) => {
  await page.focus('#radio input[value="a"]')
  await patch(page)
  assert.equal(await focused(page), "radio")
})

check("patch: an open popover without an id stays open", async (page) => {
  await page.click("#no-id-trigger")
  await page.waitForSelector("#no-id-content", { visible: true })
  await patch(page)
  assert.equal(await text(page, "#no-id-content"), "Patched 1 times")
  assert.equal(await page.$eval("#no-id-content", (el) => el.checkVisibility()), true)
})

check("patch: an accordion item that arrived later stays open", async (page) => {
  await patch(page)
  await page.click("#growing button")
  await settle()
  await patch(page)
  assert.equal(await page.$eval("#growing button", (el) => el.getAttribute("aria-expanded")), "true")
  assert.equal(await page.$eval("#late-panel", (el) => el.checkVisibility()), true)
})

check("dialogs stay inside a phone screen without a host box-sizing reset", async (page) => {
  for (const id of ["modal", "alert", "command", "sheet"]) {
    await page.evaluate((id) => {
      document.getElementById(id).dispatchEvent(new CustomEvent("lantern:dialog:open"))
    }, id)
    await settle()
    const [left, right] = await page.$eval(`#${id} [role$="dialog"]`, async (el) => {
      await Promise.all(el.getAnimations().map(({ finished }) => finished)) // the sheet slides in
      const box = el.getBoundingClientRect()
      return [box.left, box.right]
    })
    assert.ok(left >= 0 && right <= 390, `${id} spans ${left} to ${right}`)
    await page.keyboard.press("Escape")
    await settle()
  }
}, { viewport: { width: 390, height: 844 } })

check("dialogs: Tab and Shift+Tab stay inside, and the focus goes back to the opener", async (page) => {
  for (const id of ["layers", "sheet"]) {
    await page.focus("#tick")
    await page.evaluate((id) => document.getElementById(id).dispatchEvent(new CustomEvent("lantern:dialog:open")), id)
    await settle()
    const reach = async (shift) => {
      const seen = new Set()
      if (shift) await page.keyboard.down("Shift")
      for (let i = 0; i < 20; i++) {
        await page.keyboard.press("Tab")
        const [inside, name] = await page.evaluate((id) => {
          const el = document.activeElement
          return [document.getElementById(id).contains(el), el.outerHTML]
        }, id)
        assert.ok(inside, `${id}: ${shift ? "Shift+" : ""}Tab went to ${name.slice(0, 80)}`)
        seen.add(name)
      }
      if (shift) await page.keyboard.up("Shift")
      return seen.size
    }
    assert.ok((await reach(false)) > 2 && (await reach(true)) > 2, "goes through the controls")
    await page.keyboard.press("Escape")
    await settle()
    assert.equal(await page.evaluate(() => document.activeElement.id), "tick")
  }
})

check("popups on a phone: the answers of an alert stay in view, a sheet leaves the page visible, a popover wraps", async (page) => {
  const open = (id) => page.evaluate((id) => document.getElementById(id).dispatchEvent(new CustomEvent("lantern:dialog:open")), id)
  await page.evaluate(() => {
    const long = "This removes the project and every file in it. ".repeat(60)
    document.querySelector("#alert .lui-alert-dialog-description").textContent = long
    document.querySelector("#form-popover [data-part=content]").textContent = long.slice(0, 400)
    document.querySelectorAll("#alert .lui-btn").forEach((el) => (el.textContent = long.slice(0, 90)))
  })
  await open("alert")
  await settle()
  const [panel, ...answers] = await page.$$eval("#alert .lui-modal-panel, #alert .lui-btn", (els) =>
    els.map((el) => ({ ...el.getBoundingClientRect().toJSON(), cut: el.scrollWidth > el.clientWidth + 1 })))
  assert.equal(answers.length, 2)
  for (const { left, right, top, bottom, cut } of answers) {
    assert.ok(!cut && left >= panel.left && right <= panel.right && top >= panel.top && bottom <= panel.bottom)
  }
  await page.keyboard.press("Escape")
  await settle()

  await open("sheet")
  await settle()
  assert.ok((await page.$eval("#sheet [role=dialog]", (el) => el.offsetWidth)) < 350)
  await page.keyboard.press("Escape")
  await settle()

  await page.setViewport({ width: 1280, height: 900 })
  await page.click("#form-popover button")
  await settle()
  assert.ok((await page.$eval("#form-popover [data-part=content]", (el) => el.offsetWidth)) <= 384)
}, { viewport: { width: 390, height: 700 } })

const visible = (page, selector) => page.$eval(selector, (el) => el.checkVisibility())
for (const [container, opener, panel] of [
  ["layers", '#in-modal-date-picker [data-part="toggle"]', "#in-modal-date-calendar"],
  ["layers", "#in-modal-who", '#in-modal-who-ac [data-part="panel"]'],
  ["layers", "#in-modal-search", '#in-modal-search-select [data-part="content"]'],
  ["layers", "#in-modal-select", '#in-modal-select-select [data-part="content"]'],
  ["sheet", '#in-sheet-date-picker [data-part="toggle"]', "#in-sheet-date-calendar"],
  ["command", "#in-command", '#in-command-select [data-part="content"]'],
]) {
  check(`Escape closes ${opener} first, then #${container}`, async (page) => {
    await page.evaluate((id) => {
      document.getElementById(id).dispatchEvent(new CustomEvent("lantern:dialog:open"))
    }, container)
    await settle()
    await page.click(opener)
    await settle()
    assert.equal(await visible(page, panel), true)
    await page.keyboard.press("Escape")
    await settle()
    assert.deepEqual([await visible(page, panel), await visible(page, `#${container} [role="dialog"]`)], [false, true])
    await page.keyboard.press("Escape")
    await settle()
    assert.equal(await visible(page, `#${container} [role="dialog"]`), false)
  })
}

const place = (page, selector) =>
  page.$eval(selector, (el) => {
    const { x, y, width } = el.getBoundingClientRect()
    return [x, y, width]
  })

check("patch: an open date picker stays open, in place and usable", async (page) => {
  await page.click('#date-picker [data-part="toggle"]')
  await settle()
  const before = await place(page, '#date-picker [data-part="panel"]')
  assert.ok(before[2] > 0)
  await patch(page)
  assert.deepEqual(await place(page, '#date-picker [data-part="panel"]'), before)
  assert.equal(await page.$eval('#date-picker [data-part="toggle"]', (el) => el.getAttribute("aria-expanded")), "true")
  await page.keyboard.press("Escape")
  await settle()
  assert.equal(await visible(page, "#date-calendar"), false)
})

check("patch: an open menubar menu stays open, in place and usable", async (page) => {
  await page.click("#file-trigger")
  await settle()
  const before = await place(page, "#file-menu")
  assert.ok(before[2] > 0)
  const [button, list] = await page.$$eval("#file-trigger, #file-menu", (els) => els.map((el) => el.getBoundingClientRect().toJSON()))
  assert.ok(list.top >= button.bottom && list.top < button.bottom + 12 && Math.abs(list.left - button.left) < 12, "under its button")
  await patch(page)
  assert.deepEqual(await place(page, "#file-menu"), before)
  assert.equal(await page.$eval("#file-trigger", (el) => el.getAttribute("aria-expanded")), "true")
  assert.equal(await page.$eval("#file-trigger", (el) => el.tabIndex), 0)
  await page.keyboard.press("ArrowDown")
  assert.equal(await page.evaluate(() => document.activeElement.textContent.trim()), "Open")
  const [first, second] = await page.$$eval("#file-menu [role=menuitem]", (els) => els.map((el) => getComputedStyle(el).backgroundColor))
  assert.notEqual(first, second, "the item with the focus stands out")
})

/** Text contrast of each element against its own background, once its transitions are over. */
const contrasts = (page, selectors) => page.evaluate(async (selectors) => {
  // Any CSS colour to its luminance, through a pixel on the white page.
  const luminance = (color) => {
    const ctx = document.createElement("canvas").getContext("2d")
    for (const layer of ["white", color]) {
      ctx.fillStyle = layer
      ctx.fillRect(0, 0, 1, 1)
    }
    const [r, g, b] = [...ctx.getImageData(0, 0, 1, 1).data].map((v) =>
      v / 255 <= 0.03928 ? v / 255 / 12.92 : ((v / 255 + 0.055) / 1.055) ** 2.4)
    return 0.2126 * r + 0.7152 * g + 0.0722 * b
  }
  const found = {}
  for (const selector of selectors) {
    const el = document.querySelector(selector)
    await Promise.all(el.getAnimations().map(({ finished }) => finished))
    const { color, backgroundColor } = getComputedStyle(el)
    const [hi, lo] = [luminance(color), luminance(backgroundColor)].sort((x, y) => y - x)
    found[selector] = Number(((hi + 0.05) / (lo + 0.05)).toFixed(2))
  }
  return found
}, selectors)
const unreadable = async (page, selectors) =>
  Object.entries(await contrasts(page, selectors)).filter(([, ratio]) => ratio < 4.5)

const os = (value) => ({ media: [{ name: "prefers-color-scheme", value }] })

check("theme: the shadcn preset stays readable when only the OS is dark", async (page) => {
  await page.evaluate(() => document.documentElement.setAttribute("data-lantern-theme", "shadcn"))
  await settle()
  assert.equal(await page.evaluate(() => matchMedia("(prefers-color-scheme: dark)").matches), true)
  assert.deepEqual(await unreadable(page, ["#solid", "body"]), [])
}, os("dark"))

const solids = [
  "#solid-success", "#solid-warning",
  ...["neutral", "primary", "accent", "info", "success", "warning", "promo"].map((color) => `#badge-${color}`),
]
for (const theme of ["light", "dark"]) {
  check(`theme: solid buttons and badges are readable in ${theme}`, async (page) => {
    assert.deepEqual(await unreadable(page, solids), [])
  }, os(theme))
}

check("time_series_chart: the tooltip lists only series that have a point at its time", async (page) => {
  const hover = async (share) => {
    await page.$eval("#line-chart [data-part=plot]", (plot) => plot.scrollIntoView({ block: "center" }))
    const box = await (await page.$("#line-chart [data-part=plot]")).boundingBox()
    await page.mouse.move(box.x + box.width * share, box.y + box.height / 2)
    return page.$$eval("#line-chart [data-part=tooltip] :is([data-part=label], [data-part=row])", (els) =>
      els.filter((el) => el.offsetWidth).map((el) => el.textContent.trim().split(/\s/)[0]))
  }
  const [early, both, late] = [await hover(0.1), await hover(0.53), await hover(0.95)]
  assert.deepEqual([early, both, late].map((rows) => rows.filter((row) => /Early|Late/.test(row))),
    [["Early"], ["Early", "Late"], ["Late"]])
  assert.equal(late[0], "Dec")
})

check("time_series_chart: the hidden data table takes no space", async (page) => {
  const [content, box] = await page.$eval("#long-chart", (el) => [el.scrollHeight, el.clientHeight])
  assert.ok(content <= box + 1, `${content}px of content in a ${box}px box`)
})

check("pressed buttons fill a bookmark, not every icon", async (page) => {
  const fill = (id) => page.$eval(`#${id} .lui-icon`, (el) => getComputedStyle(el).fill)
  assert.equal(await fill("pressed-other"), "none")
  assert.notEqual(await fill("pressed-bookmark"), "none")
})

let failed = 0
const queue = checks.filter(({ name }) => name.includes(process.argv[2] || ""))

async function worker() {
  const browser = await puppeteer.launch({
    executablePath: process.env.CHROME_PATH || "/usr/bin/chromium",
    headless: true,
    args: ["--no-sandbox"],
  })
  while (queue.length) {
    const { name, run, options } = queue.shift()
    const page = await browser.newPage()
    page.setDefaultTimeout(5000)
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
}
// Focus needs a front window, so parallel checks get a browser each, not a tab.
await Promise.all([worker(), worker(), worker()])
process.exit(failed ? 1 : 0)
