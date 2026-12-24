// gallery/1: the browser scrolls the row. This marks the picture in the middle, goes to another one,
// and shows a copy of the row on the whole screen.

import { onEscape } from "../../agent/parts.js"

const middle = (el) => {
  const box = el.getBoundingClientRect()
  return box.left + box.width / 2
}

// The place of the item nearest to the middle of its row.
const inFront = (row) => {
  const at = middle(row)
  const far = [...row.children].map((item) => Math.abs(middle(item) - at))
  return far.indexOf(Math.min(...far))
}

const show = (row, n, how) => {
  const item = row.children[n]
  // `scrollTo`, not `scrollBy`: that one stops at the first picture it passes.
  if (item) row.scrollTo({ left: row.scrollLeft + middle(item) - middle(row), behavior: how })
}

export const LanternGallery = {
  mounted() {
    this.row = this.el.querySelector(".lui-gallery-row")
    this.large = this.el.querySelector("dialog")
    const start = Number(this.el.dataset.start || 0)
    this.at = start
    // While it glides to a picture, the ones it passes are not in front.
    this.sync = ({ target: row, type }) => {
      const n = inFront(row)
      if (type === "scrollend" || n === this.goal) this.goal = null
      if (this.goal == null) this.mark(n)
    }
    this.onClick = (e) => this.press(e)
    this.onKey = (e) => {
      const step = { ArrowLeft: -1, ArrowRight: 1 }[e.key]
      if (!step || e.metaKey || e.ctrlKey || e.altKey) return
      e.preventDefault()
      this.step(getComputedStyle(this.row).direction === "rtl" ? -step : step)
      if (this.row.contains(e.target)) this.focus()
    }
    this.onFocus = (e) => {
      if (this.copy) return // the browser puts the focus back while the large view closes
      const n = [...this.row.children].findIndex((item) => item.contains(e.target))
      if (n >= 0 && e.target.matches(":focus-visible")) this.go(n)
    }
    this.onClose = () => {
      this.release()
      this.copy.remove()
      this.copy = null
      this.go(this.at, "instant")
      this.focus()
    }
    this.el.addEventListener("click", this.onClick)
    this.el.addEventListener("keydown", this.onKey)
    this.row.addEventListener("focusin", this.onFocus)
    this.follow(this.row)
    this.large.addEventListener("close", this.onClose)
    this.mark(start)
    if (!start) return
    // In a closed tab or dialog there is nothing to scroll yet.
    this.seen = new ResizeObserver(() => {
      if (!this.row.clientWidth) return
      this.seen.disconnect()
      this.go(start, "instant")
    })
    this.seen.observe(this.row)
  },

  follow(row) {
    row.addEventListener("scroll", this.sync, { passive: true })
    row.addEventListener("scrollend", this.sync)
  },

  // A patch puts back what the server wrote.
  updated() {
    this.mark(Math.min(this.at, this.row.children.length - 1))
  },

  mark(n) {
    this.at = n
    for (const row of [this.row, this.copy]) {
      ;[...(row?.children || [])].forEach((item, i) => {
        item.toggleAttribute("data-front", i === n)
        // The next ones are there before people go to them.
        if (Math.abs(i - n) < 2) item.querySelector("img").removeAttribute("loading")
      })
    }
    this.el.querySelectorAll("[data-to]").forEach((el, i) => {
      if (i === n) el.setAttribute("aria-current", "true")
      else el.removeAttribute("aria-current")
    })
    // Not `disabled`: the button that was pressed keeps the focus at the end.
    this.el.querySelectorAll("[data-dir]").forEach((el) => {
      el.setAttribute("aria-disabled", String(el.dataset.dir === "prev" ? n === 0 : n === this.row.children.length - 1))
    })
  },

  go(n, how) {
    if (n < 0 || n >= this.row.children.length) return
    const row = this.copy || this.row
    this.goal = inFront(row) === n ? null : n
    this.mark(n)
    show(row, n, how)
  },

  focus() {
    this.row.children[this.at].querySelector("a").focus({ preventScroll: true })
  },

  step(by) {
    this.go(this.at + by)
  },

  press(e) {
    const button = e.target.closest("[data-dir], [data-to], [data-close]")
    if (button?.dataset.dir) return this.step(button.dataset.dir === "prev" ? -1 : 1)
    if (button?.hasAttribute("data-to")) return this.go([...button.parentElement.children].indexOf(button))
    // The large view closes on its button, and beside the picture.
    if (this.large.contains(e.target)) return e.target.closest("img, figcaption") || this.large.close()

    const link = e.target.closest(".lui-gallery-row a")
    if (!link || e.metaKey || e.ctrlKey || e.shiftKey) return
    e.preventDefault()
    const n = [...this.row.children].indexOf(link.closest("li"))
    if (n === this.at) this.open()
    else this.go(n)
  },

  open() {
    this.copy = this.row.cloneNode(true)
    // In the copy a picture opens nothing.
    this.copy.querySelectorAll("a").forEach((a) => a.replaceWith(...a.childNodes))
    this.copy.querySelectorAll("source").forEach((small) => small.remove())
    this.follow(this.copy)
    this.large.prepend(this.copy)
    this.large.showModal()
    // A dialog around the gallery stays open.
    this.release = onEscape(this.large, () => this.large.close())
    show(this.copy, this.at, "instant")
  },

  destroyed() {
    this.release?.()
    this.seen?.disconnect()
    this.row?.removeEventListener("scroll", this.sync)
    this.row?.removeEventListener("scrollend", this.sync)
    this.el.removeEventListener("click", this.onClick)
    this.el.removeEventListener("keydown", this.onKey)
    this.row?.removeEventListener("focusin", this.onFocus)
    this.large?.removeEventListener("close", this.onClose)
  },
}
