// The hook of `time_series_chart`. It is not a Zag machine, and loads on demand like one.
//
// The plot is a slider over its x values: the pointer and the arrow keys move it, and an overlay
// shows the values at that place. The legend hides and shows a series. The server draws all of it.
// The hook takes the places from `data-at` of each row of the table, "x,y,y" from 0 to 10000 across
// the plot, and the words from its cells.

import { claimEscape, leaveLayer, topLayer } from "../layer.js"

export const ChartInteraction = {
  mounted() {
    this.index = 0
    this.off = new Set()
    this.read()
    const plot = (event) => event.target.closest('[data-part="plot"]')
    const listen = (names, handler) =>
      names.split(" ").forEach((name) => this.el.addEventListener(name, handler))

    listen("pointerdown pointermove", (event) => {
      if (!plot(event)) return this.hide()
      this.show(this.nearest(event))
    })
    listen("pointerleave pointercancel", (event) => {
      // A finger leaves when it lifts, and the reader still has to see what was under it.
      if (event.type === "pointerleave" && event.pointerType === "touch") {
        this.touch = setTimeout(() => this.hide(), 2000)
      } else this.hide()
    })
    listen("click", (event) => {
      if (plot(event)) this.push(this.el.dataset.onSelect)
      const button = event.target.closest('[data-part="toggle"]')
      if (button) this.toggle(button.value)
    })
    listen("focusin", (event) => plot(event) && this.show(this.index))
    listen("focusout", () => this.hide())
    listen("keydown", (event) => plot(event) && this.key(event))

    // Before the dialog that the chart may be in, which would close as well.
    this.escape = (event) => {
      if (event.key !== "Escape" || event.isComposing || event.defaultPrevented || !this.shown) return
      const top = topLayer()
      if (top && top !== this.part("overlay") && !top.contains(this.el)) return
      event.preventDefault()
      this.hide()
    }
    window.addEventListener("keydown", this.escape, true)
  },

  // A patch puts the server's version back: every series, the overlay hidden, the slider at the start.
  updated() {
    this.read()
    if (!this.places.length) return this.hide()
    this.paint()
    this.render()
  },

  destroyed() {
    this.hide()
    window.removeEventListener("keydown", this.escape, true)
  },

  part(name) {
    return this.el.querySelector(`[data-part="${name}"]`)
  },

  parts(name) {
    return [...this.el.querySelectorAll(`[data-part="${name}"]`)]
  },

  table() {
    return this.part("values")?.tBodies[0].rows ?? []
  },

  // `[x, y, y]` for each row, and null for a value that is missing or hidden.
  read() {
    this.keys = this.parts("row").map((row) => row.dataset.key)
    this.marks = this.keys.map((key) => [...this.el.querySelectorAll("g[data-key]")].find((g) => g.dataset.key === key))
    this.places = Array.from(this.table(), (row) => row.dataset.at.split(",").map((at) => (at === "" ? null : +at)))
    if (!this.off.size) return
    if (this.part("plot")?.dataset.stackedFrom) this.places = this.places.map((row) => this.restack(row))
    this.places = this.places.map((row) => row.map((at, i) => (this.off.has(this.keys[i - 1]) ? null : at)))
  },

  // The layers above a hidden one move down by as much as it was thick.
  restack([x, ...ends]) {
    const from = +this.part("plot").dataset.stackedFrom
    const old = { true: from, false: from }
    const now = { ...old }
    return [x, ...ends.map((end, i) => {
      if (end === null || this.compared(i)) return end
      const side = end > from
      const size = end - old[side]
      old[side] = end
      if (!this.off.has(this.keys[i])) now[side] += size
      return now[side]
    })]
  },

  compared(i) {
    return this.marks[i].classList.contains("lui-time-series-chart__comparison")
  },

  toggle(key) {
    if (!this.off.delete(key)) this.off.add(key)
    this.read()
    this.paint()
    this.render()
  },

  // Puts the marks where `read` says. Until a reader hides a series they stay as the server drew them.
  paint() {
    if (!this.off.size && !this.painted) return
    this.painted = this.off.size > 0
    this.parts("toggle").forEach((button) => button.setAttribute("aria-pressed", !this.off.has(button.value)))
    this.marks.forEach((g, i) => (g.style.display = this.off.has(this.keys[i]) ? "none" : ""))

    const plot = this.part("plot")
    if (plot.dataset.stackedFrom) return this.layers(+plot.dataset.stackedFrom)
    // Bars side by side share the room of the ones that left.
    const bars = this.marks.filter((g, i) => !this.off.has(this.keys[i]) && g.style.getPropertyValue("--lui-chart-bar"))
    bars.forEach((g, i) => g.style.setProperty("--lui-chart-bar", i))
    if (bars.length) plot.style.setProperty("--lui-chart-bars", bars.length)
  },

  layers(from) {
    const below = this.places.map(() => ({ true: from, false: from }))
    this.marks.forEach((g, i) => {
      if (this.off.has(this.keys[i]) || this.compared(i)) return
      const spans = this.places.map((row, x) => {
        const end = row[i + 1]
        if (end === null) return null
        const side = end > from
        const start = below[x][side]
        below[x][side] = end
        return [start, end]
      })
      const [start, size] = this.horizontal() ? ["x", "width"] : ["y", "height"]
      g.querySelectorAll("rect").forEach((bar) => {
        const at = Math.round(parseFloat(bar.style.getPropertyValue("--at")) * 100)
        const [a, b] = spans[this.places.findIndex(([x]) => x === at)]
        bar.setAttribute(start, `${Math.min(a, b) / 100}%`)
        bar.setAttribute(size, `${Math.max(Math.abs(a - b), 20) / 100}%`)
      })
      const areas = g.querySelectorAll("path")
      areas.forEach((area, side) => {
        const up = areas.length > 1 ? side === 0 : spans.some((span) => span?.[1] < from)
        const line = this.places.map(([x], i) => `L${x} ${below[i][!up]}`).join("")
        area.setAttribute("d", `M${this.places[0][0]} ${from}${line}L${this.places.at(-1)[0]} ${from}Z`)
      })
    })
  },

  key(event) {
    if (event.ctrlKey || event.metaKey || event.altKey) return
    const down = this.horizontal() ? 1 : -1
    const steps = { ArrowRight: 1, ArrowLeft: -1, ArrowDown: down, ArrowUp: -down, PageUp: 10, PageDown: -10 }

    if (event.key in steps) this.show(this.index + steps[event.key])
    else if (event.key === "Home") this.show(0)
    else if (event.key === "End") this.show(this.places.length - 1)
    else if (event.key === "Enter" || event.key === " ") this.push(this.el.dataset.onSelect)
    else return
    event.preventDefault()
  },

  horizontal() {
    return this.part("plot").getAttribute("aria-orientation") === "vertical"
  },

  nearest(event) {
    const box = this.part("plot").getBoundingClientRect()
    const share = this.horizontal()
      ? (event.clientY - box.top) / box.height
      : (event.clientX - box.left) / box.width
    const far = this.places.map(([at]) => Math.abs(at - share * 10000))
    return far.indexOf(Math.min(...far))
  },

  show(index) {
    clearTimeout(this.touch)
    const moved = !this.shown || index !== this.index
    if (!this.shown) claimEscape(this.part("overlay"))
    this.shown = true
    this.index = index
    this.render()
    if (!moved || !this.el.dataset.onHover) return
    clearTimeout(this.hover)
    this.hover = setTimeout(() => this.push(this.el.dataset.onHover), 150)
  },

  hide() {
    clearTimeout(this.touch)
    clearTimeout(this.hover)
    if (!this.shown) return
    this.shown = false
    leaveLayer(this.part("overlay"))
    this.render()
  },

  render() {
    this.index = Math.max(Math.min(this.index, this.places.length - 1), 0)
    const row = this.table()[this.index]
    const [plot, overlay, tooltip] = ["plot", "overlay", "tooltip"].map((name) => this.part(name))
    // Focus can leave in the middle of a patch that empties the chart.
    if (!row || !plot) return
    const [at, ...ends] = this.places[this.index]
    const [label, ...values] = Array.from(row.cells, (cell) => cell.textContent.trim())
    const total = this.part("total")

    this.part("label").textContent = label
    const rows = [...this.parts("row"), total].filter(Boolean)
    rows.forEach((row, i) => {
      row.lastElementChild.textContent = values[i]
      row.hidden = row === total ? this.off.size > 0 : ends[i] === null
    })
    const words = rows
      .filter((row) => !row.hidden)
      .map((row) => `${row.firstElementChild.textContent.trim()}: ${row.lastElementChild.textContent}`)
    plot.setAttribute("aria-valuenow", this.index + 1)
    plot.setAttribute("aria-valuetext", `${label}. ${words.join(", ")}`)

    overlay.hidden = !this.shown
    if (!this.shown) return
    overlay.style.setProperty("--at", `${at / 100}%`)
    this.parts("dot").forEach((dot, i) => {
      dot.hidden = ends[i] === null
      dot.style.top = `${ends[i] / 100}%`
    })

    // Beside the point or the bars, on the side that has room.
    const across = this.horizontal()
    const [room, size] = across
      ? [plot.clientHeight, tooltip.offsetHeight]
      : [plot.clientWidth, tooltip.offsetWidth]
    const place = (at / 10000) * room
    const [band, bars] = ["band", "bars"].map((name) => parseFloat(plot.style.getPropertyValue(`--lui-chart-${name}`)) || 0)
    // Half of the bars, which are 3rem wide at most, and some air.
    const gap = Math.max(12, Math.min((band / 200) * room, bars * 32))
    const after = Math.max(place + gap + size <= room ? place + gap : place - gap - size, 0)
    const move = (x, y) => (tooltip.style.translate = `${x}px ${y}px`)
    const [x, y] = across ? [0, after] : [after, 0]
    move(x, y)
    // A long one goes up, to end on the screen.
    const box = tooltip.getBoundingClientRect()
    const under = Math.min(box.bottom + 8 - window.innerHeight, box.top - 8)
    if (under > 0) move(x, y - under)
  },

  push(name) {
    const event = this.table()[this.index]?.dataset.event
    if (!name || !event) return
    const [x, ...ys] = JSON.parse(event)
    const values = Object.fromEntries(this.keys.map((key, i) => [key, ys[i]]))
    this.pushEvent(name, { chart_id: this.el.id, x, values })
  },
}
