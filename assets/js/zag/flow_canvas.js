// The browser half of `flow_canvas/1`: pan, zoom, moving boxes and drawing a line between two.
// No Zag here; the folder holds every hook that loads only on a page that needs it.
//
// The server renders boxes, lines and their places, and a patch may bring any of them back to
// what the server knows. So the hook keeps its own state in fields, and `paint` puts all of it
// on the page again after each patch. Places are in canvas units, with x from the start edge,
// so right-to-left differs only where the screen is read or written.

const READABLE = 0.8 // the smallest zoom to fit at; the style sheet has the same number
const [ZOOM_MIN, ZOOM_MAX] = [0.25, 2]
const PAD = 32
const TURN = { ArrowLeft: [-1, 0], ArrowRight: [1, 0], ArrowUp: [0, -1], ArrowDown: [0, 1] }

const clamp = (value, low, high) => Math.min(high, Math.max(low, value))

// ── The sums ──

/** The view after a zoom that leaves the canvas under `point` where it is. */
export const zoomAt = (view, point, zoom) => {
  const z = clamp(zoom, ZOOM_MIN, ZOOM_MAX)
  const k = z / view.z
  return { x: point.x - (point.x - view.x) * k, y: point.y - (point.y - view.y) * k, z }
}

/** The view that shows all of `area`, or its readable part from `start` on. */
export const fit = (area, size, start = area) => {
  const z = clamp(Math.min(size.w / area.w, size.h / area.h), READABLE, 1)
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

/** A line between two boxes: `[path, x, y]`. `FlowLayout.curve/2` in Elixir is the same sum. */
export const curve = (from, to, down) => {
  if (down) {
    const [path, x, y] = curve(turn(from), turn(to))
    return [turnPath(path), y, x]
  }
  const [x1, y1] = [Math.round(from.x + from.w), Math.round(from.y + from.h / 2)]
  const [x2, y2] = [Math.round(to.x) - 3, Math.round(to.y + to.h / 2)]
  const x = Math.round((x1 + x2) / 2)
  if (x2 >= x1) return [bend(x1, y1, x2, y2, Math.max(Math.round((x2 - x1) / 2), 32)), x, Math.round((y1 + y2) / 2)]

  const top = Math.max(from.y, to.y)
  const between = top - Math.min(from.y + from.h, to.y + to.h)
  const y = Math.round(between >= 24 ? top - between / 2 : Math.max(from.y + from.h, to.y + to.h) + 12 + Math.min((x1 - x2) / 25, 26))
  return [
    `M${x1} ${y1}C${x1 + 32} ${y1} ${x1 + 32} ${y} ${x1} ${y}L${x2} ${y}C${x2 - 32} ${y} ${x2 - 32} ${y2} ${x2} ${y2}`,
    x,
    y,
  ]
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
  if (!from.output || !to.accepts.includes(from.output)) return "cannot connect to"
  return joined(from.id, to.id) ? "is already connected to" : null
}

// ── The hook ──

const CONTROLS = "a, button, input, select, textarea, label, [contenteditable]"

export const LanternFlowCanvas = {
  mounted() {
    this.win = this.el.ownerDocument.defaultView
    this.view = null // null: the style sheet decides
    this.fitted = true // nobody has moved the view or a box yet
    this.moved = this.load()
    this.unsaved = new Set()
    this.pointers = new Map()
    this.gesture = null // the drag that is going on
    this.link = null // the line that is being drawn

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
    on(this.el, "focusout", (event) => this.link?.keyboard && event.relatedTarget && !this.el.contains(event.relatedTarget) && this.endLink())
    // On the window, so that a dialog around the canvas does not see an Escape meant for it.
    on(this.win, "keydown", this.onEscape, { capture: true })

    if (this.win.ResizeObserver) {
      this.observer = new this.win.ResizeObserver(() => this.fitted && this.view && !this.gesture && !this.link && this.show(this.best()))
      this.observer.observe(this.el)
    }
    this.updated()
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
    this.focused = this.el.contains(this.el.ownerDocument.activeElement)
  },

  updated() {
    const before = this.boxes
    this.read()
    if (this.link && !this.boxes.get(this.link.from)?.output) this.endLink()
    if (this.gesture?.box && !this.boxes.has(this.gesture.box)) this.endGesture()
    if (this.link && !this.boxes.has(this.link.to)) this.link.to = null
    // Until people move something themselves, the view keeps showing everything.
    if (this.fitted && this.view && !this.gesture && !this.link && changed(before, this.boxes)) this.view = this.best()
    this.paint()
    if (this.focused && this.el.ownerDocument.activeElement === this.el.ownerDocument.body) this.part("view").focus({ preventScroll: true })
  },

  disconnected() {
    if (this.link?.sent) this.endLink()
  },

  reconnected() {
    for (const id of this.unsaved) this.save(id)
  },

  part(name) {
    return this.el.querySelector(`[data-part="${name}"]`)
  },

  // What the server rendered. Its places are in --x and --y; the hook writes `translate`.
  read() {
    this.boxes = new Map()
    for (const el of this.el.querySelectorAll("[data-node]")) {
      const { node: id, label, output, accepts, placed } = el.dataset
      const [x, y, w, h] = ["--x", "--y", "--w", "--h"].map((name) => Number(el.style.getPropertyValue(name)))
      const box = { id, el, label, output, accepts: accepts?.split("\n") ?? [], x, y, w, h }
      const moved = this.moved[id]
      if (moved) {
        moved.was ??= `${x} ${y}`
        // The server gave the box another place since: that one counts.
        if (placed !== undefined && moved.was !== `${x} ${y}` && !this.unsaved.has(id)) delete this.moved[id]
        else Object.assign(box, { x: moved.x, y: moved.y })
      }
      this.boxes.set(id, box)
    }
    this.lines = [...this.el.querySelectorAll("[data-source]")].map((el) => ({ el, from: el.dataset.source, to: el.dataset.target }))
    this.down = "down" in this.el.dataset
    this.rtl = this.win.getComputedStyle(this.el).direction === "rtl"
  },

  paint() {
    const { el, gesture, link } = this
    el.toggleAttribute("data-busy", !!(gesture?.live || this.calming))
    el.toggleAttribute("data-linking", !!link && !link.sent)
    if (this.view) this.show(this.view)
    for (const id of Object.keys(this.moved)) if (this.boxes.has(id)) this.place(id)
    for (const [id, box] of this.boxes) {
      box.el.toggleAttribute("data-held", gesture?.kind === "move" && gesture.live && gesture.box === id)
      box.el.toggleAttribute("data-from", link?.from === id)
      box.el.toggleAttribute("data-aim", !!link && link.to === id && !this.refuses(id))
      if (link && !link.sent && link.from !== id) box.el.dataset.can = !this.refuses(id)
      else delete box.el.dataset.can
    }
    const reset = this.part("reset")
    const placed = this.el.dataset.onReset && this.el.querySelector("[data-placed]")
    reset.hidden = !placed && !Object.keys(this.moved).some((id) => this.boxes.has(id))
    this.drawLink()
  },

  // ── The view ──

  /** Puts a view on the page and keeps it. */
  show(view) {
    this.view = view
    const { style } = this.part("view")
    style.setProperty("--x", `${view.x}px`)
    style.setProperty("--y", `${view.y}px`)
    style.setProperty("--z", view.z)
  },

  /** The view as it is now, also when the style sheet decides or it is still moving. */
  now() {
    const { transform } = this.win.getComputedStyle(this.part("world"))
    const { a, e, f } = new this.win.DOMMatrixReadOnly(transform)
    return { x: this.rtl ? -e : e, y: f, z: a }
  },

  best() {
    const boxes = [...this.boxes.values()].map((box) => ({ ...box, w: box.el.offsetWidth || box.w, h: box.el.offsetHeight || box.h }))
    if (!boxes.length) return { x: 0, y: 0, z: 1 }
    const [x, y] = ["--sx", "--sy"].map((name) => Number(this.part("view").style.getPropertyValue(name)))
    const area = areaOf(boxes)
    return fit(area, this.size(), Object.keys(this.moved).length ? area : { x, y })
  },

  size() {
    return { w: this.part("view").clientWidth, h: this.part("view").clientHeight }
  },

  zoom(by, point) {
    const { w, h } = this.size()
    const view = this.view ?? this.now()
    this.fitted = false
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

  /** Pans just enough to show a box. */
  reveal(id) {
    const { x, y, z } = this.now()
    const box = this.boxes.get(id)
    const size = this.size()
    const shift = (from, length, room) => (from < 16 ? 16 - from : Math.min(0, Math.max(room - 16 - from - length, 16 - from)))
    const by = { x: shift(x + box.x * z, box.w * z, size.w), y: shift(y + box.y * z, box.el.offsetHeight * z, size.h) }
    if (!by.x && !by.y) return
    this.fitted = false
    this.show({ x: x + by.x, y: y + by.y, z })
  },

  // ── Boxes ──

  /** Draws a box and its lines where the hook has it. */
  place(id) {
    const box = this.boxes.get(id)
    box.el.style.translate = `${this.rtl ? -box.x : box.x}px ${box.y}px`
    this.route(({ from, to }) => from === id || to === id)
  },

  route(which) {
    for (const line of this.lines.filter(which)) {
      const [path, x, y] = curve(this.boxes.get(line.from), this.boxes.get(line.to), this.down)
      line.el.querySelector("path").setAttribute("d", path)
      const text = line.el.querySelector("text")
      text?.setAttribute("x", x)
      text?.setAttribute("y", y)
    }
  },

  move(id, x, y) {
    const box = this.boxes.get(id)
    const was = this.moved[id]?.was ?? `${box.x} ${box.y}`
    Object.assign(box, { x: Math.round(x), y: Math.round(y) })
    this.moved[id] = { x: box.x, y: box.y, was }
    this.place(id)
  },

  /** After a move: keep the place in the browser, on the server, or both. */
  save(id) {
    const { onMove, storageKey } = this.el.dataset
    if (storageKey) {
      const places = Object.entries(this.moved).map(([key, { x, y }]) => [key, { x, y }])
      this.storage((store, key) => store.setItem(key, JSON.stringify(Object.fromEntries(places))))
    }
    const { x, y } = this.moved[id] ?? {}
    if (!onMove || x === undefined) return
    this.unsaved.add(id)
    this.push(onMove, { id, x, y }, () => {
      const now = this.moved[id]
      if (now?.x === x && now.y === y) this.unsaved.delete(id)
    })
  },

  load() {
    const places = Object.entries(this.storage((store, key) => JSON.parse(store.getItem(key))) ?? {})
    return Object.fromEntries(places.filter(([, place]) => Number.isFinite(place?.x) && Number.isFinite(place?.y)))
  },

  storage(use) {
    const key = this.el.dataset.storageKey
    try {
      return key ? use(this.win.localStorage, `lui-flow:${key}`) : null
    } catch {
      return null // blocked, full or not ours: moving still works
    }
  },

  reset() {
    this.moved = {}
    this.unsaved.clear()
    this.storage((store, key) => store.removeItem(key))
    for (const { el } of this.boxes.values()) el.style.translate = ""
    this.read()
    this.route(() => true)
    if (this.el.dataset.onReset) this.push(this.el.dataset.onReset, {})
    this.fitted = true
    this.show(this.best())
    this.paint()
    this.part("view").focus({ preventScroll: true }) // the button is gone
  },

  // ── The line that is being drawn ──

  refuses(id) {
    const joined = (from, to) => this.lines.some((line) => line.from === from && line.to === to)
    return refusal(this.boxes.get(this.link.from), this.boxes.get(id), joined)
  },

  targets() {
    return [...this.boxes.keys()].filter((id) => !this.refuses(id)).sort((a, b) => {
      const [one, two] = [this.boxes.get(a), this.boxes.get(b)]
      return this.down ? one.y - two.y || one.x - two.x : one.x - two.x || one.y - two.y
    })
  },

  startLink(from, how = {}) {
    this.endLink()
    this.show(this.now())
    this.link = { from, to: null, point: null, ...how }
    const count = this.targets().length
    const { label } = this.boxes.get(from)
    if (!count && !this.el.dataset.onConnectEmpty) {
      this.link = null
      this.say(`Nothing here can take ${label}.`)
      return
    }
    if (how.keyboard) {
      const boxes = count === 1 ? "1 box" : `${count} boxes`
      const more = this.el.dataset.onConnectEmpty ? " Enter now for a new one." : ""
      this.say(`Connect ${label}: Tab goes through ${boxes}, Enter connects, Escape stops.${more}`)
    } else if (how.tapped) this.say(`Connect ${label} to…`)
    this.paint()
  },

  endLink() {
    if (!this.link) return
    this.link = null
    this.say("")
    this.paint()
  },

  /** Points the line at whatever is under the pointer, or near a handle that takes it. */
  aim(client) {
    const { link } = this
    link.point = this.world(client)
    const under = this.el.ownerDocument.elementFromPoint(client.x, client.y)?.closest("[data-node]")
    let to = this.el.contains(under) ? under.dataset.node : null
    if (!to || to === link.from) {
      const near = this.targets().filter((id) => {
        const { x, y } = this.entry(this.boxes.get(id))
        return Math.hypot(x - link.point.x, y - link.point.y) * this.view.z < 28
      })
      to = near[0] ?? to
    }
    if (to === link.to) return this.drawLink()
    link.to = to
    const no = to && to !== link.from && this.refuses(to)
    if (no) this.say(this.sentence(no, to))
    else if (!link.tapped) this.say("")
    this.paint()
  },

  /** Where lines arrive at a box. */
  entry({ x, y, w, h }) {
    return this.down ? { x: x + w / 2, y } : { x, y: y + h / 2 }
  },

  sentence(verb, to) {
    return `${this.boxes.get(this.link.from).label} ${verb} ${this.boxes.get(to).label}.`
  },

  drawLink() {
    const { link } = this
    const draft = this.part("draft")
    const from = link && this.boxes.get(link.from)
    let path = ""
    if (from && link.to && !this.refuses(link.to)) [path] = curve(from, this.boxes.get(link.to), this.down)
    else if (from && link.point) path = loose(from, link.point, this.down)
    draft.setAttribute("d", path)
  },

  /** Asks the server to join the two. The line stays until it has answered. */
  join(to) {
    const { from } = this.link
    const { onConnect, onRefuse } = this.el.dataset
    const no = this.refuses(to)
    if (!no && onConnect) return this.send(onConnect, { source: from, target: to }, to)
    if (no === "self") return this.endLink()
    const text = this.sentence(no ?? "cannot connect to", to)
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
    const { x, y } = point ?? this.entry(this.down ? { ...box, y: box.y + box.h + 96 } : { ...box, x: box.x + box.w + 96 })
    const [left, up] = this.down ? [100, 0] : [0, 32] // half of a box without a size
    this.send(onConnectEmpty, { source: from, x: Math.round(x - left), y: Math.round(y - up) }, null)
  },

  send(event, payload, to) {
    const { link } = this
    if (this.liveSocket?.isConnected?.() === false) {
      this.endLink()
      return this.say("Not connected. Try again in a moment.", 4000)
    }
    Object.assign(link, { to, sent: true })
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
    const target = this.el.getAttribute("phx-target")
    if (target) this.pushEventTo(target, event, payload, onReply)
    else this.pushEvent(event, payload, onReply)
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

  // ── Pointers ──

  onDown(event) {
    const { target, pointerId, button } = event
    if (!this.part("view").contains(target) || button > 1) return
    const box = target.closest("[data-node]")?.dataset.node
    const part = target.closest(CONTROLS)?.dataset.part
    if (target.closest(CONTROLS) && part !== "box" && part !== "output") return // the caller's own

    const at = { x: event.clientX, y: event.clientY }
    this.pointers.set(pointerId, at)
    if (this.pointers.size === 2) return this.startPinch()
    if (this.pointers.size > 2 || this.gesture) return

    const touch = event.pointerType === "touch"
    const kind = button === 1 ? "pan" : part === "output" ? "link" : box && !touch ? "move" : "pan"
    this.gesture = { kind, box, pointerId, start: at, at, slack: touch ? 8 : 4 }
    if (button === 1) event.preventDefault()
    // A finger scrolls the page or pans; held still on a box, it picks the box up.
    if (touch && box && kind === "pan")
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
      this.fitted = false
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
      this.fitted = false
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
    const step = () => {
      const { gesture } = this
      if (!gesture?.live || gesture.kind === "pan") return
      const { x, y } = this.local(gesture.at)
      const { w, h } = this.size()
      const push = (at, room) => clamp((36 - at) / 3, 0, 12) - clamp((at - room + 36) / 3, 0, 12)
      const by = { x: push(x, w), y: push(y, h) }
      if (by.x || by.y) {
        this.fitted = false
        this.show({ ...this.view, x: this.view.x + by.x, y: this.view.y + by.y })
        this.follow()
      }
      this.panning = this.win.requestAnimationFrame(step)
    }
    this.panning = this.win.requestAnimationFrame(step)
  },

  onUp(event) {
    this.pointers.delete(event.pointerId)
    const { gesture } = this
    if (!gesture || (gesture.pointerId !== event.pointerId && gesture.kind !== "pinch")) return
    if (event.type === "pointercancel") return this.endGesture({ undo: true })
    const { kind, live, box, at } = gesture
    this.endGesture()
    if (!live) return
    // The browser sends a click after this. It belongs to the drag.
    this.dragged = true
    setTimeout(() => (this.dragged = false))
    if (kind === "move") this.save(box)
    if (kind === "link" && this.link) {
      this.aim(at)
      const inside = this.part("view").contains(this.el.ownerDocument.elementFromPoint(at.x, at.y))
      if (this.link.to) this.join(this.link.to)
      else if (inside) this.drop()
      else this.endLink()
    }
  },

  endGesture({ undo } = {}) {
    clearTimeout(this.holding)
    this.win.cancelAnimationFrame(this.panning)
    const { gesture } = this
    this.gesture = null
    if (!gesture) return
    // Settle the last move first, or it would run as an animation.
    void this.part("world").offsetWidth
    if (undo && gesture.kind === "link") this.endLink()
    if (undo && gesture.live && gesture.kind === "move" && this.boxes.has(gesture.box)) {
      this.move(gesture.box, gesture.origin.x, gesture.origin.y)
      if (!gesture.was) delete this.moved[gesture.box]
    }
    this.paint()
  },

  startPinch() {
    this.endGesture({ undo: true })
    this.show(this.now())
    this.gesture = { kind: "pinch", live: true, view: this.view, ...this.fingers() }
    this.fitted = false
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
    else if (part === "output" && link?.from !== box) {
      if (link && !link.sent) this.join(box)
      // `detail` is 0 when a key pressed it.
      else this.startLink(box, event.detail ? { tapped: true } : { keyboard: true })
    } else if (part === "output") link.keyboard ? this.drop() : this.endLink()
    else if (control && part !== "box") return // the caller's own
    else if (link && !link.sent && box) this.join(box)
    else if (link && !link.sent) this.endLink()
    else if (this.part("view").contains(target)) this.select(box ?? null)
  },

  showAll() {
    this.fitted = true
    this.show(this.best())
  },

  // ── Keys ──

  onEscape(event) {
    if (event.key !== "Escape" || event.isComposing) return
    const { gesture, link } = this
    if (gesture?.live) this.endGesture({ undo: true })
    else if (link && !link.sent) {
      this.endLink()
      if (link.keyboard) this.handle(link.from)?.focus()
    } else if (this.el.dataset.onSelect && this.el.contains(event.target) && this.el.querySelector("[data-selected]")) this.select(null)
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

    if (this.link?.keyboard && (key === "Tab" || turn)) this.nextTarget(key === "Tab" ? !shiftKey : turn[0] + turn[1] > 0)
    else if (turn && part === "box") {
      const { x, y } = this.boxes.get(box)
      const by = shiftKey ? 50 : 10
      this.move(box, x + turn[0] * by * (this.rtl ? -1 : 1), y + turn[1] * by)
      this.reveal(box)
      this.paint()
      clearTimeout(this.saving)
      this.saving = setTimeout(() => this.save(box), 250)
    } else if (turn && part === "view") {
      const by = shiftKey ? 200 : 50
      const view = this.view ?? this.now()
      this.fitted = false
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
    this.say(`${this.boxes.get(next).label}, ${ids.indexOf(next) + 1} of ${ids.length}. Enter connects.`)
    this.reveal(next)
    this.paint()
  },

  onFocus({ target }) {
    const box = target.closest("[data-node]")?.dataset.node
    if (box && !this.gesture && !this.link && target.matches(":focus-visible")) this.reveal(box)
  },
}

const changed = (before, after) => {
  const key = (boxes) => [...boxes.values()].map(({ id, x, y, w, h }) => [id, x, y, w, h]).join()
  return key(before) !== key(after)
}
