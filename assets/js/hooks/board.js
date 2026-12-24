// board/1: arrow keys from card to card, and the row of columns on a phone. Moves are LanternSortable's.

export const LanternBoard = {
  mounted() {
    this.columns = this.el.querySelector('[data-part="columns"]')
    this.nav = this.el.querySelector("nav")
    this.el.addEventListener("keydown", (e) => this.key(e))
    this.nav.addEventListener("click", (e) => {
      const at = [...this.nav.children].indexOf(e.target.closest("button"))
      if (at >= 0) this.show(this.sections()[at])
    })
    this.columns.addEventListener("scroll", () => this.mark(), { passive: true })
    this.updated()
    const start = this.sections().find((section) => section.querySelector("[data-key]").dataset.key === this.el.dataset.start)
    // On a wide screen every column is in view.
    if (start && this.nav.offsetWidth) this.show(start, "instant")
  },

  updated() {
    const sections = this.sections()
    while (this.nav.children.length > sections.length) this.nav.lastChild.remove()
    sections.forEach((section, i) => {
      const button = this.nav.children[i] ?? this.nav.appendChild(Object.assign(document.createElement("button"), { type: "button" }))
      const texts = [section.querySelector("h3"), section.querySelector('header > [data-part="count"]')].map((el) => el?.textContent.trim())
      button.replaceChildren(texts[0], ...(texts[1] != null ? [" ", Object.assign(document.createElement("span"), { textContent: texts[1] })] : []))
    })
    this.mark()
  },

  sections() {
    return [...this.columns.children]
  },

  show(section, behavior) {
    const { left } = this.columns.getBoundingClientRect()
    this.columns.scrollBy({ left: section.getBoundingClientRect().left - left, behavior })
  },

  // The column that shows, for the row of a phone.
  mark() {
    const { left } = this.columns.getBoundingClientRect()
    const from = this.sections().map((section) => Math.abs(section.getBoundingClientRect().left - left))
    const at = from.indexOf(Math.min(...from))
    ;[...this.nav.children].forEach((button, i) => {
      if ((button.getAttribute("aria-current") === "true") === (i === at)) return
      i === at ? button.setAttribute("aria-current", "true") : button.removeAttribute("aria-current")
      if (i === at) this.nav.scrollTo({ left: button.offsetLeft - this.nav.offsetLeft - 16 })
    })
  },

  // Up and down in a column, left and right to the nearest column that has cards.
  key(event) {
    if (event.altKey || event.ctrlKey || event.metaKey || event.shiftKey) return
    const card = event.target.closest(".lui-board-card")
    if (!card || (event.target !== card && !event.target.matches('[data-part="main"]'))) return
    const columns = this.sections().map((section) => [...section.querySelectorAll(".lui-board-card:not([data-away])")])
    const x = columns.findIndex((cards) => cards.includes(card))
    const y = columns[x]?.indexOf(card)
    const across = (by) => {
      let at = x + by
      while (columns[at] && !columns[at].length) at += by
      return columns[at]?.[Math.min(y, columns[at].length - 1)]
    }
    const next = {
      ArrowUp: () => columns[x][y - 1],
      ArrowDown: () => columns[x][y + 1],
      ArrowLeft: () => across(-1),
      ArrowRight: () => across(1),
    }[event.key]
    if (!next || x < 0) return
    event.preventDefault()
    const to = next()
    if (!to) return
    ;(to.hasAttribute("tabindex") ? to : to.querySelector('[data-part="main"]')).focus({ preventScroll: true })
    to.scrollIntoView({ block: "nearest", inline: "nearest" })
  },
}
