// LanternUI.Agent.InsightCards: which card shows, which part, which lines, and the values under the pointer.

// They write attributes the server also renders, so `updated` puts them back after a patch.
export const LanternAgentInsights = {
  mounted() {
    this.current = this.cards()[0]?.id
    this.el.addEventListener("click", ({ target }) => {
      const step = Number(target.closest("[data-step]")?.dataset.step)
      if (!step) return
      const cards = this.cards()
      this.index = (this.index + step + cards.length) % cards.length
      this.current = cards[this.index].id
      this.show()
      const page = this.el.querySelector("[data-page]")
      page.textContent = page.dataset.text.replace("%{page}", this.index + 1).replace("%{total}", cards.length)
    })
    this.show()
  },
  updated() {
    this.show()
  },
  cards() {
    return [...this.el.querySelectorAll("article")]
  },
  show() {
    const cards = this.cards()
    const found = cards.findIndex((card) => card.id === this.current)
    this.index = found >= 0 ? found : Math.min(this.index ?? 0, cards.length - 1)
    this.current = cards[this.index]?.id
    for (const [i, card] of cards.entries()) card.toggleAttribute("data-current", i === this.index)
  },
}

// The chosen part goes by its name, so parts can come and go around it. Without it the first one shows.
export const LanternAgentSplit = {
  mounted() {
    this.el.addEventListener("click", ({ target }) => {
      const button = target.closest(".lui-agent-split-parts > button")
      if (!button) return
      this.name = button.dataset.name
      this.updated()
    })
  },
  updated() {
    const chosen = [...this.el.querySelectorAll(".lui-agent-split-parts > button")].find(({ dataset }) => dataset.name === this.name)
    const at = chosen?.dataset.part ?? "0"
    for (const el of this.el.querySelectorAll(":scope > * > [data-part]")) {
      const on = el.dataset.part === at
      if (el.matches("button")) el.setAttribute("aria-pressed", on)
      else el.toggleAttribute("data-on", on)
    }
  },
}

export const LanternAgentScrub = {
  mounted() {
    this.plot = this.el.querySelector("[role=slider]")
    this.cursor = this.el.querySelector(".lui-agent-insight-cursor")
    this.tip = this.el.querySelector(".lui-agent-insight-tip")
    this.off = new Set() // names of the hidden lines
    this.at = null // the point that shows
    const follow = ({ clientX }) => {
      const { left, width } = this.plot.getBoundingClientRect()
      this.show(Math.round(((clientX - left) / width) * this.last()))
    }
    this.plot.addEventListener("pointerdown", follow)
    this.plot.addEventListener("pointermove", follow)
    for (const type of ["pointerleave", "pointercancel", "blur"]) this.plot.addEventListener(type, () => this.show(null))
    this.plot.addEventListener("keydown", (event) => {
      const at = this.at ?? Number(this.plot.getAttribute("aria-valuenow"))
      const to = { ArrowLeft: at - 1, ArrowDown: at - 1, ArrowRight: at + 1, ArrowUp: at + 1, Home: 0, End: this.last() }[event.key]
      if (to === undefined) return
      event.preventDefault()
      this.show(to)
    })
    // On the window, because a dialog around it takes Escape from the document.
    this.escape = (event) => {
      if (event.key !== "Escape" || this.at === null || event.target !== this.plot) return
      event.stopPropagation()
      this.show(null)
    }
    window.addEventListener("keydown", this.escape, true)
    this.el.addEventListener("click", ({ target }) => {
      const button = target.closest(".lui-agent-insight-lines button")
      if (!button) return
      const names = this.read("names")
      const name = names[button.dataset.series]
      // The last line stays.
      if (!this.off.delete(name) && names.some((other) => other !== name && !this.off.has(other))) this.off.add(name)
      this.updated()
    })
  },
  updated() {
    const names = this.read("names")
    if (names.every((name) => this.off.has(name))) this.off.clear()
    for (const el of this.el.querySelectorAll("[data-series]")) {
      const off = this.off.has(names[el.dataset.series])
      if (el.matches("button")) el.setAttribute("aria-pressed", !off)
      else el.toggleAttribute("data-off", off)
    }
    this.show(this.at)
  },
  destroyed() {
    window.removeEventListener("keydown", this.escape, true)
  },
  read(name) {
    return JSON.parse(this.el.dataset[name])
  },
  last() {
    return Number(this.plot.getAttribute("aria-valuemax"))
  },
  // Point `to`, or no point at all.
  show(to) {
    this.at = to === null ? null : Math.min(Math.max(to, 0), this.last())
    this.cursor.hidden = this.tip.hidden = this.at === null
    const at = this.at ?? Number(this.plot.getAttribute("aria-valuenow"))
    const names = this.read("names")
    const texts = this.read("texts").map((values) => values[at])
    const said = names.map((name, i) => !this.off.has(name) && texts[i] != null && `${name} ${texts[i]}`)
    this.plot.setAttribute("aria-valuenow", at)
    this.plot.setAttribute("aria-valuetext", [this.read("labels")?.[at], ...said].filter(Boolean).join(", "))
    const left = (at / (this.last() || 1)) * 100
    this.cursor.style.left = `${left}%`
    this.tip.style.left = `${Math.min(Math.max(left, 28), 72)}%`
    for (const [i, value] of this.tip.querySelectorAll("b").entries()) value.textContent = texts[i]
  },
}
