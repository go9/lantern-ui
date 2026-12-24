import { draftKey, readPersist, writePersist } from "../js/behaviours.js"
import { enterLayer, isComposing } from "../js/layer.js"
import { Choices } from "./choices.js"
import { calm, onEscape } from "./parts.js"

const TOKEN = /(^|\s)([@/])([\p{L}\p{N}_-]*)$/u // the @word or /word before the caret
const NARROW = 140 // a field with less room than this gets a line of its own
// Pressing these leaves the focus, and the keyboard of a phone, as it is.
const QUIET = '[data-part="plus"], [data-part="stop"], [data-part="file"] button, [type="submit"]'

// Works without HTTPS too, where crypto.randomUUID does not exist.
const uuid = () =>
  "10000000-1000-4000-8000-100000000000".replace(/[018]/g, (c) =>
    (c ^ (crypto.getRandomValues(new Uint8Array(1))[0] & (15 >> (c / 4)))).toString(16),
  )

export const LanternAgentPrompt = {
  mounted() {
    const { el } = this
    this.box = el.querySelector(".lui-agent-prompt-box")
    this.field = this.box.querySelector("textarea")
    this.value = this.box.dataset.value
    this.lists = new WeakMap()
    this.Speech = window.SpeechRecognition || window.webkitSpeechRecognition

    this.field.addEventListener("input", (e) => {
      // Until the answer is here this is the next message, and the server hears of it then.
      if (this.sending) {
        e.stopPropagation()
        this.held = true
      }
      this.speech?.abort()
      this.dismissed = this.plus = false
      this.sync()
    })
    this.field.addEventListener("keydown", (e) => this.key(e))
    this.field.addEventListener("paste", (e) => this.paste(e))
    // After `keyup` and `click` the caret may be somewhere else.
    for (const type of ["keyup", "click"]) this.field.addEventListener(type, () => this.suggest())
    el.addEventListener("focusin", () => this.layout())
    el.addEventListener("focusout", ({ relatedTarget }) => {
      if (el.contains(relatedTarget)) return
      if (relatedTarget) this.pressed = false
      this.close()
      this.rest()
    })
    // Safari gives a pressed button no focus. People are still in the bar until they press elsewhere.
    this.press = ({ target }) => {
      if (el.contains(target)) this.pressed ||= !!target.closest(".lui-agent-prompt-tools")
      else if (this.pressed) {
        this.pressed = false
        this.rest()
      }
    }
    document.addEventListener("pointerdown", this.press, true)
    el.addEventListener("mousedown", (e) => e.target.closest(QUIET) && e.preventDefault())
    el.addEventListener("click", (e) => this.click(e))
    el.addEventListener("submit", (e) => this.submit(e))
    el.addEventListener("formdata", ({ formData }) => {
      this.read = true
      if (this.sending) formData.set("text", this.sent)
    })
    el.addEventListener("phx:push", (e) => this.pushed(e))
    el.addEventListener("lantern:agent:sweep", () => this.sweep())

    this.place = () => this.menu && this.position()
    window.addEventListener("scroll", this.place, true)
    window.addEventListener("resize", this.place)
    this.sizes = new ResizeObserver(() => {
      this.layout()
      this.place()
    })
    this.sizes.observe(el)
    this.draft()
    this.sync()
  },

  beforeUpdate() {
    if (!this.field.disabled) this.focused = this.el.contains(document.activeElement)
  },

  updated() {
    const { value } = this.box.dataset
    // LiveView leaves the files over the limit alone, also when there is room for them again.
    const full = this.el.dataset.full !== undefined
    if (this.full && !full) this.fileInput().dispatchEvent(new Event("input", { bubbles: true }))
    this.full = full
    // After a lost connection the server starts again. That is no new text.
    const fresh = value !== undefined && value !== this.value && !this.away
    if (fresh && document.activeElement !== this.field) this.field.value = value
    this.value = value
    this.draft()
    this.sync()
    // Stop, a file or the field itself had the focus, and is gone or was disabled.
    if (this.focused && document.activeElement === document.body) this.field.focus()
  },

  // With the connection goes the answer to what was sent. The text is still here.
  disconnected() {
    this.away = true
    this.sending = this.gone = this.picking = null
    this.sync()
  },

  reconnected() {
    this.away = false
  },

  destroyed() {
    this.close()
    clearTimeout(this.resting)
    this.speech?.abort()
    this.speech = null
    this.sizes.disconnect()
    document.removeEventListener("pointerdown", this.press, true)
    window.removeEventListener("scroll", this.place, true)
    window.removeEventListener("resize", this.place)
  },

  // The page keeps what people type in a field with `data-lantern-draft`: see behaviours.js.
  draft() {
    const { field } = this
    const { draft, value } = this.box.dataset
    if (draft === field.dataset.lanternDraft) return
    if (this.held) this.keep() // typed during a send, which the page did not hear of
    const first = !("lanternDraft" in field.dataset) && field.value !== field.defaultValue
    if (draft === undefined) delete field.dataset.lanternDraft
    else field.dataset.lanternDraft = draft
    // What people typed before this script came stays.
    if (!first) field.value = (draft !== undefined && readPersist(field, draftKey(field))) || (value ?? "")
  },

  keep() {
    if (this.field.dataset.lanternDraft !== undefined) writePersist(this.field, draftKey(this.field), this.field.value)
  },

  // Takes the message that has arrived out of its draft, when the bar shows another one by now.
  dropSent(sent) {
    const key = draftKey({ dataset: { lanternDraft: this.sentAs } })
    const kept = readPersist(this.field, key)
    if (kept?.startsWith(sent)) writePersist(this.field, key, kept.slice(sent.length))
  },

  part(name) {
    return this.el.querySelector(`[data-part="${name}"]`)
  },

  // Without those that went with the last message. They leave the page a little later.
  files() {
    return [...this.el.querySelectorAll('[data-part="file"]')].filter(({ id }) => !this.gone?.includes(id))
  },

  fileInput() {
    return this.el.querySelector('input[type="file"]')
  },

  over() {
    return this.field.value.length - (this.el.dataset.maxLength ?? Infinity)
  },

  canSend() {
    const { ready, hold } = this.el.dataset
    return (
      (this.field.value.trim() !== "" || ready !== undefined || this.files().length > 0) &&
      hold === undefined &&
      !this.sending &&
      !this.picking &&
      this.over() <= 0 &&
      !this.el.querySelector('[data-part="file"][data-error]')
    )
  },

  // Brings all that depends on the text and on the server's last patch up to date.
  sync() {
    const { field } = this
    const { placeholder, disabled } = this.box.dataset
    field.placeholder = this.speech ? this.el.dataset.listening : placeholder
    field.disabled = disabled !== undefined

    const over = this.over()
    const note = this.part("note")
    note.hidden = over <= 0 && !this.problem
    if (over > 0) {
      const limit = Number(this.el.dataset.maxLength).toLocaleString()
      note.textContent = this.el.dataset.tooLong.replace("%{count}", over.toLocaleString()).replace("%{limit}", limit)
    } else note.textContent = this.problem ?? ""
    field.toggleAttribute("aria-invalid", over > 0)
    field.setAttribute("aria-describedby", note.id)

    const send = this.canSend()
    for (const button of this.el.querySelectorAll('[type="submit"]')) {
      button.disabled = !send
      button.toggleAttribute("data-disabled", !send) // what Lantern's menu goes by
    }
    const dictate = this.part("dictate")
    if (dictate) {
      dictate.hidden = !this.Speech
      dictate.setAttribute("aria-pressed", String(!!this.speech))
    }
    this.layout()
    this.suggest()
  },

  // `sm` gets small again after the press that took the focus, or what is pressed would move away.
  rest() {
    clearTimeout(this.resting)
    this.resting = setTimeout(() => (document.querySelector(":active") ? this.rest() : this.layout()), 200)
  },

  // The text moves over the buttons when it does not fit between them, and grows.
  layout() {
    const { field, box } = this
    const row = box.parentElement
    const tools = row.querySelector(".lui-agent-prompt-tools")
    const used = field.value !== "" || this.files().length > 0 || this.pressed || this.el.contains(document.activeElement)
    const small = this.el.dataset.size === "sm" && tools
    const folded = small && !used
    tools?.toggleAttribute("data-folded", folded)
    const text = box.querySelector("span")
    text.textContent = field.value
    row.removeAttribute("data-wide") // in two rows the tools are wider
    const beside = [...row.children].reduce((sum, el) => (el === box || (folded && el === tools) ? sum : sum + el.offsetWidth + 4), 0)
    const room = row.clientWidth - beside
    const wide = this.el.dataset.size === "lg" || (small && used) || field.value.includes("\n") || text.offsetWidth + 8 > room
    row.toggleAttribute("data-wide", wide || room < NARROW)
    field.style.height = 0
    field.style.height = `${field.scrollHeight}px`
  },

  // The menu for the word at the caret, or all sources after the plus button.
  suggest() {
    const { value, selectionStart: end, selectionEnd } = this.field
    const [match, space, sign, query] =
      (!this.dismissed && !this.plus && end === selectionEnd && value.slice(0, end).match(TOKEN)) || []
    const kind = sign === "/" ? "commands" : "sources"
    const menu =
      (this.plus || match !== undefined) &&
      document.activeElement === this.field &&
      this.el.querySelector(`#${CSS.escape(this.el.id)}-${kind}`)
    if (!menu) return this.close()

    if (this.menu !== menu) this.open(menu)
    this.word = { start: match === undefined ? end : end - match.length + space.length, end }
    const typed = (query ?? "").toLowerCase()
    if (this.typed !== typed) {
      this.typed = typed
      this.lost = false
      this.list.point(this.filter())
    } else {
      this.filter()
      const option = this.list.current()
      this.lost = !option && (this.lost || this.list.id !== undefined)
      this.list.point(option)
    }
    this.tell()
  },

  // The plus button is for the sources only, and without any it just picks files.
  tell() {
    const plus = this.part("plus")
    if (plus?.hasAttribute("aria-expanded"))
      plus.setAttribute("aria-expanded", String(this.menu?.id === `${this.el.id}-sources`))
  },

  filter() {
    return this.list.filter(({ dataset: { name } }) =>
      name.startsWith("/") ? name.slice(1).toLowerCase().startsWith(this.typed) : name.toLowerCase().includes(this.typed),
    )
  },

  open(menu) {
    const { plus } = this
    this.close()
    this.plus = plus
    this.menu = menu
    if (!this.lists.has(menu)) this.lists.set(menu, new Choices(menu, this.field))
    this.list = this.lists.get(menu)
    menu.hidden = false
    enterLayer(menu)
    this.field.setAttribute("aria-controls", `${menu.id}-list`)
    this.release = onEscape(menu, () => {
      this.dismissed = true
      this.close()
    })
    this.position()
  },

  close() {
    this.plus = false
    if (!this.menu) return
    this.release()
    this.menu.hidden = true
    this.menu = this.typed = null
    this.field.removeAttribute("aria-controls")
    this.field.removeAttribute("aria-activedescendant")
    this.tell()
  },

  // Over the bar, or under it when there is more room.
  position() {
    const { left, width, top, bottom } = this.el.getBoundingClientRect()
    const under = window.innerHeight - bottom
    const above = top > under || top > this.menu.offsetHeight + 16
    Object.assign(this.menu.style, {
      left: `${left}px`,
      width: `${width}px`,
      top: above ? "auto" : `${bottom + 8}px`,
      bottom: above ? `${window.innerHeight - top + 8}px` : "auto",
      maxHeight: `${(above ? top : under) - 16}px`,
    })
    this.menu.toggleAttribute("data-under", !above)
  },

  key(e) {
    if (isComposing(e)) return
    if (this.menu && (e.key === "Tab" ? this.takeWithTab(e) : this.list.key(e))) return
    if (e.key === "Enter" && !e.shiftKey) {
      e.preventDefault()
      // The source that Enter was meant for is gone. That is no reason to send.
      if (this.canSend() && !(this.menu && this.lost)) this.el.requestSubmit()
    }
  },

  takeWithTab(e) {
    const option = !e.shiftKey && this.list.current()
    if (!option) return false
    e.preventDefault()
    option.click()
    return true
  },

  click({ target }) {
    const option = target.closest('.lui-agent-prompt-menu [role="option"]')
    if (option) return this.take(option)
    if (target.closest('[data-part="plus"]')) {
      const open = this.plus
      this.close()
      if (!this.el.querySelector(`#${CSS.escape(this.el.id)}-sources`)) return this.pickFiles()
      this.field.focus()
      this.plus = !open
      this.suggest()
    }
    if (target.closest('[data-part="dictate"]')) this.dictate()
  },

  take(option) {
    const { name, connected, part } = option.dataset
    const runs = part === "attach" || option.hasAttribute("phx-click")
    // Connect stays open, to show that it worked.
    if (option.hasAttribute("phx-click") && connected === "false") return
    this.field.setRangeText(runs ? "" : `${name.startsWith("/") ? "" : "@"}${name} `, this.word.start, this.word.end, "end")
    this.close()
    this.field.focus()
    this.field.dispatchEvent(new Event("input", { bubbles: true }))
    if (part === "attach") this.pickFiles()
  },

  pickFiles() {
    this.fileInput().click()
  },

  paste(e) {
    const input = this.fileInput()
    if (!input) return
    const text = e.clipboardData.getData("text/plain")
    // Cells from a spreadsheet come with a picture of themselves. They are text.
    const rich = text && e.clipboardData.getData("text/html")
    let files = rich ? [] : [...e.clipboardData.files]
    if (!files.length && text.length > (this.el.dataset.paste ?? Infinity))
      files = [new File([text], this.el.dataset.pasteName, { type: "text/plain" })]
    if (!files.length) return
    e.preventDefault()
    this.uploadTo(this.el, input.name, files)
  },

  submit(e) {
    if (!this.canSend()) {
      e.preventDefault()
      return e.stopPropagation()
    }
    this.speech?.abort()
    // The same message keeps its id until the server has taken it. A lost connection loses the files.
    const text = this.field.value
    const files = this.files().map((file) => file.textContent)
    if (this.message?.text !== text || !files.every((file) => this.message.files.includes(file))) {
      this.box.querySelector('[name="message_id"]').value = uuid()
      this.message = { text, files }
    }
    // LiveView takes the focus away until the answer is here. A finger on Send does not ask for the keyboard.
    if (this.el.contains(document.activeElement) || window.matchMedia("(pointer: fine)").matches)
      setTimeout(() => this.field.focus())
  },

  pushed({ target, detail }) {
    // Until the server has it, nothing on the page says that this file is on its way.
    if (target.type === "file" && detail.eventType === "change") {
      this.picking = detail
      this.sync()
      this.unlocked().then(() => {
        if (this.picking === detail) this.picking = null
        this.sync()
      })
    }
    if (target !== this.el) return
    this.last = detail
    if (detail.eventType !== "submit") return
    this.sending = detail
    this.sent = this.field.value
    this.gone = this.files().map(({ id }) => id)
    this.read = detail.payload !== undefined // else a file goes first, and LiveView reads the form then
    this.sentAs = this.field.dataset.lanternDraft
    this.sync()
    detail.loadingComplete.then(() => this.settle(detail))
  },

  // LiveView keeps what an answer changes in the form back while a later push has none.
  async unlocked() {
    for (let push = null; push !== this.last; ) {
      push = this.last
      await push?.lockComplete
    }
  },

  // The server has answered.
  async settle(sending) {
    await this.unlocked()
    if (this.sending !== sending) return
    const { sent, field } = this
    this.sending = null
    // LiveView does not send at all when it cannot upload a file.
    if (this.el.dataset.error === undefined && this.read) {
      this.message = null
      // What was typed since then is the next message.
      if (this.sentAs !== field.dataset.lanternDraft) this.dropSent(sent)
      else {
        if (field.value.startsWith(sent)) field.setRangeText("", 0, sent.length, "preserve")
        this.keep()
      }
    } else this.gone = null
    this.sync()
    if (this.held) field.dispatchEvent(new Event("input", { bubbles: true }))
    this.held = false
  },

  dictate() {
    if (this.speech) return this.speech.stop()
    const speech = (this.speech = new this.Speech())
    const before = this.field.value.trimEnd()
    speech.lang = document.documentElement.lang || navigator.language
    speech.interimResults = speech.continuous = true
    speech.onresult = ({ results }) => {
      if (this.speech !== speech) return
      const said = [...results].map(([{ transcript }]) => transcript).join("").trim()
      this.field.value = before && said ? `${before} ${said}` : before || said
      this.sync()
    }
    speech.onerror = ({ error }) => {
      if (error === "not-allowed") this.problem = this.el.dataset.noMicrophone
    }
    speech.onend = () => {
      if (this.speech !== speech) return
      this.speech = null
      this.field.focus()
      // Now the server may hear of it.
      this.field.dispatchEvent(new Event("input", { bubbles: true }))
    }
    speech.start()
    this.problem = null
    this.sync()
  },

  // A rainbow runs once through the bar. On a pseudo-element, so that no patch can cut it short.
  sweep() {
    if (calm()) return
    this.el.animate?.(
      [
        { opacity: 1, backgroundPosition: "150% 0" },
        { opacity: 1, backgroundPosition: "-50% 0", offset: 0.88 },
        { opacity: 0, backgroundPosition: "-50% 0" },
      ],
      { duration: 650, easing: "cubic-bezier(0.16, 1, 0.3, 1)", pseudoElement: "::before" },
    )
  },
}

