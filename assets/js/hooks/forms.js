// The form controls. Each is the browser's own input, and that input holds the state. LiveView
// writes the server's value over it on every patch that reaches it, so these hooks apply one rule:
// a value that changes on the server wins, and until then what the person did stays.

const isCheck = ({ type }) => type === "checkbox" || type === "radio"

// What the inputs hold now (`live`), or what the server rendered. A box that is off is left out.
const read = (inputs, live) =>
  JSON.stringify(
    inputs
      .map((input) => {
        if (isCheck(input)) return (live ? input.checked : input.defaultChecked) && input.value
        return live ? input.value : input.defaultValue
      })
      .filter((value) => value !== false)
  )

const write = (inputs, state) => {
  const values = JSON.parse(state)
  for (const input of inputs) {
    if (isCheck(input)) input.checked = values.includes(input.value)
    else if (input.value !== values[0]) input.value = values[0] // the same value would move the caret
  }
}

const fire = (input) => {
  for (const name of ["input", "change"]) input.dispatchEvent(new Event(name, { bubbles: true }))
}

// input, textarea, checkbox. The others below build on it.
export const LanternField = {
  inputs() {
    return this.el.matches("input, textarea")
      ? [this.el]
      : [...this.el.querySelectorAll('input:not([type="hidden"])')]
  },

  mounted() {
    const inputs = this.inputs()
    const form = inputs[0]?.form
    this.listeners = new AbortController()
    this.lock = new MutationObserver(() => this.before && this.updated())
    this.base = read(inputs) // where a form reset goes back to
    this.edits = [] // what the person did that the server has not answered yet
    this.count = 0
    this.on(this.el, "input", () => {
      this.count++
      // shortcut: 20 edits ahead of the server, more if typing outruns a slower connection
      this.edits = [...this.edits, read(this.inputs(), true)].slice(-20)
      if (this.before) this.beforeUpdate() // an edit during the wait in `updated`
      this.mark()
    })
    if (!form) return
    this.on(form, "input", () => (this.sent = false))
    this.on(form, "submit", () => (this.sent = true))
    this.on(form, "reset", () => this.reset())
  },

  destroyed() {
    this.listeners?.abort()
    this.lock?.disconnect()
  },

  beforeUpdate() {
    const inputs = this.inputs()
    this.before = { server: this.before?.server ?? read(inputs), live: read(inputs, true) }
  },

  // Returns true when it put the person's edit back.
  updated() {
    const inputs = this.inputs()
    const server = read(inputs)
    const { server: old, live } = this.before
    const accepted = this.accepted()
    // An input in here that sent an event is locked: LiveView patches it later than the rest, when
    // the reply is in, and only then is the server's value complete.
    const late = this.el.querySelector("[data-phx-ref-lock]")
    const keep = late || (!accepted && server === old)
    // The server answering with an edit it was sent is no news: a reset still undoes that edit.
    // shortcut: an answer that tidies the edit ("007" to 7) counts as a new value.
    const sent = this.sent || inputs[0]?.form?.hasAttribute("phx-change")
    const echo = sent && (server === live || this.edits.includes(server))
    if (keep) write(inputs, live)
    else {
      if (accepted || !echo) this.base = server
      if (this.waited) write(inputs, server)
    }
    if (!late && server === this.edits.at(-1)) this.edits = []
    this.mark()
    this.waited = late
    if (late) {
      this.lock.observe(this.el, { subtree: true, attributeFilter: ["data-phx-ref-lock"] })
    } else {
      this.lock.disconnect()
      this.sent = false
      this.before = null
    }
    return keep
  },

  // The browser resets to the default values right after this event.
  reset() {
    const inputs = this.inputs()
    if (this.accepted()) this.base = read(inputs, true)
    const values = JSON.parse(this.base)
    for (const input of inputs) {
      if (isCheck(input)) input.defaultChecked = values.includes(input.value)
      else input.defaultValue = values[0]
    }
    write(inputs, this.base)
    this.edits.push(this.base)
    this.mark()
  },

  // Submitted since the last edit, and the form shows no error.
  accepted() {
    return this.sent && !this.inputs()[0]?.form?.querySelector("[aria-invalid]")
  },

  // LiveView calls a hook only when the server's element differs from the one on the page, but it
  // overwrites the value either way. This attribute makes an edited control differ, also from the
  // copy with an earlier edit that LiveView holds while it waits for a reply.
  mark() {
    const inputs = this.inputs()
    if (read(inputs) === read(inputs, true)) this.el.removeAttribute("data-edited")
    else this.el.setAttribute("data-edited", this.count)
  },

  on(target, name, listener) {
    target.addEventListener(name, listener, { signal: this.listeners.signal })
  },

  // `name` sets the control from a script (DOM event) or from the server (`push_event`).
  onSet(name, listener) {
    this.on(this.el, name, ({ detail }) => detail && listener(detail))
    this.handleEvent(name, (payload) => payload?.id === this.el.id && listener(payload))
  },

  // As if the person had picked these values.
  pick(values) {
    const inputs = this.inputs()
    const state = JSON.stringify(values)
    if (read(inputs, true) === state) return
    write(inputs, state)
    fire(inputs.find((input) => input.checked) ?? inputs[0])
  },

  notify(change) {
    const { onChange, onChangeClient } = this.el.dataset
    const detail = { id: this.el.id, ...change }
    if (onChange) this.pushEvent(onChange, detail, () => {})
    if (onChangeClient) this.el.dispatchEvent(new CustomEvent(onChangeClient, { bubbles: true, detail }))
  },
}

