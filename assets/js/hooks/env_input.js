// env_input/1: reads NAME=value lines while people type. The values go in hidden fields when the
// form is submitted, so that a `phx-change` of the form never sends them.

const ENTRY =
  /[^\S\n]*(?:export[^\S\n]+)?([A-Za-z_]\w*)[^\S\n]*=(?:[^\S\n]*(?:"((?:\\[^]|[^"\\])*)"|'([^']*)')[^\S\n]*(?:#[^\n]*)?|([^\n]*?)(?:[^\S\n]#[^\n]*)?)(?:\n|$)/y
const ESCAPES = { n: "\n", r: "\r", t: "\t" }

export function readEnv(text) {
  text = text.replace(/\r\n?/g, "\n")
  const values = new Map()
  const skipped = []
  let at = 0
  for (let line = 1; at < text.length; ) {
    ENTRY.lastIndex = at
    const found = ENTRY.exec(text)
    const end = text.indexOf("\n", at)
    const next = found ? ENTRY.lastIndex : end < 0 ? text.length : end + 1
    const read = text.slice(at, next)
    if (found) {
      const [, name, double, single, plain] = found
      values.set(name, double?.replace(/\\([nrt"\\$])/g, (_, c) => ESCAPES[c] ?? c) ?? single ?? plain.trim())
    } else if (/^\s*[^\s#]/.test(read)) skipped.push(line)
    line += read.split("\n").length - 1
    at = next
  }
  return { values, skipped }
}

export const LanternEnvInput = {
  mounted() {
    this.field = this.el.querySelector("textarea")
    // The field belongs to no form, so typing is not a change of it.
    this.form = this.el.closest("form")
    this.onSubmit = () => this.fill(readEnv(this.field.value).values)
    this.onInput = () => this.fill(new Map())
    this.form?.addEventListener("submit", this.onSubmit, true)
    this.form?.addEventListener("input", this.onInput, true)
    this.field.addEventListener("input", () => this.show())

    this.handleEvent("lantern:clear-field", ({ id }) => {
      if (id !== this.field.id) return
      this.field.value = ""
      this.fill(new Map())
      this.show()
    })

    this.onPaste = (e) => {
      if (e.target.id !== this.el.dataset.pasteFrom) return
      const text = e.clipboardData.getData("text")
      if (!readEnv(text).values.size) return
      e.preventDefault()
      this.field.value = text
      const { onPaste } = this.el.dataset
      if (onPaste) this.liveSocket.execJS(this.el, onPaste)
      this.show()
      // JS.show shows it in the next frame.
      requestAnimationFrame(() => this.field.focus())
    }
    document.addEventListener("paste", this.onPaste, true)
    this.show()
  },

  updated() {
    this.show()
  },

  destroyed() {
    this.form?.removeEventListener("submit", this.onSubmit, true)
    this.form?.removeEventListener("input", this.onInput, true)
    document.removeEventListener("paste", this.onPaste, true)
  },

  fill(values) {
    this.el.querySelector("[phx-update] > div").replaceChildren(
      ...[...values].map(([name, value]) =>
        Object.assign(document.createElement("input"), { type: "hidden", name: `${this.el.dataset.name}[${name}]`, value }),
      ),
    )
  },

  show() {
    const { known, found, skipped: words, replaces } = this.el.dataset
    const there = JSON.parse(known)
    const { values, skipped } = readEnv(this.field.value)
    const lines = []
    if (values.size) lines.push(found.replace("%{count}", values.size))
    if (skipped.length) lines.push(words.replace("%{lines}", skipped.join(", ")))
    const status = this.el.querySelector('[role="status"]')
    if (status.textContent !== lines.join(". ")) status.textContent = lines.join(". ")

    const list = this.el.querySelector("ul")
    list.hidden = !values.size
    list.replaceChildren(
      ...[...values.keys()].map((name) => {
        const item = document.createElement("li")
        item.append(name)
        if (there.includes(name)) {
          const note = document.createElement("span")
          note.textContent = replaces
          item.append(" ", note)
        }
        return item
      }),
    )
  },
}
