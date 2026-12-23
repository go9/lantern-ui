// tags_input/1: the browser owns the tags, and tells the form when they change.
const split = (text) => text.split(/[,\t\r\n]+/).map((tag) => tag.trim()).filter(Boolean)

export const LanternTags = {
  mounted() {
    this.list = this.el.querySelector("ul")
    this.read()
    this.on = {
      keydown: (e) => this.onKey(e),
      input: (e) => this.onInput(e),
      change: (e) => e.target === this.text && e.stopPropagation(),
      paste: (e) => this.onPaste(e),
      // What people typed last must not get lost when they press Save.
      focusout: (e) => e.target === this.text && this.add(this.text.value),
      // The focus stays in the field. Leaving it would add the text there, and draw the tags again before the click.
      mousedown: (e) => e.target.closest("li button") && e.preventDefault(),
      click: (e) => this.onClick(e),
    }
    for (const [name, handler] of Object.entries(this.on)) this.el.addEventListener(name, handler)
  },

  get text() {
    return this.el.querySelector('input[type="text"]')
  },
  get buttons() {
    return [...this.list.querySelectorAll("button")]
  },

  read() {
    this.server = this.el.dataset.value
    this.tags = JSON.parse(this.server)
  },

  // A server that hears of each change has the last word: LiveView holds its patches back until it has
  // answered. Without `phx-change` only a new list replaces what is here. The same list would cost the focus.
  updated() {
    if (this.el.dataset.value === this.server && !this.text.form?.hasAttribute("phx-change")) return
    const mine = this.tags
    this.read()
    if (JSON.stringify(this.tags) === JSON.stringify(mine)) return
    this.render()
    const gone = mine.filter((tag) => !this.tags.includes(tag))
    if (gone.length) this.say("removed", gone)
  },

  render() {
    const template = this.el.querySelector("template").content
    this.list.replaceChildren(
      ...this.tags.map((tag) => {
        const item = document.importNode(template, true).querySelector("li")
        item.querySelector("span").textContent = tag
        const button = item.querySelector("button")
        button.setAttribute("aria-label", button.getAttribute("aria-label").replace("%{tag}", () => tag))
        item.querySelector("input").value = tag
        return item
      })
    )
  },

  change(tags, what, changed) {
    this.tags = tags
    this.render()
    this.say(what, changed)
    this.el.querySelector('input[type="hidden"]').dispatchEvent(new Event("input", { bubbles: true }))
  },

  say(what, tags) {
    this.el.querySelector('[role="status"]').textContent = this.el.dataset[what].replace("%{tags}", () => tags.join(", "))
  },

  add(text) {
    const typed = split(text)
    this.text.value = ""
    const added = [...new Set(typed)].filter((tag) => !this.tags.includes(tag))
    if (added.length) this.change([...this.tags, ...added], "added", added)
    else if (typed.length) this.say("there", typed)
  },

  remove(index) {
    const [tag] = this.tags.slice(index)
    this.change(this.tags.filter((_, i) => i !== index), "removed", [tag])
  },

  onKey(e) {
    if (e.isComposing) return
    const at = this.buttons.indexOf(e.target)
    if (at >= 0) return this.onTagKey(e, at)
    if (e.target !== this.text) return

    if (e.key === "Enter" && this.text.value.trim()) {
      e.preventDefault()
      this.add(this.text.value)
    } else if (this.text.value === "" && this.tags.length) {
      if (e.key === "Backspace" && !e.repeat) this.remove(this.tags.length - 1)
      if (e.key === "ArrowLeft") this.buttons.at(-1).focus()
    }
  },

  onTagKey(e, at) {
    if (e.key === "Delete" || e.key === "Backspace") {
      e.preventDefault()
      this.remove(at)
      ;(this.buttons[at] ?? this.text).focus()
    } else if (e.key === "ArrowLeft") this.buttons[at - 1]?.focus()
    else if (e.key === "ArrowRight") (this.buttons[at + 1] ?? this.text).focus()
  },

  // A comma by any keyboard, also one on a phone. The text itself is not a field of the form.
  onInput(e) {
    if (e.target !== this.text) return
    e.stopPropagation()
    if (!e.isComposing && this.text.value.includes(",")) this.add(this.text.value)
  },

  onPaste(e) {
    const text = e.clipboardData.getData("text")
    if (e.target !== this.text || split(text).length < 2) return
    e.preventDefault()
    this.add(this.text.value + text)
  },

  onClick(e) {
    const at = this.buttons.indexOf(e.target.closest("button"))
    if (at >= 0) this.remove(at)
    if (at >= 0 || e.target.matches(".lui-input-wrap, ul")) this.text.focus()
  },

  destroyed() {
    for (const [name, handler] of Object.entries(this.on)) this.el.removeEventListener(name, handler)
  },
}
