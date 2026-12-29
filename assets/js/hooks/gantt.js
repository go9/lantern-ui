// gantt/1: which part of time is on screen. The server draws every bar with its start and end, in
// seconds from the start of the history. This sets `--a` (start of the window) and `--s` (its
// length) on the chart, and CSS places the bars, so moving touches no bar.

import { send } from "../lazy.js"
import { relativeTime } from "./relative_time.js"
import { LABEL_WIDTH, clamp, clock, ticksOf } from "../ticks.js"

export { ticksOf }

const MIN = 600
const HOUR = 3600
const DAY = 86400
const PIN_WIDTH = 30

// Keeps the window inside the history, and no smaller than ten minutes.
export const fitWindow = ({ a, s }, now) => {
  const pad = Math.max(now, MIN) * 0.03
  const span = clamp(s, MIN, Math.max(now, MIN) + 2 * pad)
  return { a: clamp(a, -pad, Math.max(-pad, now + span * 0.04 - span)), s: span }
}

// `share` is the place in the window that stays where it is.
export const zoomWindow = ({ a, s }, factor, share = 0.5) => ({ a: a + s * share * (1 - factor), s: s * factor })

export const LanternGantt = {
  mounted() {
    const { signal } = (this.abort = new AbortController())
    const style = this.el.style
    this.tip = this.el.querySelector(".lui-gantt-tip")
    this.read()
    this.view = fitWindow({ a: +style.getPropertyValue("--a"), s: +style.getPropertyValue("--s") }, this.now)
    this.resize = new ResizeObserver(() => this.draw())
    this.findAxis()
    this.clock = setInterval(() => document.hidden || this.tick(), 15000)
    this.listen((name, fn, options) => this.el.addEventListener(name, fn, { signal, ...options }))
    this.draw()
  },

  // What had the focus may be gone after the patch, such as the button that settled a row.
  beforeUpdate() {
    const row = this.el.ownerDocument.activeElement?.closest(".lui-gantt-row")
    this.left = this.el.contains(row) && { id: row.id, open: "open" in row.dataset }
  },

  updated() {
    this.read()
    this.findAxis()
    this.draw()
    const { left } = this
    const { activeElement, body } = this.el.ownerDocument
    if (!left || (activeElement && activeElement !== body)) return
    const name = ".lui-gantt-title > :first-child"
    const same = [...this.el.querySelectorAll(".lui-gantt-row")].find((row) => row.id === left.id)
    const open = this.el.querySelector(`.lui-gantt-row[data-open] ${name}`)
    const next = (!left.open && same?.querySelector(name)) || open || same?.querySelector(name)
    next?.focus({ preventScroll: true })
  },

  destroyed() {
    this.abort?.abort()
    this.resize?.disconnect()
    clearInterval(this.clock)
    clearTimeout(this.asking)
    cancelAnimationFrame(this.frame)
  },

  // A chart that is `timeless` has no axis. When it gets one, it starts as a new chart does.
  findAxis() {
    const axis = this.el.querySelector(".lui-gantt-axis > div")
    if (axis === this.axis) return
    this.resize.disconnect()
    if (axis) this.resize.observe(axis)
    if (axis && this.axis === null) {
      const a = Math.max(0, this.el.dataset.start ?? this.now - DAY)
      this.view = fitWindow({ a, s: (this.now - a) * 1.04 }, this.now)
    }
    this.axis = axis
  },

  // The clock of the server, which goes on here.
  read() {
    const { now, epoch } = this.el.dataset
    if (this.serverNow !== now) this.readAt = performance.now()
    this.serverNow = now
    // Where the history starts is known only once the first rows are here: the window stays in time.
    const moved = this.view && this.epoch !== +epoch ? this.epoch - epoch : 0
    this.epoch = +epoch
    this.now = +now + (performance.now() - this.readAt) / 1000
    if (moved) this.view = fitWindow({ ...this.view, a: this.view.a + moved }, this.now)
  },

  // A window that ends at the present goes along with it.
  tick() {
    const before = this.now
    this.read()
    const live = this.view.a + this.view.s >= before
    this.go(live ? { ...this.view, a: this.view.a + this.now - before } : this.view)
  },

  go(view) {
    this.view = fitWindow(view, this.now)
    this.draw()
    this.ask()
  },

  glide(to) {
    cancelAnimationFrame(this.frame)
    to = fitWindow(to, this.now)
    if (window.matchMedia("(prefers-reduced-motion: reduce)").matches) return this.go(to)
    const from = this.view
    const start = performance.now()
    const step = (time) => {
      const left = (1 - clamp((time - start) / 220, 0, 1)) ** 3
      this.go({ a: to.a + (from.a - to.a) * left, s: to.s + (from.s - to.s) * left })
      if (left) this.frame = requestAnimationFrame(step)
    }
    this.frame = requestAnimationFrame(step)
  },

  range(hours) {
    this.glide({ a: this.now - hours * HOUR, s: hours * HOUR * 1.04 })
  },

  zoom(way) {
    if (way === "fit") this.glide({ a: -Infinity, s: Infinity })
    else this.glide(zoomWindow(this.view, way === "in" ? 0.6 : 1 / 0.6))
  },

  // Asks for bars once people look past those that are here, with a window more on each side.
  ask() {
    const { onRange, loadedFrom, loadedTo } = this.el.dataset
    if (!this.axis || !onRange || loadedFrom === undefined) return
    const { a, s } = this.view
    const [from, to] = [Math.max(0, a), Math.min(+this.serverNow, a + s)]
    const has = ([start, end]) => from >= start && to <= end
    clearTimeout(this.asking)
    if (has([+loadedFrom, +loadedTo]) || (this.asked && has(this.asked))) return
    this.asking = setTimeout(() => {
      this.asked = [Math.max(0, a - s), Math.min(this.now, a + 2 * s)]
      const [start, end] = this.asked.map((at) => new Date((this.epoch + at) * 1000).toISOString())
      send(this, onRange, { from: start, to: end })
    }, 150)
  },

  draw() {
    if (!this.axis) return
    const { a, s } = this.view
    // What a scroll bar takes from the rows, the axis gives up too.
    const rows = this.el.querySelector(".lui-gantt-rows")
    this.el.style.setProperty("--bar", `${rows ? rows.offsetWidth - rows.clientWidth : 0}px`)
    const width = this.axis.clientWidth
    const x = (at) => ((at - a) / s) * width
    const zone = new Date((this.epoch + a) * 1000).getTimezoneOffset() * 60
    const { at, step } = ticksOf(this.view, width, this.epoch, zone)
    const vars = { "--a": a, "--s": s, "--now": this.now, "--grid": `${(step / s) * width}px`, "--grid-at": `${x(at[0] ?? 0)}px` }
    for (const [name, value] of Object.entries(vars)) this.el.style.setProperty(name, value)
    if (!width) return

    const now = x(this.now)
    const labels = at.filter((t) => Math.abs(x(t) - now) > LABEL_WIDTH * 0.7).map((t) => [x(t), this.time(t, step)])
    if (now >= 0 && now <= width) labels.push([now, this.el.dataset.nowText, true])
    this.axis.replaceChildren(
      ...labels.map(([left, text, isNow]) => {
        const label = document.createElement("span")
        label.style.left = `${clamp(left, 16, width - 16)}px`
        label.toggleAttribute("data-now", !!isNow)
        label.textContent = text
        return label
      }),
    )
    for (const button of this.el.querySelectorAll("[data-hours]")) {
      const range = button.dataset.hours * HOUR
      button.setAttribute("aria-pressed", String(Math.abs(s - range * 1.04) < range * 0.01 && a + s >= this.now))
    }
    const select = this.el.querySelector(".lui-gantt-range")
    if (select) {
      const hours = s / 1.04 / HOUR
      const known = [...select.options].find((option) => Math.abs(option.value - hours) < hours * 0.01)
      select.options[0].textContent = hours < 48 ? `${Math.max(1, Math.round(hours))}h` : `${Math.round(hours / 24)}d`
      select.value = known ? known.value : "other"
    }
    for (const button of this.el.querySelectorAll("[data-last]")) {
      const last = +button.dataset.last
      button.hidden = last >= a
      if (!button.hidden && !button.textContent) button.textContent = relativeTime(last - this.now, this.el.closest("[lang]")?.lang || "en", "narrow")
    }
    this.drawMap()
    this.el.querySelectorAll('[data-part="track"]').forEach((track) => this.mergePins(track, x, width))
  },

  time(at, step) {
    return clock(this.el, this.epoch + at, step)
  },

  drawMap() {
    const map = this.el.querySelector(".lui-gantt-map:has(b)")
    if (!map) return
    const { a, s } = this.view
    const share = (at) => clamp(at / Math.max(this.now, 1), 0, 1) * 100
    const mark = map.querySelector("b").style
    mark.left = `${share(a)}%`
    mark.width = `${share(a + s) - share(a)}%`
    map.setAttribute("aria-valuenow", Math.round(share(a)))
    map.setAttribute("aria-valuetext", `${this.time(a, HOUR)} – ${this.time(Math.min(a + s, this.now), HOUR)}`)
  },

  // Pins closer than a pin is wide become one, on the first of them.
  mergePins(track, x, width) {
    const edge = PIN_WIDTH / 2
    const pins = [...track.querySelectorAll(".lui-gantt-pin")]
      .map((el) => ({ el, at: +el.style.getPropertyValue("--f"), count: +el.dataset.count }))
      .sort((p, q) => p.at - q.at)
    let last
    for (const pin of pins) {
      pin.x = clamp(x(pin.at), edge, width - edge)
      pin.el.hidden = !!last && pin.x - last.x < PIN_WIDTH
      if (pin.el.hidden) (last.count += pin.count), (last.to = pin.at)
      else last = pin
    }
    for (const { el, at, to, count } of pins) {
      const text = el.querySelector("span")
      if (text.textContent !== String(count)) text.textContent = count
      if (to === undefined) delete el.dataset.zoomTo
      else el.dataset.zoomTo = (at + to) / 2
      const { label, count: own } = el.dataset
      el.setAttribute("aria-label", to === undefined ? `${label}, ${own}` : `${label}, ${count}, ${this.el.dataset.zoomText}`)
    }
  },

  listen(on) {
    on("click", (e) => {
      // A drag that began on a bar is no click on it.
      if (this.dragged) {
        this.dragged = false
        e.preventDefault()
        e.stopPropagation()
        return
      }
      const button = e.target.closest("[data-hours], [data-zoom], [data-zoom-to], [data-last]")
      if (!button) return
      const { hours, zoom, zoomTo, last } = button.dataset
      if (last) {
        // The shortest of the ranges that reaches it.
        const range = [6, 24, 168, 720].find((h) => h * HOUR * 0.95 > this.now - last)
        if (range) this.range(range)
        else this.zoom("fit")
      } else if (zoomTo) {
        e.preventDefault()
        e.stopPropagation()
        this.glide({ a: zoomTo - this.view.s * 0.1, s: this.view.s * 0.2 })
      } else if (hours) this.range(hours)
      else this.zoom(zoom)
    }, { capture: true })

    // The buttons above as one menu, on a phone.
    on("change", (e) => {
      if (!e.target.matches(".lui-gantt-range")) return
      e.stopPropagation()
      if (+e.target.value) this.range(e.target.value)
      else this.zoom(e.target.value)
    })

    on("keydown", (e) => {
      if (e.key === "Escape" && this.told) {
        e.stopPropagation()
        return this.say()
      }
      if (!this.axis || e.metaKey || e.ctrlKey || e.altKey || e.defaultPrevented || e.target.closest("input, textarea, select, [popover]")) return
      const zoom = { "+": "in", "=": "in", "-": "out", 0: "fit" }[e.key]
      const move = e.target.closest(".lui-gantt-map") && { ArrowLeft: -0.25, ArrowDown: -0.25, ArrowRight: 0.25, ArrowUp: 0.25, Home: -Infinity, End: Infinity }[e.key]
      if (!zoom && !move) return
      e.preventDefault()
      if (zoom) this.zoom(zoom)
      else this.go({ ...this.view, a: this.view.a + this.view.s * move })
    })

    const toMap = (e) => {
      const box = e.target.closest(".lui-gantt-map").getBoundingClientRect()
      this.go({ ...this.view, a: ((e.clientX - box.left) / box.width) * this.now - this.view.s / 2 })
    }
    const trackOf = (e) => e.target.closest?.('[data-part="track"]')
    const fingers = new Map()
    let drag

    on("wheel", (e) => {
      const track = trackOf(e)
      if (!track) return
      const box = track.getBoundingClientRect()
      if (e.ctrlKey || e.metaKey) {
        e.preventDefault()
        this.go(zoomWindow(this.view, Math.exp(clamp(e.deltaY, -50, 50) * 0.01), (e.clientX - box.left) / box.width))
      } else if (Math.abs(e.deltaX) > Math.abs(e.deltaY)) {
        e.preventDefault()
        this.go({ ...this.view, a: this.view.a + (e.deltaX / box.width) * this.view.s })
      }
    }, { passive: false })

    // Where the fingers are now and which window that was: one moves it, two zoom.
    const grab = (track) => {
      const xs = [...fingers.values()]
      drag = xs.length ? { track, view: this.view, x: xs[0], gap: xs.length === 2 && Math.abs(xs[0] - xs[1]), middle: (xs[0] + xs.at(-1)) / 2 } : null
    }
    on("pointerdown", (e) => {
      this.say()
      this.dragged = false
      if (e.button) return
      cancelAnimationFrame(this.frame)
      if (e.target.closest(".lui-gantt-map")) {
        e.target.closest(".lui-gantt-map").setPointerCapture(e.pointerId)
        return toMap(e)
      }
      const track = trackOf(e)
      if (!track || fingers.size === 2) return
      fingers.set(e.pointerId, e.clientX)
      grab(track)
    })
    const signal = this.abort.signal
    window.addEventListener("pointermove", (e) => {
      if (e.target.closest?.(".lui-gantt-map")?.hasPointerCapture?.(e.pointerId)) return toMap(e)
      if (!drag || !fingers.has(e.pointerId)) return
      fingers.set(e.pointerId, e.clientX)
      const box = drag.track.getBoundingClientRect()
      if (drag.gap) {
        const [p, q] = [...fingers.values()]
        return this.go(zoomWindow(drag.view, drag.gap / Math.max(20, Math.abs(p - q)), (drag.middle - box.left) / box.width))
      }
      if (Math.abs(e.clientX - drag.x) > 4) this.dragged = true
      if (this.dragged) this.go({ ...drag.view, a: drag.view.a - ((e.clientX - drag.x) / box.width) * drag.view.s })
    }, { signal })
    for (const name of ["pointerup", "pointercancel"])
      window.addEventListener(name, (e) => fingers.delete(e.pointerId) && grab(drag.track), { signal })

    for (const name of ["pointerover", "focusin"]) on(name, (e) => this.say(e.target.closest("[data-tip]"), name === "pointerover" && e.clientX))
    for (const name of ["pointerleave", "focusout"]) on(name, () => this.say())
  },

  // One tooltip for all bars: there can be hundreds.
  say(bar, x) {
    const { tip } = this
    this.told?.removeAttribute("aria-describedby")
    this.told = bar
    if (!bar) return tip.hidePopover?.()
    bar.setAttribute("aria-describedby", tip.id)
    tip.textContent = bar.dataset.tip
    tip.showPopover?.()
    const box = bar.getBoundingClientRect()
    const track = bar.parentElement.getBoundingClientRect()
    const middle = x || (Math.max(box.left, track.left) + Math.min(box.right, track.right)) / 2
    tip.style.left = `${clamp(middle - tip.offsetWidth / 2, 8, window.innerWidth - tip.offsetWidth - 8)}px`
    const above = box.top - tip.offsetHeight - 6
    tip.style.top = `${above > 0 ? above : box.bottom + 6}px`
  },
}
