// The browser half of `flow_canvas/1`: pan, zoom, moving boxes and drawing a line between two.
// No Zag here; the folder holds every hook that loads only on a page that needs it.
//
// The server renders boxes, lines and their places, and a patch may bring any of them back to
// what the server knows. So the hook keeps its own state in fields, and `paint` puts all of it
// on the page again after each patch. Places are in canvas units, with x from the start edge,
// so right-to-left differs only where the screen is read or written.

import { reopenLayers, topLayer } from "../layer.js"
import { send } from "../lazy.js"

const READABLE = 0.8 // the smallest zoom of the first view; the style sheet has the same numbers
const PHONE = 480 // up to this width it shows everything instead, to zoom in from
const [ZOOM_MIN, ZOOM_MAX] = [0.25, 2]
const [PAD, GAP] = [32, 40] // around all boxes, and between two
const TURN = { ArrowLeft: [-1, 0], ArrowRight: [1, 0], ArrowUp: [0, -1], ArrowDown: [0, 1] }

const clamp = (value, low, high) => Math.min(high, Math.max(low, value))

// ── The sums ──

/** The view after a zoom that leaves the canvas under `point` where it is. */
export const zoomAt = (view, point, zoom) => {
  const z = clamp(zoom, Math.min(ZOOM_MIN, view.z), ZOOM_MAX)
  const k = z / view.z
  return { x: point.x - (point.x - view.x) * k, y: point.y - (point.y - view.y) * k, z }
}

/** The view that shows all of `area`, or the part from `start` on when that needs less than `least`. */
export const fit = (area, size, start = area, least = READABLE) => {
  const z = clamp(Math.min(size.w / area.w, size.h / area.h), least, 1)
  const along = (origin, length, room, from) => {
    const free = room - length * z
    return (free > 0 ? free / 2 : Math.max(free, (origin - from) * z)) - origin * z
  }
  return { x: along(area.x, area.w, size.w, start.x), y: along(area.y, area.h, size.h, start.y), z }
}

/** The smallest area around the boxes, with some air. */
export const areaOf = (boxes) => {
  const x = Math.min(...boxes.map((box) => box.x)) - PAD
  const y = Math.min(...boxes.map((box) => box.y)) - PAD
  return {
    x,
    y,
    w: Math.max(...boxes.map((box) => box.x + box.w)) + PAD - x,
    h: Math.max(...boxes.map((box) => box.y + box.h)) + PAD - y,
  }
}

// From left to right becomes from top to bottom, and back.
const turn = ({ x, y, w, h }) => ({ x: y, y: x, w: h, h: w })
const turnPath = (path) => path.replace(/([-\d.]+) ([-\d.]+)/g, "$2 $1")

/**
 * A line between two boxes: `[path, x, y]`, with the place of a label of that many letters.
 * `FlowLayout.curve/4` in Elixir is the same sum.
 */
export const curve = (from, to, letters = 0, down = false) => {
  if (down) {
    // A label is as high as six letters are wide.
    const [path, x, y] = curve(turn(from), turn(to), letters && 6)
    return [turnPath(path), y, x]
  }
  const [x1, y1] = [Math.round(from.x + from.w), Math.round(from.y + from.h / 2)]
  const [x2, y2] = [Math.round(to.x) - 3, Math.round(to.y + to.h / 2)]
  const bottom = Math.round(Math.max(from.y + from.h, to.y + to.h))
  if (x2 >= x1) return [bend(x1, y1, x2, y2, Math.max(Math.round((x2 - x1) / 2), 32)), ...labelAt(x1, y1, x2, y2, letters)]
  // To the box itself: out at the side and in from below.
  if (from.x === to.x && from.y === to.y)
    return [`M${x1} ${y1}C${x1 + 56} ${y1} ${x1 - 48} ${bottom + 56} ${x1 - 48} ${bottom + 3}`, x1 - 28, bottom + 20]

  const top = Math.max(from.y, to.y)
  const between = top - Math.min(from.y + from.h, to.y + to.h)
  const y = between >= 24 ? Math.round(top - between / 2) : bottom + 12 + Math.round(Math.min((x1 - x2) / 25, 26))
  return [
    `M${x1} ${y1}C${x1 + 32} ${y1} ${x1 + 32} ${y} ${x1} ${y}L${x2} ${y}C${x2 - 32} ${y} ${x2 - 32} ${y2} ${x2} ${y2}`,
    Math.round((x1 + x2) / 2),
    y,
  ]
}

// In the middle, but on a line past other columns in the first gap, where no box covers it.
const labelAt = (x1, y1, x2, y2, letters) => {
  const part = letters ? Math.min((letters * 3.5 + 28) / Math.max(x2 - x1, 1), 0.5) : 0.5
  const t = (part * (1 + part)) / 1.5
  return [Math.round(x1 + (x2 - x1) * (1.5 * t * (1 - t) + t ** 3)), Math.round(y1 + (y2 - y1) * (3 * t ** 2 - 2 * t ** 3))]
}

const bend = (x1, y1, x2, y2, by) => `M${x1} ${y1}C${x1 + by} ${y1} ${x2 - by} ${y2} ${x2} ${y2}`

