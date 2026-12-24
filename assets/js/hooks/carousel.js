// carousel/1: the browser scrolls the row. This shows the buttons when there is more than fits, and
// moves by whole items, so none is passed over that was only half in view.

const SLACK = 2 // places are fractions of a pixel

export const LanternCarousel = {
  mounted() {
    this.row = this.el.querySelector(".lui-carousel-row")
    this.sync = () => this.show()
    this.onClick = (e) => {
      const button = e.target.closest(".lui-carousel-nav [data-dir]")
      if (button && button.getAttribute("aria-disabled") !== "true") this.go(button.dataset.dir)
    }
    this.el.addEventListener("click", this.onClick)
    this.row.addEventListener("scroll", this.sync, { passive: true })
    this.sizes = new ResizeObserver(this.sync)
    this.sizes.observe(this.row)
    this.show()
  },

  // A patch puts back what the server wrote.
  updated() {
    this.show()
  },

  show() {
    const { scrollLeft, scrollWidth, clientWidth } = this.row
    const max = scrollWidth - clientWidth, at = Math.abs(scrollLeft) // below 0 from right to left
    this.el.querySelector(".lui-carousel-nav").hidden = max <= SLACK
    // Without a link to land on, the row itself takes the focus, so the arrow keys scroll it.
    if (max > SLACK && !this.row.querySelector("a[href], button, input, select, textarea, [tabindex]")) this.row.tabIndex = 0
    else this.row.removeAttribute("tabindex")
    // Not `disabled`: the button that was pressed keeps the focus at the end of the row.
    this.off("prev", at <= SLACK)
    this.off("next", at >= max - SLACK)
  },

  off(dir, off) {
    this.el.querySelector(`[data-dir="${dir}"]`).setAttribute("aria-disabled", String(off))
  },

  go(dir) {
    const rtl = getComputedStyle(this.row).direction === "rtl"
    const box = this.row.getBoundingClientRect()
    // Where each item starts and ends, counted from the start of what is in view.
    const items = [...this.row.children].map((el) => {
      const rect = el.getBoundingClientRect()
      const from = rtl ? box.right - rect.right : rect.left - box.left
      return { from, to: from + rect.width }
    })
    // On: the first one that is not all in view starts the row. Back: the last one that is not ends it.
    const cut = dir === "next"
      ? items.find((i) => i.from > SLACK && i.to > box.width + SLACK)
      : items.findLast((i) => i.from < -SLACK)
    const target = dir === "next" ? cut || items.at(-1) : items.find((i) => cut && i.from >= Math.min(cut.from, cut.to - box.width - SLACK)) || items[0]
    this.row.scrollBy({ left: rtl ? -target.from : target.from })
  },

  destroyed() {
    this.sizes?.disconnect()
    this.el.removeEventListener("click", this.onClick)
    this.row?.removeEventListener("scroll", this.sync)
  },
}
