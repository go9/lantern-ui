// The browser's own inputs hold the values. These hooks only show them: a slider's fill and number,
// and the commas in an amount.

export const LanternSlider = {
  mounted() {
    const { signal } = (this.listeners = new AbortController())
    this.el.addEventListener("input", () => this.updated(), { signal })
    // A reset puts the values back right after its event.
    this.el.form?.addEventListener("reset", () => setTimeout(() => this.updated()), { signal })
    this.updated()
  },

  destroyed() {
    this.listeners?.abort()
  },

  updated() {
    const { value, min, max, dataset } = this.el
    const text = dataset.valueText?.replace("{value}", value)
    this.el.style.setProperty("--lui-slider-pct", `${((value - min) / (max - min)) * 100 || 0}%`)
    if (text) this.el.setAttribute("aria-valuetext", text)
    const readout = this.el.closest(".lui-field").querySelector(".lui-slider-value")
    if (readout) readout.textContent = text ?? value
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
  mounted() {
    const { signal } = (this.listeners = new AbortController())
    const on = (name, listener) => this.el.addEventListener(name, listener, { signal })
    on("beforeinput", (e) => this.beforeInput(e))
    on("input", (e) => {
      if (!e.isComposing) this.reformat()
    })
    on("paste", (e) => this.paste(e))
    this.el.form?.addEventListener("reset", () => setTimeout(() => this.sync()), { signal })
    this.sync()
  },

  destroyed() {
    this.listeners?.abort()
  },

  // LiveView never patches the value of the focused input, so a patch only
  // matters while the user is elsewhere (a reset, a value the server picked).
  updated() {
    if (document.activeElement !== this.el) this.sync()
    else this.mirror(this.edit(this.el.value, 0).raw)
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

  // `submit="raw"`: the hidden input right after this one posts the plain number. The attribute
  // makes an edited field differ from the server's, so that LiveView calls `updated` for it.
  mirror(raw) {
    if (!this.el.hasAttribute("data-raw")) return
    this.el.setAttribute("data-raw", raw)
    this.el.nextElementSibling.value = raw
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