export const LanternSwitch = {
  ...LanternField,

  mounted() {
    LanternField.mounted.call(this)
    this.on(this.el, "change", () => {
      const { checked } = this.inputs()[0]
      this.notify({ checked, value: checked })
    })
    this.onSet("lantern:switch:set-checked", ({ checked }) => {
      if (typeof checked === "boolean") this.pick(checked ? [this.inputs()[0].value] : [])
    })
  },
}

export const LanternRadio = {
  ...LanternField,

  mounted() {
    LanternField.mounted.call(this)
    this.on(this.el, "change", () => {
      this.notify({ value: this.inputs().find((input) => input.checked)?.value ?? null })
    })
    this.onSet("lantern:radio:set-value", ({ value }) => {
      if (value !== undefined) this.pick(value === null || value === "" ? [] : [String(value)])
    })
  },
}

// The range input has no name. A hidden input beside it posts, for two reasons: the form hears
// about a drag once, when it ends, and a stored value between two steps is not rounded.
export const LanternSlider = {
  ...LanternField,

  mounted() {
    LanternField.mounted.call(this)
    this.on(this.el, "input", (event) => this.moved(event))
    this.on(this.el, "change", (event) => {
      if (!this.moved(event)) return
      fire(this.posted())
      this.notify({ value: Number(event.target.value) })
    })
    this.onSet("lantern:slider:set-value", ({ value }) => {
      if (value !== undefined) this.pick([String(value)])
    })
  },

  posted() {
    return this.el.querySelector('input[type="hidden"]')
  },

  moved(event) {
    if (event.target.type !== "range") return false
    event.stopPropagation()
    this.posted().value = event.target.value
    this.paint()
    return true
  },

  beforeUpdate() {
    LanternField.beforeUpdate.call(this)
    this.before.posted = this.posted().value
  },

  updated() {
    const { posted } = this.before
    if (LanternField.updated.call(this)) this.posted().value = posted
    this.paint()
  },

  reset() {
    LanternField.reset.call(this)
    this.posted().value = JSON.parse(this.base)[0]
    this.paint()
  },

  paint() {
    const [range] = this.inputs()
    const { value } = this.posted()
    const { min, max } = range
    const { valueText } = this.el.dataset
    const text = valueText ? valueText.replace("{value}", value) : value
    range.style.setProperty("--lui-slider-pct", `${((value - min) / (max - min)) * 100 || 0}%`)
    if (valueText) range.setAttribute("aria-valuetext", text)
    const readout = this.el.querySelector(".lui-slider-value")
    if (readout) readout.textContent = text
  },
}

// A text input with the hex, and before it the browser's picker, which has no name.
export const LanternColor = {
  ...LanternField,

  mounted() {
    LanternField.mounted.call(this)
    const swatch = this.swatch()
    this.on(swatch, "change", (event) => event.stopPropagation())
    this.on(swatch, "input", (event) => {
      event.stopPropagation()
      this.el.value = swatch.value
      fire(this.el)
    })
    this.on(this.el, "input", () => {
      if (/^[\da-f]{6}$/i.test(this.el.value)) this.el.value = `#${this.el.value}` // pasted without it
      this.paint()
    })
  },

  updated() {
    LanternField.updated.call(this)
    this.paint()
  },

  reset() {
    LanternField.reset.call(this)
    this.paint()
  },

  swatch() {
    return this.el.previousElementSibling
  },

  paint() {
    this.swatch().value = /^#[\da-f]{6}$/i.test(this.el.value) ? this.el.value : "#000000"
  },
}