/** The line under the pointer. It never jumps, also when the pointer goes behind the box. */
export const loose = (from, point, down) => {
  if (down) return turnPath(loose(turn(from), turn(point)))
  const [x1, y1] = [from.x + from.w, from.y + from.h / 2]
  const by = clamp(Math.abs(point.x - x1) / 2, 24, 120)
  return bend(x1, y1, point.x, point.y, by)
}

/** Why a line may not go from one box to the other, or null when it may. */
export const refusal = (from, to, joined) => {
  if (from.id === to.id) return "self"
  if (!from.output || !to.accepts.includes(from.output)) return "no"
  return joined.has(keyOf(from.id, to.id)) ? "joined" : null
}

const keyOf = (from, to) => `${from}\n${to}`

/** Moves a new box along its column, or its row, until it covers none of the others. */
export const makeRoom = (box, others, row) => {
  const covers = (o) => o.x < box.x + box.w && box.x < o.x + o.w && o.y < box.y + box.h && box.y < o.y + o.h
  for (let other; (other = others.find(covers)); ) {
    if (row) box.x = other.x + other.w + GAP
    else box.y = other.y + other.h + GAP
  }
}

// ── The hook ──

const CONTROLS = "a, button, input, select, textarea, label, [contenteditable]"

export const LanternFlowCanvas = {
  mounted() {
    this.win = this.el.ownerDocument.defaultView
    this.view = null // null: the style sheet decides
    this.fitted = "first" // or "all", until somebody moves the view or a box
    this.moved = this.load()
    this.seen = new Map() // where the layout put each box when it came
    this.unsaved = new Map() // id: whether the server has been told
    this.pointers = new Map()
    this.gesture = null // the drag that is going on
    this.link = null // the line that is being drawn
    this.picked = null // the line that is selected

    this.stop = new this.win.AbortController()
    const { signal } = this.stop
    const on = (target, events, listen, options) => {
      for (const event of events.split(" ")) target.addEventListener(event, listen.bind(this), { signal, ...options })
    }
    on(this.el, "pointerdown", this.onDown)
    on(this.win, "pointermove", this.onMove)
    on(this.win, "pointerup pointercancel", this.onUp)
    on(this.el, "click", this.onClick, { capture: true })
    on(this.el, "wheel", this.onWheel, { passive: false })
    on(this.el, "gesturestart gesturechange", this.onSafariPinch, { passive: false })
    on(this.el, "touchmove", (event) => this.gesture?.live && event.cancelable && event.preventDefault(), { passive: false })
    on(this.el, "dragstart contextmenu", (event) => this.gesture && event.preventDefault())
    on(this.el, "keydown", this.onKey)
    on(this.el, "focusin", this.onFocus)
    on(this.el, "focusout", ({ relatedTarget }) => relatedTarget && this.leave(relatedTarget))
    on(this.win, "pointerdown", ({ target }) => this.leave(target), { capture: true })
    // On the window, so that a dialog around the canvas does not see an Escape meant for it.
    on(this.win, "keydown", this.onEscape, { capture: true })

    if (this.win.ResizeObserver) {
      this.observer = new this.win.ResizeObserver(() => this.fitted && this.view && !this.gesture && !this.link && this.show(this.best()))
      this.observer.observe(this.el)
    }
    this.direct()
    this.updated()
  },

  direct() {
    this.fluid = "follow" in this.el.dataset // no box or view of its own, unless people move one
    this.rtl = this.win.getComputedStyle(this.el).direction === "rtl"
    this.down = "down" in this.el.dataset
  },

  destroyed() {
    this.stop?.abort()
    this.observer?.disconnect()
    clearTimeout(this.holding)
    clearTimeout(this.calming)
    clearTimeout(this.saving)
    clearTimeout(this.quiet)
    this.win?.cancelAnimationFrame(this.panning)
  },

  beforeUpdate() {
    const { activeElement } = this.el.ownerDocument
    this.focused = this.el.contains(activeElement) && activeElement
    this.direct()
    if (this.fluid) this.part("world").toggleAttribute("data-ready", true)
    else this.view ??= this.now() // the style sheet would follow the new layout
  },

  updated() {
    const before = this.boxes
    // First everything back in place, and nothing that measures: the browser would draw the
    // places of the server, and slide from there.
    if (this.view) this.show(this.view)
    this.read()
    this.arrange()
    const { gesture } = this
    if (this.link && !this.handle(this.link.from)) this.endLink()
    if (gesture?.box && (!this.boxes.has(gesture.box) || (gesture.kind === "move" && this.fixed()))) this.endGesture()
    if (this.link && !this.boxes.has(this.link.to)) this.link.to = null
    // Until people move something themselves, the view keeps showing everything.
    if (this.fitted && this.view && !this.gesture && !this.link && changed(before, this.boxes)) this.show(this.best())
    this.paint()
    if (this.fluid) this.grow()
    reopenLayers(this.el)
    // What had the focus is gone, or is the button of another line now.
    const { focused, el: { ownerDocument: page } } = this
    const lost = () => page.activeElement === page.body
    const view = () => this.part("view").focus({ preventScroll: true })
    if (focused && lost()) focused.focus({ preventScroll: true }) // its box was moved
    if (focused && (lost() || (page.activeElement.dataset.part === "line" && !this.picked))) view()
  },

  disconnected() {
    if (this.link?.sent) this.endLink()
  },

  reconnected() {
    // What the server was told before the connection broke, it has in its places by now.
    for (const [id, told] of [...this.unsaved]) told ? this.release(id) : this.save(id)
  },

  /** People went elsewhere on the page: nothing here waits for them. */
  leave(target) {
    if (this.gesture || this.el.contains(target)) return
    if (this.link && !this.link.sent) this.endLink()
    this.pick(null)
  },

  fixed() {
    return this.el.dataset.readonly !== undefined
  },

  part(name) {
    return this.el.querySelector(`[data-part="${name}"]`)
  },

  // What the server rendered. Its places are in --x and --y; the hook writes `translate`.
  read() {
    this.lines = [...this.el.querySelectorAll("[data-source]")].map((el) => {
      const { source: from, target: to } = el.dataset
      return { el, from, to, key: keyOf(from, to) }
    })
    this.joined = new Set(this.lines.map(({ key }) => key))
    if (!this.joined.has(this.picked)) this.picked = null

    this.boxes = new Map()
    const fresh = []
    for (const el of this.el.querySelectorAll("[data-node]")) {
      const { node: id, label, output, accepts, placed } = el.dataset
      const [x, y, w, h] = ["--x", "--y", "--w", "--h"].map((name) => Number(el.style.getPropertyValue(name)))
      const box = { id, el, label, output, accepts: accepts?.split("\n") ?? [], x, y, w, h, given: { x, y }, placed: placed !== undefined }
      const moved = this.moved[id]
      if (moved) {
        moved.was ??= `${x} ${y}`
        // The server gave the box another place since: that one counts.
        if (box.placed && moved.was !== `${x} ${y}` && !this.unsaved.has(id)) delete this.moved[id]
      }
      const kept = this.moved[id] ?? (box.placed || this.fluid ? null : this.seen.get(id))
      if (kept) Object.assign(box, { x: kept.x, y: kept.y })
      else if (!box.placed && !this.fluid && this.seen.size) fresh.push(box)
      if (!fresh.includes(box)) this.boxes.set(id, box)
    }
    // The layout moves boxes for a new line or box, but people know where the old ones are.
    // So only new ones get a place: as in the layout, seen from a box they are joined to.
    for (const box of fresh) {
      const line = this.lines.find(({ from, to }) => (from === box.id && this.boxes.has(to)) || (to === box.id && this.boxes.has(from)))
      const mate = line && this.boxes.get(line.from === box.id ? line.to : line.from)
      if (mate) Object.assign(box, { x: box.x + mate.x - mate.given.x, y: box.y + mate.y - mate.given.y })
      makeRoom(box, [...this.boxes.values()], this.down)
      this.boxes.set(box.id, box)
    }
    for (const { id, placed, x, y } of this.boxes.values()) if (!placed && !this.moved[id]) this.seen.set(id, { x, y })
  },

  /** Puts every box and line where the hook has it. */
  arrange() {
    for (const box of this.boxes.values()) this.put(box)
    this.route(() => true)
  },

  // A box may be higher than the server was told.
  grow() {
    const { y, h } = this.area()
    const low = Math.max(...[...this.boxes.values()].map((box) => box.y + box.el.offsetHeight)) + PAD - y
    if (low > h) this.part("view").style.setProperty("--gh", low)
  },

  paint() {
    const { el, gesture, link } = this
    el.toggleAttribute("data-busy", !!(gesture?.live || this.calming))
    el.toggleAttribute("data-linking", !!link && !link.sent)
    if (this.view) this.show(this.view)
    for (const [id, box] of this.boxes) {
      box.el.toggleAttribute("data-held", gesture?.kind === "move" && gesture.live && gesture.box === id)
      box.el.toggleAttribute("data-from", link?.from === id)
      box.el.toggleAttribute("data-aim", !!link && link.to === id && !this.refuses(id))
      if (link && !link.sent && link.from !== id) box.el.dataset.can = !this.refuses(id)
      else delete box.el.dataset.can
    }
    const placed = this.el.dataset.onReset && this.el.querySelector("[data-placed]")
    // Somebody moved a box, or the layout has a better place for one since there are other lines.
    const untidy = [...this.boxes.values()].some(({ x, y, given }) => x !== given.x || y !== given.y)
    this.part("reset").hidden = this.fixed() || (!placed && !untidy)
    this.drawLink()
    this.drawPicked()
  },

  // ── The view ──

  /** Puts a view on the page and keeps it. Without one, the style sheet has it again. */
  show(view) {
    if (view && this.fluid) view = this.hold(view)
    this.view = view
    this.part("world").toggleAttribute("data-ready", true) // from here on it moves smoothly; the first view is just there
    const { style } = this.part("view")
    style.setProperty("--x", view && `${view.x}px`)
    style.setProperty("--y", view && `${view.y}px`)
    style.setProperty("--z", view && view.z)
  },

  /** The area the server drew, in canvas units. */
  area() {
    const { style } = this.part("view")
    const [x, y, w, h] = ["--gx", "--gy", "--gw", "--gh"].map((name) => Number(style.getPropertyValue(name)))
    return { x, y, w, h }
  },

  /** A canvas as high as its boxes is moved to its ends and no further. One that fits stays. */
  hold({ x, y, z }) {
    const [area, size] = [this.area(), this.size()]
    const within = (at, from, length, room) => {
      const over = Math.max(length * z - room, 0) / 2
      const middle = (room - length * z) / 2 - from * z
      return clamp(at, middle - over - 24, middle + over + 24)
    }
    return { x: within(x, area.x, area.w, size.w), y: within(y, area.y, area.h, size.h), z }
  },

  /** The view as it is now, also when the style sheet decides or it is still moving. */
  now() {
    const { transform } = this.win.getComputedStyle(this.part("world"))
    const { a, e, f } = new this.win.DOMMatrixReadOnly(transform)
    return { x: this.rtl ? -e : e, y: f, z: a }
  },

  best() {
    if (this.fluid && this.fitted === "first") return null
    const boxes = [...this.boxes.values()].map((box) => ({ ...box, w: box.el.offsetWidth || box.w, h: box.el.offsetHeight || box.h }))
    if (!boxes.length) return { x: 0, y: 0, z: 1 }
    const [x, y] = ["--sx", "--sy"].map((name) => Number(this.part("view").style.getPropertyValue(name)))
    const area = areaOf(boxes)
    const size = this.size()
    // All of it, however small. The least zoom only keeps the sums finite.
    if (this.fitted === "all" || size.w <= PHONE) return fit(area, size, area, 0.02)
    return fit(area, size, Object.keys(this.moved).length ? area : { x, y })
  },

  size() {
    return { w: this.part("view").clientWidth, h: this.part("view").clientHeight }
  },

  zoom(by, point) {
    const { w, h } = this.size()
    const view = this.view ?? this.now()
    this.fitted = null
    this.show(zoomAt(view, point ?? { x: w / 2, y: h / 2 }, view.z * by))
  },

  /** Without the transition for as long as a wheel turns or a finger slides. */
  busy() {
    clearTimeout(this.calming)
    this.calming = setTimeout(() => {
      this.calming = null
      this.paint()
    }, 150)
    this.el.toggleAttribute("data-busy", true)
  },

  /** Whether a place on the screen is on the canvas, and not under something else. */
  inside({ x, y }) {
    return this.part("view").contains(this.el.ownerDocument.elementFromPoint(x, y))
  },

  /** A place on the screen, in pixels from the start corner of the canvas. */
  local({ x, y }) {
    const rect = this.part("view").getBoundingClientRect()
    return { x: this.rtl ? rect.right - x : x - rect.left, y: y - rect.top }
  },

  /** The same in canvas units. */
  world(client) {
    const { x, y } = this.local(client)
    return { x: (x - this.view.x) / this.view.z, y: (y - this.view.y) / this.view.z }
  },

  /** Pans just enough to show a box or the middle of a line. */
  reveal(box) {
    const { x, y, z } = this.now()
    const size = this.size()
    const shift = (from, length, room) => (from < 16 ? 16 - from : Math.min(0, Math.max(room - 16 - from - length, 16 - from)))
    const by = { x: shift(x + box.x * z, box.w * z, size.w), y: shift(y + box.y * z, (box.el?.offsetHeight ?? box.h) * z, size.h) }
    if (!by.x && !by.y) return
    this.fitted = null
    this.show({ x: x + by.x, y: y + by.y, z })
  },

  // ── Boxes ──

  put(box) {
    const { x, y, given } = box
    box.el.style.translate = x === given.x && y === given.y ? "" : `${this.rtl ? -x : x}px ${y}px`
  },

  route(which) {
    for (const line of this.lines.filter(which)) {
      const text = line.el.querySelector("text")
      const [path, x, y] = curve(this.boxes.get(line.from), this.boxes.get(line.to), text?.textContent.length, this.down)
      for (const el of line.el.querySelectorAll("path")) el.setAttribute("d", path)
      text?.setAttribute("x", x)
      text?.setAttribute("y", y)
      Object.assign(line, { x, y, label: !!text })
    }
  },

  move(id, x, y) {
    const box = this.boxes.get(id)
    if (this.fluid) {
      const area = this.area()
      const side = Math.max(this.size().w - area.w, 0) / 2 - 8
      x = clamp(x, area.x - side, area.x + area.w + side - box.w)
      y = clamp(y, area.y + 8, area.y + area.h - 8 - (box.el.offsetHeight || box.h))
    }
    const was = this.moved[id]?.was ?? `${box.given.x} ${box.given.y}`
    Object.assign(box, { x: Math.round(x), y: Math.round(y) })
    this.moved[id] = { x: box.x, y: box.y, was }
    this.put(box)
    this.route(({ from, to }) => from === id || to === id)
    this.drawPicked()
  },

  /** After a move: keep the place on the server, or else in the browser. */
  save(id) {
    const { onMove } = this.el.dataset
    this.keep()
    const { x, y } = this.moved[id] ?? {}
    if (!onMove || x === undefined) return
    const told = this.liveSocket?.isConnected?.() !== false
    this.unsaved.set(id, told)
    if (told) this.push(onMove, { id, x, y }, () => this.moved[id]?.x === x && this.moved[id].y === y && this.release(id))
  },

  /** The server has answered a move: from now on its place counts, also when it is another. */
  release(id) {
    this.unsaved.delete(id)
    const { live, kind, box } = this.gesture ?? {}
    if (live && kind === "move" && box === id) return // held again, and saved again after that
    delete this.moved[id]
    this.refresh()
  },

  refresh() {
    this.read()
    this.arrange()
    this.paint()
  },

  keep() {
    const places = Object.entries(this.moved).map(([key, { x, y }]) => [key, { x, y }])
    this.storage((store, key) => store.setItem(key, JSON.stringify(Object.fromEntries(places))))
  },

  load() {
    const places = Object.entries(this.storage((store, key) => JSON.parse(store.getItem(key))) ?? {})
    return Object.fromEntries(places.filter(([, place]) => Number.isFinite(place?.x) && Number.isFinite(place?.y)))
  },

  storage(use) {
    const { storageKey: key, onMove } = this.el.dataset
    try {
      return key && !onMove ? use(this.win.localStorage, `lui-flow:${key}`) : null
    } catch {
      return null // blocked, full or not ours: moving still works
    }
  },

  reset() {
    this.moved = {}
    this.unsaved.clear()
    this.storage((store, key) => store.removeItem(key))
    const layout = () => {
      this.seen.clear()
      this.refresh()
      if (this.fitted) this.show(this.best())
    }
    this.fitted = "first"
    layout()
    // Without the places it kept, the server has another layout.
    if (this.el.dataset.onReset) this.push(this.el.dataset.onReset, {}, layout)
    this.part("view").focus({ preventScroll: true }) // the button is gone
  },

  // ── The line that is being drawn ──

  refuses(id) {
    return refusal(this.boxes.get(this.link.from), this.boxes.get(id), this.joined)
  },

  targets() {
    return [...this.boxes.keys()].filter((id) => !this.refuses(id)).sort((a, b) => {
      const [one, two] = [this.boxes.get(a), this.boxes.get(b)]
      return this.down ? one.y - two.y || one.x - two.x : one.x - two.x || one.y - two.y
    })
  },

  startLink(from, how = {}) {
    this.endLink()
    this.pick(null)
    this.show(this.now())
    this.link = { from, to: null, point: null, ...how }
    const { onConnectEmpty } = this.el.dataset
    if (!this.targets().length && !onConnectEmpty) {
      const text = this.words("none")
      this.link = null
      return this.say(text, 4000)
    }
    if (how.keyboard) this.say(this.words("keys") + (onConnectEmpty ? ` ${this.words("new")}` : ""))
    else if (how.tapped) this.say(this.words("to"))
    this.paint()
  },

  endLink() {
    if (!this.link) return
    this.link = null
    this.say("")
    this.paint()
  },

  /** Points the line at the box under the pointer, or at the nearest handle that takes it. */
  aim(client) {
    const { link } = this
    const inside = this.inside(client)
    link.point = inside || this.gesture ? this.world(client) : null
    let to = null
    if (inside) {
      to = this.el.ownerDocument.elementFromPoint(client.x, client.y).closest("[data-node]")?.dataset.node ?? null
      if (!to || to === link.from) {
        const away = (box) => {
          const { x, y } = this.inlet(box)
          return Math.hypot(x - link.point.x, y - link.point.y) * this.view.z
        }
        const near = this.targets().map((id) => [away(this.boxes.get(id)), id]).filter(([by]) => by < 28)
        to = near.sort(([a], [b]) => a - b)[0]?.[1] ?? to
      }
    }
    if (to === link.to) return this.drawLink()
    link.to = to
    const no = to && to !== link.from && this.refuses(to)
    if (no) this.say(this.words(no, to))
    else if (!link.tapped) this.say("")
    this.paint()
  },

  /** Where lines arrive at a box. */
  inlet({ x, y, w, h }) {
    return this.down ? { x: x + w / 2, y } : { x, y: y + h / 2 }
  },

  /** A sentence about the line, in the language of the page. */
  words(name, to, more) {
    const label = (id) => this.boxes.get(id)?.label
    const values = { from: label(this.link?.from), to: label(to), ...more }
    return (JSON.parse(this.el.dataset.words || "{}")[name] ?? "").replace(/%{(\w+)}/g, (whole, key) => values[key] ?? whole)
  },

  drawLink() {
    const { link } = this
    const draft = this.part("draft")
    const from = link && this.boxes.get(link.from)
    let path = ""
    if (from && link.to && !this.refuses(link.to)) [path] = curve(from, this.boxes.get(link.to), 0, this.down)
    else if (from && link.point) path = loose(from, link.point, this.down)
    draft.setAttribute("d", path)
  },

  /** Asks the server to join the two. The line stays until it has answered. */
  join(to) {
    const { from } = this.link
    const { onConnect, onRefuse } = this.el.dataset
    const no = this.refuses(to)
    if (!no) return this.send(onConnect, { source: from, target: to }, to)
    if (no === "self") return this.endLink()
    const text = this.words(no, to)
    if (onRefuse) this.push(onRefuse, { source: from, target: to })
    if (this.link.keyboard) return this.say(text)
    this.endLink()
    this.say(text, 4000)
  },

  /** The line ended on the empty canvas. */
  drop() {
    const { from, point } = this.link
    const { onConnectEmpty } = this.el.dataset
    if (!onConnectEmpty) return this.endLink()
    const box = this.boxes.get(from)
    // The new box has its input handle where the line ended.
    const { x, y } = point ?? this.inlet(this.down ? { ...box, y: box.y + box.h + 96 } : { ...box, x: box.x + box.w + 96 })
    const [left, up] = this.down ? [100, 0] : [0, 32] // half of a box without a size
    this.send(onConnectEmpty, { source: from, x: Math.round(x - left), y: Math.round(y - up) }, null)
  },

  send(event, payload, to) {
    const { link } = this
    if (this.liveSocket?.isConnected?.() === false) {
      this.endLink()
      return this.say(this.words("offline"), 4000)
    }
    Object.assign(link, { to, sent: true })
    this.fitted = null // a new box moves nothing on the screen
    this.say("")
    // A dialog gives the focus back to where it was: the handle, not the box.
    if (link.keyboard) this.handle(link.from)?.focus({ preventScroll: true })
    this.paint()
    this.push(event, payload, () => this.link === link && this.endLink())
  },

  handle(id) {
    return this.boxes.get(id)?.el.querySelector('[data-part="output"]')
  },

  push(event, payload, onReply = () => {}) {
    send(this, event, payload, (reply) => {
      onReply(reply)
      if (reply?.error) this.say(String(reply.error), 6000)
    })
  },

  /** The live region, which is also the note at the top of the canvas. */
  say(text, ms) {
    clearTimeout(this.quiet)
    this.part("status").textContent = text
    if (ms) this.quiet = setTimeout(() => this.say(""), ms)
  },

  select(id) {
    const { onSelect } = this.el.dataset
    if (onSelect && (id || this.el.querySelector("[data-selected]"))) this.push(onSelect, { id })
  },

  // ── The selected line ──

  pick(key) {
    if (this.picked === key) return
    this.picked = key
    this.drawPicked()
  },

  drawPicked() {
    const cut = this.part("cut")
    if (!cut) return
    for (const { el, key } of this.lines) el.toggleAttribute("data-picked", key === this.picked)
    const line = this.lines.find(({ key }) => key === this.picked)
    cut.hidden = !line
    if (!line) return
    cut.style.setProperty("--x", line.x)
    cut.style.setProperty("--y", line.y - (line.label ? 22 : 0)) // above the label
  },

  /** The button of a line in the list for screen readers. It has the focus while the line is selected. */
  entry(key) {
    return [...this.el.querySelectorAll('[data-part="line"]')].find((el) => el.value === key)
  },

  cut() {
    const { from, to, key } = this.lines.find((line) => line.key === this.picked)
    this.entry(key)?.focus({ preventScroll: true }) // the × goes away
    this.push(this.el.dataset.onDisconnect, { source: from, target: to })
  },

  // ── Pointers ──

  onDown(event) {
    const { target, pointerId, button } = event
    if (!this.part("view").contains(target) || button > 1) return
    const box = target.closest("[data-node]")?.dataset.node
    const part = target.closest(CONTROLS)?.dataset.part
    if (target.closest(CONTROLS) && part !== "box" && part !== "output") return // the caller's own

    // A palm or a second finger does not end what the first one holds.
    if (this.gesture?.live && /move|link/.test(this.gesture.kind)) return
    const at = { x: event.clientX, y: event.clientY }
    this.pointers.set(pointerId, at)
    if (this.pointers.size === 2) return this.startPinch()
    if (this.pointers.size > 2 || this.gesture) return

    const touch = event.pointerType === "touch"
    const kind = button === 1 ? "pan" : part === "output" ? "link" : box && !touch && !this.fixed() ? "move" : "pan"
    this.gesture = { kind, box, pointerId, start: at, at, slack: touch ? 8 : 4 }
    if (button === 1) event.preventDefault()
    // A finger scrolls the page or pans; held still on a box, it picks the box up.
    if (touch && box && kind === "pan" && !this.fixed())
      this.holding = setTimeout(() => {
        this.gesture.kind = "move"
        this.begin()
      }, 300)
  },

  begin() {
    const { gesture } = this
    gesture.live = true
    this.show(this.now())
    gesture.view = this.view
    gesture.from = this.world(gesture.start)
    if (gesture.kind !== "pan") this.edgePan()
    if (gesture.kind === "move") {
      this.fitted = null
      const { x, y } = this.boxes.get(gesture.box)
      Object.assign(gesture, { origin: { x, y }, was: this.moved[gesture.box] })
    }
    try {
      this.part("view").setPointerCapture?.(gesture.pointerId)
    } catch {} // the pointer has gone already
    if (gesture.kind === "link") this.startLink(gesture.box)
    this.paint()
  },

  onMove(event) {
    const at = { x: event.clientX, y: event.clientY }
    if (this.pointers.has(event.pointerId)) this.pointers.set(event.pointerId, at)
    const { gesture, link } = this
    if (gesture?.kind === "pinch") return this.pinch()
    if (gesture?.pointerId === event.pointerId) {
      gesture.at = at
      if (!gesture.live) {
        const [x, y] = [Math.abs(at.x - gesture.start.x), Math.abs(at.y - gesture.start.y)]
        if (Math.hypot(x, y) < gesture.slack) return
        clearTimeout(this.holding)
        // A finger that goes up or down scrolls the page.
        if (event.pointerType === "touch" && gesture.kind === "pan" && y > x) return this.endGesture()
        this.begin()
      }
      this.follow()
    } else if (!gesture && link?.tapped && !link.sent && event.pointerType !== "touch") this.aim(at)
  },

  follow() {
    const { kind, at, start, view, origin, from, box } = this.gesture
    if (kind === "pan") {
      this.fitted = null
      this.show({ ...view, x: view.x + (this.rtl ? start.x - at.x : at.x - start.x), y: view.y + at.y - start.y })
    } else if (kind === "link") {
      if (this.link && !this.link.sent) this.aim(at)
    } else {
      const to = this.world(at)
      this.move(box, origin.x + to.x - from.x, origin.y + to.y - from.y)
    }
  },

  /** Pans while something is held near an edge. */
  edgePan() {
    let last
    const step = (now) => {
      const { gesture } = this
      if (!gesture?.live || gesture.kind === "pan") return
      // As fast on every screen: `push` is for a sixtieth of a second.
      const frames = Math.min((now - (last ?? now)) / (1000 / 60), 6)
      last = now
      const { x, y } = this.local(gesture.at)
      const { w, h } = this.size()
      const push = (at, room) => clamp((36 - at) / 3, 0, 12) - clamp((at - room + 36) / 3, 0, 12)
      const by = { x: push(x, w), y: push(y, h) }
      if (by.x || by.y) {
        this.fitted = null
        this.show({ ...this.view, x: this.view.x + by.x * frames, y: this.view.y + by.y * frames })
        this.follow()
      }
      this.panning = this.win.requestAnimationFrame(step)
    }
    this.panning = this.win.requestAnimationFrame(step)
  },

  onUp(event) {
    this.pointers.delete(event.pointerId)
    if (this.over === event.pointerId) {
      this.over = null
      this.ignoreClick()
    }
    const { gesture } = this
    if (!gesture || (gesture.pointerId !== event.pointerId && gesture.kind !== "pinch")) return
    if (event.type === "pointercancel") return this.endGesture({ undo: true })
    const { kind, live, box, at } = gesture
    this.endGesture()
    if (!live) return
    this.ignoreClick()
    if (kind === "move") this.save(box)
    if (kind === "link" && this.link) {
      this.aim(at)
      if (this.link.to) this.join(this.link.to)
      else if (this.inside(at)) this.drop()
      else this.endLink()
    }
  },

  /** The browser sends a click after a drag. It belongs to the drag. */
  ignoreClick() {
    this.dragged = true
    setTimeout(() => (this.dragged = false))
  },

  endGesture({ undo } = {}) {
    clearTimeout(this.holding)
    this.win.cancelAnimationFrame(this.panning)
    const { gesture } = this
    this.gesture = null
    if (!gesture) return
    // Ended before the pointer went up, by Escape or a patch.
    if (gesture.live && this.pointers.has(gesture.pointerId)) this.over = gesture.pointerId
    // Settle the last move first, or it would run as an animation.
    void this.part("world").offsetWidth
    if (undo && gesture.kind === "link") this.endLink()
    if (undo && gesture.live && gesture.kind === "move" && this.boxes.has(gesture.box)) {
      this.move(gesture.box, gesture.origin.x, gesture.origin.y)
      if (!gesture.was) delete this.moved[gesture.box]
      else if (this.el.dataset.onMove && !this.unsaved.has(gesture.box)) this.release(gesture.box)
    }
    this.paint()
  },

  startPinch() {
    this.endGesture({ undo: true })
    this.show(this.now())
    this.gesture = { kind: "pinch", live: true, view: this.view, ...this.fingers() }
    this.fitted = null
    this.paint()
  },

  fingers() {
    const [a, b] = [...this.pointers.values()].map((at) => this.local(at))
    return { apart: Math.hypot(a.x - b.x, a.y - b.y) || 1, middle: { x: (a.x + b.x) / 2, y: (a.y + b.y) / 2 } }
  },

  pinch() {
    if (this.pointers.size < 2) return
    const { view, apart, middle } = this.gesture
    const now = this.fingers()
    const zoomed = zoomAt(view, middle, (view.z * now.apart) / apart)
    this.show({ ...zoomed, x: zoomed.x + now.middle.x - middle.x, y: zoomed.y + now.middle.y - middle.y })
  },

  onWheel(event) {
    if (!event.ctrlKey && !event.metaKey) return // the page scrolls
    event.preventDefault()
    this.busy()
    const lines = event.deltaMode ? 16 : 1
    this.zoom(2 ** (-clamp(event.deltaY * lines, -50, 50) / 100), this.local({ x: event.clientX, y: event.clientY }))
    if (this.gesture) Object.assign(this.gesture, { view: this.view, start: this.gesture.at })
  },

  // Safari sends these for a pinch on a trackpad, and no wheel.
  onSafariPinch(event) {
    event.preventDefault()
    if (this.pointers.size) return
    if (event.type === "gesturestart") this.pinched = this.now().z
    this.busy()
    this.zoom((this.pinched * event.scale) / (this.view ?? this.now()).z, this.local({ x: event.clientX, y: event.clientY }))
  },

  onClick(event) {
    if (this.dragged) {
      event.preventDefault()
      return event.stopPropagation()
    }
    const { target } = event
    const control = target.closest(CONTROLS)
    const part = control?.dataset.part
    const box = target.closest("[data-node]")?.dataset.node
    const { link } = this
    if (part === "zoom-in") this.zoom(1.25)
    else if (part === "zoom-out") this.zoom(0.8)
    else if (part === "fit") this.showAll()
    else if (part === "reset") this.reset()
    else if (part === "cut") this.cut()
    else if (part === "output" && link?.from === box) {
      if (link.sent) return // Enter twice: the server has not answered yet
      link.keyboard ? this.drop() : this.endLink()
    } else if (part === "output") {
      if (link && !link.sent) this.join(box)
      // `detail` is 0 when a key pressed it.
      else this.startLink(box, event.detail ? { tapped: true } : { keyboard: true })
    } else if (control && part !== "box") return // the caller's own
    else if (link && !link.sent) box ? this.join(box) : this.endLink()
    else if (this.part("view").contains(target)) {
      const line = this.el.dataset.onDisconnect && target.closest("[data-source]")
      this.pick(line ? keyOf(line.dataset.source, line.dataset.target) : null)
      if (line) this.entry(this.picked)?.focus({ preventScroll: true })
      this.select(box ?? null)
    }
  },

  showAll() {
    this.fitted = "all"
    this.show(this.best())
  },

  // ── Keys ──

  onEscape(event) {
    if (event.key !== "Escape" || event.isComposing) return
    const { gesture, link, picked } = this
    const { target } = event
    const top = topLayer()
    if (top && top !== this.el && !top.contains(this.el)) return // for the list that is open on a box
    // With the focus nowhere, or on a dialog around the canvas, an Escape is for the canvas too.
    if (gesture?.live) this.endGesture({ undo: true })
    else if (link && !link.sent && (this.el.contains(target) || target.contains?.(this.el))) {
      this.endLink()
      if (link.keyboard) this.handle(link.from)?.focus()
    } else if (picked && this.el.contains(target)) {
      this.pick(null)
      this.part("view").focus({ preventScroll: true })
    } else if (this.el.dataset.onSelect && this.el.contains(target) && this.el.querySelector("[data-selected]")) this.select(null)
    else return
    event.preventDefault()
    event.stopImmediatePropagation()
  },

  onKey(event) {
    const { target, key, shiftKey } = event
    const part = target.dataset.part
    if (event.ctrlKey || event.metaKey || event.altKey || (target.closest(".lui-flow-content") && target.closest(CONTROLS))) return
    const turn = TURN[key]
    const box = target.closest("[data-node]")?.dataset.node

    if (key === "Enter") return event.repeat && event.preventDefault() // held down, it is still one Enter
    if (this.link?.keyboard && (key === "Tab" || turn)) this.nextTarget(key === "Tab" ? !shiftKey : turn[0] + turn[1] > 0)
    else if ((key === "Delete" || key === "Backspace") && this.picked) this.cut()
    else if (turn && part === "box" && !this.fixed()) {
      const { x, y } = this.boxes.get(box)
      const by = shiftKey ? 50 : 10
      this.move(box, x + turn[0] * by * (this.rtl ? -1 : 1), y + turn[1] * by)
      this.reveal(this.boxes.get(box))
      this.paint()
      clearTimeout(this.saving)
      if (this.waiting && this.waiting !== box) this.save(this.waiting)
      this.waiting = box
      this.saving = setTimeout(() => {
        this.waiting = null
        this.save(box)
      }, 250)
    } else if (turn && (part === "view" || part === "box")) {
      const by = shiftKey ? 200 : 50
      const view = this.view ?? this.now()
      this.fitted = null
      this.show({ ...view, x: view.x - turn[0] * by * (this.rtl ? -1 : 1), y: view.y - turn[1] * by })
    } else if (key === "+" || key === "=") this.zoom(1.25)
    else if (key === "-") this.zoom(0.8)
    else if (key === "0") this.showAll()
    else return
    event.preventDefault()
  },

  nextTarget(forward) {
    const ids = this.targets()
    if (!ids.length) return
    const at = ids.indexOf(this.link.to)
    const next = ids[forward ? (at + 1) % ids.length : at <= 0 ? ids.length - 1 : at - 1]
    this.link.to = next
    this.boxes.get(next).el.querySelector('[data-part="box"]').focus({ preventScroll: true })
    this.say(this.words("target", next, { at: ids.indexOf(next) + 1, count: ids.length }))
    this.reveal(this.boxes.get(next))
    this.paint()
  },

  onFocus({ target }) {
    const { part } = target.dataset
    if (part === "line") this.pick(target.value)
    else if (part !== "cut") this.pick(null)
    const line = this.lines.find(({ key }) => key === this.picked)
    const at = this.boxes.get(target.closest("[data-node]")?.dataset.node) ?? (line && { ...line, w: 0, h: 0, el: null })
    if (at && !this.gesture && !this.link && target.matches(":focus-visible")) this.reveal(at)
  },
}

const changed = (before, after) => {
  const key = (boxes) => [...boxes.values()].map(({ id, x, y, w, h }) => [id, x, y, w, h]).join()
  return key(before) !== key(after)
}