export const LanternAgentModels = {
  mounted() {
    this.search = this.el.querySelector('input[type="text"]')
    this.field = this.search ?? this.el.querySelector('[role="listbox"]')
    this.list = new Choices(this.el, this.field)
    this.value = this.el.dataset.value
    this.el.addEventListener("focusin", ({ target }) => target === this.field && this.point())
    this.el.addEventListener("pointerleave", () => document.activeElement === this.field || this.list.point())
    this.el.addEventListener("input", () => {
      this.filter()
      this.point()
    })
    this.el.addEventListener("keydown", (e) => {
      // Enter in a field would send the prompt.
      if (e.target === this.field) this.list.key(e) || (e.key === "Enter" && e.preventDefault())
    })
    this.el.addEventListener("click", ({ target }) => {
      if (!target.closest('[role="option"]')) return
      target.dispatchEvent(new CustomEvent("lantern:popover:set-open", { bubbles: true, detail: { open: false } }))
    })
    this.filter()
    // As the panel opens. The focus comes a frame later or more, and people would see the top first.
    this.panel = this.el.closest('[data-part="content"]')
    this.opens = new MutationObserver(() => this.open())
    this.opens.observe(this.panel, { attributeFilter: ["hidden"] })
    this.open()
  },

  destroyed() {
    this.opens.disconnect()
  },

  // A patch can hide the panel and show it again at once. That is no opening.
  open() {
    const shown = !this.panel.hidden
    if (shown && !this.shown) this.point()
    this.shown = shown
  },

  updated() {
    const { value, flagship } = this.el.dataset
    if (value !== this.value && flagship !== undefined)
      this.el.dispatchEvent(new CustomEvent("lantern:agent:sweep", { bubbles: true }))
    this.value = value
    this.filter()
    this.list.point(this.list.current())
  },

  filter() {
    const query = this.search?.value.trim().toLowerCase() ?? ""
    const group = this.el.querySelector('[phx-update="ignore"] input[type="radio"]:checked')?.value
    this.list.filter(
      ({ dataset, textContent }) => (!group || dataset.group === group) && textContent.toLowerCase().includes(query),
    )
  },

  // Starts at the model that is used now.
  point() {
    const shown = this.list.shown()
    const option = shown.find((option) => option.getAttribute("aria-selected") === "true") ?? shown[0]
    this.list.point(option)
    option?.scrollIntoView({ block: "nearest" })
  },
}