// `LanternMoney` — `<.input type="money">`: groups the amount as the user types
// ("4,000" → "40,000") and keeps the caret next to the same digit. Every edit
// is reduced to its kept characters (digits + one decimal mark), each tagged
// with whether it sat before the caret; the caret goes back after the last
// tagged one once separators are re-inserted. The same rules as
// `LanternUI.Money.format/2`, so the server and the hook never disagree.
export function moneyEdit(text, caret, opts, { paste = false, cap = true } = {}) {
  const { separator, mark, decimals, maxDigits } = opts
  const whole = []
  const frac = []
  let markTok = null
  for (let i = 0; i < text.length; i++) {
    const ch = text[i]
    const tok = { ch, before: i < caret }
    if (ch >= "0" && ch <= "9") {
      if (markTok) {
        if (frac.length < decimals) frac.push(tok)
      } else if (!cap || !maxDigits || whole.length < maxDigits) whole.push(tok)
    } else if (ch === mark && !markTok) {
      // A pasted "$4,000.00" into a whole-dollar field drops the cents; a typed
      // "." there is just ignored.
      if (decimals > 0) markTok = tok
      else if (paste) break
    }
  }
  while (whole.length > 1 && whole[0].ch === "0") whole.shift()
  if (markTok && whole.length === 0) whole.push({ ch: "0", before: markTok.before })

  let value = ""
  let pos = 0
  whole.forEach((tok, i) => {
    if (i > 0 && (whole.length - i) % 3 === 0) value += separator
    value += tok.ch
    if (tok.before) pos = value.length
  })
  for (const tok of markTok ? [markTok, ...frac] : []) {
    value += tok.ch
    if (tok.before) pos = value.length
  }
  const raw = whole.map((t) => t.ch).join("") + (frac.length ? "." + frac.map((t) => t.ch).join("") : "")
  return { value, caret: pos, raw, whole: whole.length }
}

export const LanternMoney = {
  ...LanternField,

  mounted() {
    LanternField.mounted.call(this)
    this.on(this.el, "beforeinput", (e) => this.beforeInput(e))
    this.on(this.el, "input", (e) => {
      if (!e.isComposing) this.reformat()
    })
    this.on(this.el, "paste", (e) => this.paste(e))
    this.sync()
  },

  // LiveView never patches the value of the focused input, so a patch only
  // matters while the user is elsewhere (a reset, a value the server picked).
  updated() {
    LanternField.updated.call(this)
    if (document.activeElement !== this.el) this.sync()
    else this.mirror(this.edit(this.el.value, 0).raw)
  },

  reset() {
    LanternField.reset.call(this)
    this.sync()
  },

  opts() {
    const d = this.el.dataset
    return {
      separator: d.separator || ",",
      mark: d.decimalMark || ".",
      decimals: Number(d.decimals || 0),
      maxDigits: Number(d.maxDigits || 0),
    }
  },

  edit(text, caret, flags) {
    return moneyEdit(text, caret, this.opts(), flags)
  },

  sync() {
    const next = this.edit(this.el.value, 0)
    if (this.el.value !== next.value) this.el.value = next.value
    this.mirror(next.raw)
    this.last = next.value
  },

  // `submit="raw"`: the hidden input right after this one posts the plain number.
  mirror(raw) {
    if (this.el.hasAttribute("data-raw")) this.el.nextElementSibling.value = raw
  },

  apply(next) {
    this.el.value = next.value
    if (document.activeElement === this.el) this.el.setSelectionRange(next.caret, next.caret)
    this.mirror(next.raw)
    this.last = next.value
  },

  reformat() {
    const el = this.el
    const next = this.edit(el.value, el.selectionStart ?? el.value.length, { cap: false })
    const { maxDigits } = this.opts()
    if (maxDigits && next.whole > maxDigits && this.last != null) {
      // Over the limit: refuse the keystroke, like maxlength does, and put the
      // caret back where the insertion started.
      const inserted = el.value.length - this.last.length
      const at = Math.max(0, (el.selectionStart ?? 0) - inserted)
      this.apply({ ...this.edit(this.last, at), caret: at })
      return
    }
    this.apply(next)
  },

  // Backspace right after a separator deletes the digit before it (and Delete
  // right before one, the digit after); otherwise the browser removes the
  // separator, the reformat puts it back and the key looks dead.
  beforeInput(e) {
    const el = this.el
    const { separator } = this.opts()
    const start = el.selectionStart
    if (start == null || start !== el.selectionEnd) return
    const v = el.value
    let text = null
    let caret = start
    if (e.inputType === "deleteContentBackward" && start > 1 && v[start - 1] === separator) {
      text = v.slice(0, start - 2) + v.slice(start)
      caret = start - 2
    } else if (e.inputType === "deleteContentForward" && v[start] === separator) {
      text = v.slice(0, start) + v.slice(start + 2)
    }
    if (text === null) return
    e.preventDefault()
    this.apply(this.edit(text, caret))
    el.dispatchEvent(new Event("input", { bubbles: true }))
  },

  paste(e) {
    const pasted = e.clipboardData?.getData("text")
    if (pasted == null) return
    e.preventDefault()
    const el = this.el
    const start = el.selectionStart ?? el.value.length
    const end = el.selectionEnd ?? start
    // Clean the clipboard on its own first so "$4,000,000.00" loses its cents
    // in a whole-dollar field instead of becoming 400,000,000.
    const opts = this.opts()
    const clean = moneyEdit(pasted, 0, { ...opts, maxDigits: 0 }, { paste: true })
    const chunk = clean.value.split(opts.separator).join("")
    const text = el.value.slice(0, start) + chunk + el.value.slice(end)
    this.apply(this.edit(text, start + chunk.length))
    el.dispatchEvent(new Event("input", { bubbles: true }))
  },
}
