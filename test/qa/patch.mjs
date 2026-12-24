// Open widgets across a server patch, then a socket reconnect: node test/qa/patch.mjs [component]
// BASE=http://127.0.0.1:4013 CHROME_PATH=/usr/bin/chromium, or BROWSER=webkit|firefox (server: see server.exs)
// Each component must stay open, keep its selection and keep focus on the same element. It must do so
// too when it came while LiveView had its parent locked (`late`, see patch_live.ex).
// What fails today is in test/known_failures/patch.txt, which may only get shorter.
import assert from "node:assert/strict"
import { readFileSync } from "node:fs"
import { launch } from "./browser.mjs"
import { watchNetwork } from "./idle.mjs"

const BASE = process.env.BASE || "http://127.0.0.1:4013"
assert.equal((await fetch(`${BASE}/patch`)).status, 200)
const known = readFileSync(new URL("../known_failures/patch.txt", import.meta.url), "utf8")
  .split("\n")
  .filter((line) => line && !line.startsWith("#"))

const settle = () => new Promise((resolve) => setTimeout(resolve, 300))
const openDialog = (id) => async (page) => {
  await page.$eval(`#${id}`, (el) => el.dispatchEvent(new CustomEvent("lantern:dialog:open")))
  await settle()
}
const type = (page, id) => page.type(`#${id}`, "kept")
const press = async (page, ...keys) => {
  for (const key of keys) {
    await page.keyboard.press(key)
    await settle()
  }
}

