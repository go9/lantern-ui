// carousel/1: the browser scrolls the row. This shows the buttons when there is more than fits, and
// moves by whole items, so none is passed over that was only half in view. A mouse can drag the row.
// With `autoplay` the CSS fills the mark of the item in view, and when it is full the next one comes:
// what stops that animation (a pointer, the focus, the button, less motion) stops the row.

const SLACK = 2 // places are fractions of a pixel
const DRAG = 5 // pixels before a press is a drag and no click
const GLIDE = 700 // how long a smooth scroll may take

const TOUCH = ["touchstart", "touchend", "touchcancel"]
const MOUSE = ["pointerdown", "pointermove", "pointerup", "pointercancel", "dragstart", "click"]
const TAKES_ARROWS = "input, textarea, select, [contenteditable], [role=tablist], [role=slider], [role=menu]"

export const LanternCarousel = {
  mounted() {
    this.row = this.el.querySelector(".lui-carousel-row")
    this.clock = this.el.querySelector(".lui-carousel-marks")
    this.sync = () => this.show()
    this.onClick = (e) => {
      const button = e.target.closest(".lui-carousel-nav [data-dir]")
      if (button && button.getAttribute("aria-disabled") !== "true") this.go(button.dataset.dir)
      const mark = this.marks().indexOf(e.target.closest("[data-to]"))
      if (mark >= 0) this.to(mark)
    }
    this.onKey = (e) => {
      const step = { ArrowLeft: -1, ArrowRight: 1 }[e.key]
      if (!step || e.defaultPrevented || e.metaKey || e.ctrlKey || e.altKey || e.target.closest(TAKES_ARROWS)) return
      e.preventDefault()
      this.to(this.at + (this.places().rtl ? -step : step))
    }
    this.onEnd = (e) => e.target.closest("[data-to]") && this.to((this.at + 1) % this.row.children.length)
    this.onTouch = (e) => this.clock?.toggleAttribute("data-held", e.touches.length > 0)
    this.onDrag = (e) => this.drag(e)
    this.onSeen = ([{ isIntersecting }]) => this.clock.toggleAttribute("data-away", !isIntersecting)
    this.onFocus = (e) => e.target.matches(":focus-visible") && this.reveal(e.target)
    this.el.addEventListener("click", this.onClick)
    this.el.addEventListener("keydown", this.onKey)
    this.el.addEventListener("animationend", this.onEnd)
    for (const name of TOUCH) this.el.addEventListener(name, this.onTouch, { passive: true })
    for (const name of MOUSE) this.row.addEventListener(name, this.onDrag)
    this.row.addEventListener("focusin", this.onFocus)
    this.row.addEventListener("scroll", this.sync, { passive: true })
    this.sizes = new ResizeObserver(this.sync)
    this.sizes.observe(this.row)
    this.seen = new IntersectionObserver(this.onSeen, { threshold: 0.5 })
    if (this.clock) this.seen.observe(this.row)
    this.show()
  },

  marks() {
    return [...this.el.querySelectorAll("[data-to]")]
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
    this.mark(at >= max - SLACK ? this.row.children.length - 1 : this.first())
  },

  // The item that starts nearest to the start of what is in view.
  first() {
    const far = this.places().items.map(({ from }) => Math.abs(from))
    return far.indexOf(Math.min(...far))
  },

  // While it glides to an item, the ones it passes are not in view.
  mark(n) {
    if (this.goal != null && n !== this.goal) return
    this.at = n
    this.marks().forEach((el, i) => (i === n ? el.setAttribute("aria-current", "true") : el.removeAttribute("aria-current")))
  },

  to(n) {
    const item = this.places().items[n]
    if (!item) return
    clearTimeout(this.timer)
    this.goal = null
    this.mark(n)
    this.goal = n
    this.timer = setTimeout(() => { this.goal = null; this.show() }, GLIDE)
    this.start(item)
  },

  drag(e) {
    if (e.type === "dragstart") return e.preventDefault()
    if (e.type === "pointerdown") {
      const scrolls = this.row.scrollWidth - this.row.clientWidth > SLACK
      if (scrolls && e.pointerType === "mouse" && e.button === 0) this.from = { x: e.clientX, left: this.row.scrollLeft }
      return
    }
    if (e.type === "click") {
      if (this.moved) e.preventDefault(), e.stopPropagation()
      this.moved = false
      return
    }
    if (!this.from) return
    const by = e.clientX - this.from.x
    if (e.type === "pointermove") {
      if (!this.moved && Math.abs(by) < DRAG) return
      if (!this.moved) this.row.setPointerCapture(e.pointerId)
      this.moved = true
      this.row.dataset.dragging = ""
      this.row.scrollLeft = this.from.left - by
      return
    }
    this.from = null
    if (!this.moved) return
    // On in the direction of the hand, and never back to where it came from.
    const { items } = this.places(), on = (by < 0) !== this.rtl
    const next = on ? items.findIndex((i) => i.from > -SLACK) : items.findLastIndex((i) => i.from < SLACK)
    this.to(next < 0 ? (on ? items.length - 1 : 0) : next)
    // The snap would take it there at once.
    setTimeout(() => { delete this.row.dataset.dragging; this.moved = false }, GLIDE)
  },

  off(dir, off) {
    this.el.querySelector(`[data-dir="${dir}"]`).setAttribute("aria-disabled", String(off))
  },

  // Where each item starts and ends, counted from the start of what is in view.
  places() {
    this.rtl = getComputedStyle(this.row).direction === "rtl"
    const box = this.row.getBoundingClientRect()
    const items = [...this.row.children].map((el) => {
      const rect = el.getBoundingClientRect()
      const from = this.rtl ? box.right - rect.right : rect.left - box.left
      return { el, from, to: from + rect.width }
    })
    return { box, items, rtl: this.rtl }
  },

  start({ from }) {
    const behavior = window.matchMedia("(prefers-reduced-motion: reduce)").matches ? "instant" : "smooth"
    this.row.scrollBy({ left: this.rtl ? -from : from, behavior })
  },

  // The browser scrolls just far enough for the focus, and the snap then takes it back.
  reveal(target) {
    const { box, items } = this.places()
    const item = items.find((i) => i.el.contains(target))
    if (item && (item.from < -SLACK || item.to > box.width + SLACK)) this.start(item)
  },

  go(dir) {
    const { box, items } = this.places()
    // On: the first one that is not all in view starts the row. Back: the last one that is not ends it.
    const cut = dir === "next"
      ? items.find((i) => i.from > SLACK && i.to > box.width + SLACK)
      : items.findLast((i) => i.from < -SLACK)
    const target = dir === "next" ? cut || items.at(-1) : items.find((i) => cut && i.from >= Math.min(cut.from, cut.to - box.width - SLACK)) || items[0]
    this.start(target)
  },

  destroyed() {
    this.sizes?.disconnect()
    this.seen?.disconnect()
    clearTimeout(this.timer)
    this.el.removeEventListener("click", this.onClick)
    this.el.removeEventListener("keydown", this.onKey)
    this.el.removeEventListener("animationend", this.onEnd)
    for (const name of TOUCH) this.el.removeEventListener(name, this.onTouch)
    for (const name of MOUSE) this.row?.removeEventListener(name, this.onDrag)
    this.row?.removeEventListener("focusin", this.onFocus)
    this.row?.removeEventListener("scroll", this.sync)
  },
}
