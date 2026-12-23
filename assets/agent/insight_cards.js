// LanternUI.Agent.InsightCards: which card shows, and the values under the pointer.

// Both write attributes the server also renders, so `updated` puts them back after a patch.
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
      this.el.querySelector("[data-page]").textContent = `${this.index + 1} of ${cards.length}`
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

export const LanternAgentScrub = {
  mounted() {
    this.cursor = this.el.querySelector(".lui-agent-insight-cursor")
    this.tip = this.el.querySelector(".lui-agent-insight-tip")
    const follow = ({ clientX }) => {
      const { left, width } = this.el.getBoundingClientRect()
      this.show(Math.round(((clientX - left) / width) * this.last()))
    }
    this.el.addEventListener("pointerdown", follow)
    this.el.addEventListener("pointermove", follow)
    for (const type of ["pointerleave", "pointercancel", "blur"]) this.el.addEventListener(type, () => this.show(null))
    this.el.addEventListener("keydown", (event) => {
      const at = this.at ?? Number(this.el.getAttribute("aria-valuenow"))
      const to = {
        ArrowLeft: at - 1,
        ArrowDown: at - 1,
        ArrowRight: at + 1,
        ArrowUp: at + 1,
        Home: 0,
        End: this.last(),
        Escape: null,
      }[event.key]
      if (to === undefined) return
      if (to !== null) event.preventDefault()
      this.show(to)
    })
  },
  updated() {
    this.show(this.at ?? null)
  },
  last() {
    return Number(this.el.getAttribute("aria-valuemax"))
  },
  // Point `to`, or no point at all.
  show(to) {
    const texts = JSON.parse(this.el.dataset.texts)
    const at = to === null ? null : Math.min(Math.max(to, 0), this.last())
    this.at = at
    this.cursor.hidden = this.tip.hidden = at === null
    if (at === null) return
    const left = (at / (this.last() || 1)) * 100
    this.cursor.style.left = `${left}%`
    this.tip.style.left = `${Math.min(Math.max(left, 28), 72)}%`
    for (const [i, value] of this.tip.querySelectorAll("b").entries()) value.textContent = texts[i][at]
    this.el.setAttribute("aria-valuenow", at)
    this.el.setAttribute("aria-valuetext", JSON.parse(this.el.dataset.spoken)[at])
  },
}
