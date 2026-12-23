// Under the real LiveView client: what a person opened, folded or typed stays through a patch and
// a lost connection.
import assert from "node:assert/strict"
import { test } from "node:test"
import hooks from "../../priv/static/lantern_ui_agent.js"
import { live } from "./helpers/live.mjs"

globalThis.ResizeObserver = class {
  observe() {}
  disconnect() {}
}

const keep = (attrs) => `phx-mounted='[["ignore_attrs",{"attrs":${JSON.stringify(attrs)}}]]'`

const prompt = (label, rows) => [
  `<form id="p" phx-hook="LanternAgentPrompt">`,
  `<p>${label}</p><p id="p-note" data-part="note" hidden></p>
   <div><button type="button" data-part="plus" aria-expanded="false"></button>
     <div id="p-box" class="lui-agent-prompt-box" phx-update="ignore" data-value="" data-placeholder="${label}">
       <span></span><textarea name="text"></textarea><input type="hidden" name="message_id"></div>
     <button type="submit" disabled>Send</button></div>
   <div id="p-sources" class="lui-agent-prompt-menu" popover="manual" hidden ${keep(["hidden", "style"])}>
     <span class="lui-agent-glide-mark"></span>
     <div id="p-sources-list" role="listbox">${rows.map((name, i) => `<div id="p-source-${i}" role="option" data-name="${name}">${name}</div>`).join("")}</div>
     <p data-part="empty" hidden><span></span></p></div>`,
  `</form>`,
]

const sidebar = (rows) => [
  `<nav id="s" phx-hook="LanternAgentSidebar" data-filter ${keep(["data-collapsed", "data-searching"])}>`,
  `<button data-part="collapse"></button><button data-part="expand"></button><button data-part="search"></button>
   <button data-part="fold" aria-expanded="true"></button>
   <form id="s-search"><div id="s-query" phx-update="ignore"><input name="query"></div></form>
   <p id="s-empty" role="status" phx-update="ignore"></p>
   <div class="lui-agent-sidebar-list"><span class="lui-agent-glide-mark"></span>
     <ul>${rows.map((name) => `<li id="${name}"><button data-glide-row>${name}</button></li>`).join("")}</ul></div>`,
  `</nav>`,
]

const write = (page, field, text) => {
  field.focus()
  field.value = text
  field.setSelectionRange(text.length, text.length)
  field.dispatchEvent(new page.window.Event("input", { bubbles: true }))
}

// One page for all: LiveView keeps the document it was loaded with.
test("menu, text, focus, search and folding stay", async () => {
  let label = "one"
  let sources = ["Mail", "Sales", "Sheets"]
  let rows = ["Mint", "Peach"]
  const page = await live({ hooks, render: () => [prompt(label, sources), sidebar(rows)] })
  page.window.HTMLElement.prototype.scrollIntoView = () => {} // jsdom has none
  const $ = (sel) => page.document.querySelector(sel)
  const field = $("textarea")

  write(page, field, "Look at @s")
  field.dispatchEvent(new page.window.KeyboardEvent("keydown", { key: "ArrowDown", bubbles: true }))
  const at = () => $(`#${field.getAttribute("aria-activedescendant")}`).dataset.name
  assert.equal(at(), "Sheets")
  label = "two"
  sources = ["New", ...sources]
  await page.patch()
  assert.equal(field.placeholder, "two")
  assert.equal($("#p-sources").hidden, false)
  assert.equal($('[data-part="plus"]').getAttribute("aria-expanded"), "true")
  assert.equal(at(), "Sheets")
  assert.equal(page.document.activeElement, field)

  $("#Peach button").focus()
  rows = ["New", ...rows]
  await page.patch()
  assert.equal(page.document.activeElement.textContent, "Peach")
  rows = ["New", "Mint"]
  await page.patch()
  assert.equal(page.document.activeElement.dataset.part, "fold", "its row is gone")

  $('[data-part="search"]').click()
  write(page, $("input[name=query]"), "mi")
  rows = ["Mistletoe", ...rows]
  await page.patch()
  assert.equal($("#s").hasAttribute("data-searching"), true)
  assert.equal($("input[name=query]").value, "mi")
  const shown = [...page.document.querySelectorAll("li")].filter((li) => !li.hidden)
  assert.deepEqual(shown.map((li) => li.id), ["Mistletoe", "Mint"])

  $('[data-part="collapse"]').click()
  rows = ["Newest", ...rows]
  await page.patch()
  assert.equal($("#s").hasAttribute("data-collapsed"), true)

  await page.drop()
  assert.equal(field.value, "Look at @s")
  assert.equal($("#s").hasAttribute("data-collapsed"), true)
  await page.close()
})