// `open` leaves the widget open with something selected or typed. `panel` is what must stay
// visible, `selection` runs in the page and must stay `selected`.
const components = {
  select: {
    open: async (page) => {
      await page.focus("#select")
      await press(page, "Enter", "ArrowDown", "Enter", "Enter")
    },
    panel: '#select-select [data-part="content"]',
    selection: () => document.querySelector("#select").textContent.trim(),
    selected: "Archived",
  },
  dropdown: {
    open: async (page) => {
      await page.focus("#dropdown button")
      await press(page, "Enter", "ArrowDown")
    },
    panel: '#dropdown [data-part="content"]',
    selection: () => document.querySelector("#dropdown [data-highlighted]")?.textContent.trim(),
    selected: "Second",
  },
  popover: {
    open: async (page) => {
      await page.click("#popover-button")
      await settle()
      await type(page, "popover-input")
    },
    panel: '#popover [data-part="content"]',
    selection: () => document.querySelector("#popover-input").value,
    selected: "kept",
  },
  tooltip: {
    open: async (page) => {
      await page.focus("#tooltip-button")
      await settle()
    },
    panel: '#tooltip [data-part="content"]',
  },
  modal: {
    open: async (page) => {
      await openDialog("modal")(page)
      await type(page, "modal-input")
    },
    panel: '#modal [role="dialog"]',
    selection: () => document.querySelector("#modal-input").value,
    selected: "kept",
  },
  sheet: {
    open: async (page) => {
      await openDialog("sheet")(page)
      await type(page, "sheet-input")
    },
    panel: '#sheet [role="dialog"]',
    selection: () => document.querySelector("#sheet-input").value,
    selected: "kept",
  },
  alert_dialog: {
    open: async (page) => {
      await openDialog("alert")(page)
      await page.focus("#alert-delete")
    },
    panel: '#alert [role="alertdialog"]',
  },
  accordion: {
    open: async (page) => {
      await page.click("#two-trigger")
      await settle()
    },
    panel: "#two-panel",
    selection: () =>
      [...document.querySelectorAll("#accordion button")].map((el) => el.getAttribute("aria-expanded")).join(),
    selected: "false,true",
  },
  collapsible: {
    open: async (page) => {
      await page.click("#collapsible summary")
      await type(page, "collapsible-input")
    },
    panel: "#collapsible-input",
    selection: () => document.querySelector("#collapsible-input").value,
    selected: "kept",
  },
  tabs: {
    open: async (page) => {
      await page.click('#tabs [data-value="b"]')
      await settle()
    },
    panel: "#tabs",
    selection: () => document.querySelector('#tabs [aria-selected="true"]')?.textContent.trim(),
    selected: "B",
  },
  date_picker: {
    open: async (page) => {
      await page.click('#date-picker [data-part="toggle"]')
      await settle()
      await press(page, "Enter")
      if (!(await page.$eval('#date-picker [data-part="panel"]', (el) => el.checkVisibility())))
        await page.click('#date-picker [data-part="toggle"]')
      await settle()
    },
    panel: '#date-picker [data-part="panel"]',
    selection: () => document.querySelector('input[name="date"]').value,
    selected: /^\d{4}-\d\d-\d\d$/,
  },
  autocomplete: {
    open: async (page) => {
      await page.focus("#autocomplete")
      await press(page, "ArrowDown", "Enter", "ArrowDown")
    },
    panel: '#autocomplete-ac [data-part="panel"]',
    selection: () => document.querySelector('input[name="who"]').value,
    selected: /^\w+$/,
  },
  command: {
    open: async (page) => {
      await openDialog("command")(page)
      await page.type("#command-input", "o")
      await new Promise((resolve) => setTimeout(resolve, 700)) // the search answers with the same items: the first with an "o" is marked
      await press(page, "ArrowDown")
    },
    panel: '#command [data-part="panel"]',
    selection: () =>
      [
        document.querySelector("#command-input").value,
        document.querySelector('#command [data-part="item"][aria-selected="true"]')?.id,
      ].join(),
    selected: "^o,command-two$",
  },
  data_table: {
    open: async (page) => {
      await page.click("#table-columns button")
      await settle()
      await page.click('#table-columns [data-part="column-toggle"]')
      await press(page, "Escape")
      await page.click("#table-filters button")
      await settle()
      await page.click('#table-filters [data-field="state"]')
      await type(page, "table-filter-state")
    },
    panel: '#table-filters [data-part="content"]',
    selection: () =>
      [
        document.querySelector("#table-filter-state").value,
        ...[...document.querySelectorAll("#table th")].map((th) => th.checkVisibility()),
      ].join(),
    selected: "kept,true,false",
  },
  thinking: {
    open: async (page) => {
      await page.click("#thinking > button")
      await settle()
      await settle() // it unfolds for 400ms
      await page.focus("#thinking li button")
    },
    panel: "#thinking li",
    selection: () => {
      const { height, opacity } = getComputedStyle(document.querySelector("#thinking-steps"))
      return [document.querySelector("#thinking > button").ariaExpanded, parseFloat(height) > 20, opacity].join()
    },
    selected: "true,true,1",
  },
  task_rows: {
    open: async (page) => {
      await page.click("#task button")
      await page.focus("#task button") // Safari does not on a click
      await settle()
      await settle()
    },
    panel: "#task li",
    selection: () =>
      [
        document.querySelector("#task button").ariaExpanded,
        document.querySelector("#task-steps").offsetHeight > 10,
        getComputedStyle(document.querySelector("#task .lui-agent-task-chevron")).transform,
      ].join(),
    selected: "true,true,matrix\\(-1, 0, 0, -1, 0, 0\\)",
  },
  task_plan: {
    open: async (page) => page.focus("#plan .lui-agent-plan-stop"),
    panel: "#plan .lui-agent-plan-steps",
  },
  tool_chips: {
    open: async (page) => {
      await page.click("#tools .lui-agent-tool-line")
      await page.focus("#tools .lui-agent-tool-line")
      await settle()
      await settle()
    },
    panel: "#tools-0-output code",
    selection: () =>
      [
        ...[...document.querySelectorAll("#tools button")].map((el) => el.ariaExpanded),
        document.querySelector("#tools-list").offsetHeight > 40,
      ].join(),
    selected: "true,true,true",
  },
  agent_screen: {
    open: async (page) => {
      await page.click("#screen [data-part=open]")
      await page.focus("#screen-action")
    },
    panel: "#screen-view",
    selection: () => [document.querySelector("#screen-view").open, document.querySelector("#screen-view").role].join(),
    selected: "true,dialog",
  },
  sent: {
    open: async (page) => {
      await page.hover("#sent")
      await page.click("#sent [data-edit]")
      await page.keyboard.type(" kept")
    },
    panel: "#sent textarea",
    selection: () => document.querySelector("#sent textarea").value,
    selected: "Cones[?] kept",
  },
  answer: {
    open: async (page) => {
      await page.click("#answer .lui-agent-answer-sources")
      await settle()
      await settle()
      await page.focus("#answer li a")
    },
    panel: "#answer li",
    selection: () =>
      [
        document.querySelector("#answer .lui-agent-answer-sources").ariaExpanded,
        document.querySelector("#answer-sources").offsetHeight > 20,
      ].join(),
    selected: "true,true",
  },
  stream: {
    open: async (page) => {
      await page.click("#stream summary")
      await page.evaluate(() => {
        const text = document.querySelector("#stream p").firstChild
        getSelection().setBaseAndExtent(text, 5, text, 9)
      })
    },
    panel: "#stream details span",
    selection: () => [getSelection(), document.querySelector("#stream p").textContent.length > 400].join(),
    selected: "this,true",
  },
  card: {
    open: async (page) => {
      await page.click("#card [aria-expanded]")
      await settle()
      await settle()
      await page.focus("#card li button")
    },
    panel: "#card li",
    selection: () =>
      [
        document.querySelector("#card [aria-expanded]").ariaExpanded,
        document.querySelector("#card-others").offsetHeight > 20,
      ].join(),
    selected: "true,true",
  },
  passage: {
    open: async (page) => {
      await page.focus("#passage > div")
      // "One" is the third word
      await press(page, "ArrowRight", "ArrowRight", "ArrowRight", "Tab")
      await page.keyboard.type("kept")
      await settle()
    },
    panel: "#passage input",
    selection: () =>
      [
        document.querySelector("#passage input").value,
        [...CSS.highlights.get("lui-agent-selection")].map(String),
        document.querySelector("#passage .lui-agent-selection-bar").dataset.typing,
      ].join(),
    selected: "kept,One,",
  },
  carousel: {
    open: async (page) => {
      await page.click("#carousel [data-to]:nth-child(2)")
      await settle()
      await page.evaluate(() => scrollTo(0, 0))
      await settle()
    },
    panel: "#carousel .lui-carousel-marks",
    // The clock must be the same one, not a new one, and still wait while nobody sees it.
    selection: () => {
      const clock = document.getAnimations().find((a) => a.animationName === "lui-carousel-clock")
      window.clock ??= clock
      const at = [...document.querySelectorAll("#carousel [data-to]")].findIndex((el) => el.ariaCurrent)
      return [at, clock === window.clock, clock?.playState].join()
    },
    selected: "1,true,paused",
  },
}

