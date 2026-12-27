// time_strip/1: the clock times below it, in the reader's zone, and the part of the time that people
// drag over. The server draws the rest, and the part once it is chosen.

import { send } from "../lazy.js"
import { LABEL_WIDTH, STEPS, clamp, clock, ticksOf } from "../ticks.js"

const LABELS = 7
// A run can be short.
const FINE = [5, 15, 30, 60, 120, 300, 600, ...STEPS.slice(1)]

export const LanternTimeStrip = {
  mounted() {
    const { signal } = (this.abort = new AbortController())
    this.run = this.el.querySelector('[data-part="run"]')
    this.resize = new ResizeObserver(() => this.draw())
    this.resize.observe(this.run)
    this.run.addEventListener("pointerdown", (e) => this.grab(e), { signal })
    // The end of a drag is no click on the step under it.
    this.run.addEventListener("click", (e) => {
      if (!this.dragged) return
      this.dragged = false
      e.preventDefault()
      e.stopPropagation()
    }, { signal, capture: true })
    window.addEventListener("pointermove", (e) => this.move(e), { signal })
    window.addEventListener("pointerup", (e) => this.drop(e), { signal })
    window.addEventListener("pointercancel", () => {
      this.dragged = false
      this.stop()
    }, { signal })
    window.addEventListener("keydown", (e) => {
      if (e.key !== "Escape" || !this.drag?.on) return
      e.stopPropagation()
      this.stop()
    }, { signal, capture: true })
    this.draw()
  },

  updated() {
    this.draw()
  },

  disconnected() {
    this.stop()
  },

  destroyed() {
    this.abort?.abort()
    this.resize?.disconnect()
  },

  times() {
    const [from, to] = [+this.el.dataset.from, +this.el.dataset.to]
    return { from, all: Math.max(to - from, 1) }
  },

  grab(e) {
    this.dragged = false
    if (e.button || this.drag || !this.el.dataset.onRange) return
    this.drag = { id: e.pointerId, box: this.run.getBoundingClientRect(), x: e.clientX }
  },

  move(e) {
    const { drag } = this
    if (!drag || e.pointerId !== drag.id) return
    if (!drag.on && Math.abs(e.clientX - drag.x) < 6) return
    drag.on = this.dragged = true
    const share = (x) => clamp((x - drag.box.left) / drag.box.width, 0, 1)
    drag.part = [share(drag.x), share(e.clientX)].sort((a, b) => a - b)
    const mark = this.mark()
    mark.hidden = false
    mark.style.left = `${drag.part[0] * 100}%`
    mark.style.width = `${(drag.part[1] - drag.part[0]) * 100}%`
  },

  drop(e) {
    const { drag } = this
    if (drag && e.pointerId !== drag.id) return
    // Its click comes at once, or not at all: then the next one is a press.
    setTimeout(() => (this.dragged = false))
    this.drag = null
    if (!drag?.on) return
    const { from, all } = this.times()
    const [start, end] = drag.part.map((share) => new Date(Math.round(from + share * all)).toISOString())
    // It stays until the server has drawn the same part.
    send(this, this.el.dataset.onRange, { from: start, to: end }, () => this.drag || this.stop())
  },

  stop() {
    this.drag = null
    const mark = this.mark()
    if (mark) mark.hidden = true
  },

  mark() {
    return this.el.querySelector('[data-part="drag"]')
  },

  draw() {
    const axis = this.el.querySelector('[data-part="axis"]')
    const width = this.run.clientWidth
    if (!axis || !width) return
    const { from, all } = this.times()
    const [epoch, span] = [from / 1000, all / 1000]
    const zone = new Date(from).getTimezoneOffset() * 60
    const { at, step } = ticksOf({ a: 0, s: span }, Math.min(width, LABELS * LABEL_WIDTH), epoch, zone, FINE)
    axis.replaceChildren(
      ...at.flatMap((t) => {
        const left = (t / span) * width
        if (left < LABEL_WIDTH / 2 || left > width - LABEL_WIDTH / 2) return []
        const label = document.createElement("span")
        label.style.left = `${left}px`
        label.textContent = clock(this.el, epoch + t, step, false)
        return label
      }),
    )
  },
}