const state = async (page, { panel, selection }) => ({
  open: await page.$eval(panel, (el) => el.checkVisibility()),
  selection: selection ? ((await page.evaluate(selection)) ?? null) : undefined,
  focus: await page.evaluate(() => {
    const { id, tagName, dataset } = document.activeElement
    return [tagName, id, dataset.part, dataset.value, dataset.date].filter(Boolean).join(" ")
  }),
})

const steps = {
  patch: async (page) => {
    // A script click: it moves no focus and dismisses nothing.
    await page.evaluate(() => document.querySelector("#tick").click())
    await page.waitForFunction(() => document.querySelector("#tick").textContent === "Patch 1")
  },
  reconnect: async (page) => {
    const before = await page.$eval("#mount", (el) => el.textContent)
    await page.evaluate(() => window.liveSocket.disconnect(() => window.liveSocket.connect()))
    await page.waitForFunction((mount) => document.querySelector("#mount").textContent !== mount, {}, before)
  },
}

const failures = []
let checks = 0
async function run(browser, name, late) {
  const label = late ? `${name} late` : name
  const component = components[name]
  const context = await browser.createBrowserContext() // what one run stores is not for the next
  const page = await context.newPage()
  const idle = watchNetwork(page)
  page.setDefaultTimeout(10000)
  const errors = []
  page.on("pageerror", (error) => errors.push(error.message))
  await page.goto(`${BASE}/patch${late ? "?late" : ""}`)
  await page.waitForSelector(".phx-connected #select")
  await idle()

  await component.open(page)
  let before = await state(page, component)
  // A busy machine takes longer to open it.
  for (let i = 0; i < 10 && component.selection && !new RegExp(component.selected).test(before.selection ?? ""); i++) {
    await settle()
    before = await state(page, component)
  }
  assert.equal(before.open, true, `${name} did not open`)
  if (component.selection) assert.match(before.selection ?? "", new RegExp(component.selected), `${name} selected nothing`)
  assert.notEqual(before.focus, "BODY", `${name} has no focus`)

  for (const [step, go] of Object.entries(late ? { patch: steps.patch } : steps)) {
    await go(page)
    await settle()
    const after = await state(page, component)
    for (const what of Object.keys(before).filter((key) => before[key] !== undefined)) {
      checks++
      if (after[what] !== before[what])
        failures.push({ id: `${label} ${step} ${what}`, detail: `${before[what]} became ${after[what]}` })
    }
  }
  assert.deepEqual(errors, [], `${name} raised`)
  await context.close()
}

const names = Object.keys(components).filter((name) => name.startsWith(process.argv[2] || ""))
const queue = names.flatMap((name) => [[name, false], [name, true]])
async function worker() {
  const browser = await launch()
  try {
    while (queue.length) {
      const [name, late] = queue.shift()
      await run(browser, name, late).catch(({ message }) => failures.push({ id: `${name}${late ? " late" : ""} test`, detail: message.split("\n")[0] }))
    }
  } finally {
    await browser.close()
  }
}
// Focus needs a front window, so each worker has a browser of its own.
await Promise.all(names.slice(0, Number(process.env.QA_WORKERS || 3)).map(worker))

const fresh = failures.filter(({ id }) => !known.includes(id))
const fixed = known.filter((id) => names.includes(id.split(" ")[0]) && !failures.some((failure) => failure.id === id))
for (const { id, detail } of failures) console.log(`${known.includes(id) ? "known" : "NEW"} ${id}: ${detail}`)
for (const id of fixed) console.log(`FIXED ${id}: delete its line from test/known_failures/patch.txt`)
console.log(`${names.length} components, ${checks} checks, ${failures.length} failures (${fresh.length} new, ${fixed.length} fixed)`)
process.exit(fresh.length || fixed.length ? 1 : 0)
