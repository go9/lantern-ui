// Moving items within and between lists (LanternUI.Components.Sortable), loaded with the first
// list on a page. Mouse drags are native; touch drags and the keyboard end in the same `move`.
//
// The server owns the items, so the hook never moves them. While a move waits for its answer
// the item is hidden and a copy stands where it will go. The answers take the copies away, and
// what is left is what the server rendered: also when it refused, when somebody else moved the
// same item meanwhile, and after several moves on a slow line.

const ITEM = '[data-part="item"]'
const ZONE = '[data-part="drop-zone"]'
const HOOK = '[phx-hook="LanternSortable"]'

let moves = [] // sent, oldest first: { group, ids, to, before_id, answered, hook }
let drag = null // one at a time: { hook, row, group, from, ids, height, name, held, list, before }
let gap = null // the empty place in a list, while dragging
const before = new Map() // group → look(group), from just before a patch

const all = (root, selector) => [...root.querySelectorAll(selector)]
const lists = (group) => all(document, HOOK).filter((list) => list.dataset.group === group)
const rowsIn = (list) => all(list, `${ITEM}:not([data-away])`)
const rowsOf = (group) => lists(group).flatMap(rowsIn)
const rowOf = (group, id) => rowsOf(group).find((row) => row.dataset.id === id)
const orderOf = (list) => rowsIn(list).map((row) => row.dataset.id)

// Without data-accepts a list takes from its whole group. Its own items only move with reorder.
const takes = (list, from) => {
  if (list.dataset.key === from) return list.hasAttribute("data-reorder")
  const only = list.dataset.accepts
  return only == null || only.split(" ").includes(from)
}

// Where every item is on the screen, and which one has the focus.
const look = (group) => {
  const focus = document.activeElement
  const row = focus?.closest?.(ITEM)
  return {
    at: new Map(rowsOf(group).map((r) => [r.dataset.id, r.getBoundingClientRect()])),
    focus: row && rowsOf(group).includes(row)
      ? { id: row.dataset.id, part: all(row, "*").indexOf(focus) }
      : null,
  }
}

// Runs `change`, puts the focus back on its item and lets the others slide to their new place.
const animate = (group, change) => {
  const { at, focus } = before.get(group) || look(group)
  before.delete(group)
  change()

  const active = document.activeElement
  const other = active?.closest("[data-away]") || (active?.closest(ITEM)?.dataset.id ?? focus?.id) !== focus?.id
  if (focus && (!active || active === document.body || other)) {
    const row = rowOf(group, focus.id)
    const part = row && all(row, "*")[focus.part]
    part?.focus()
    if (row && (!part || document.activeElement !== part)) row.focus()
  }

  if (window.matchMedia("(prefers-reduced-motion: reduce)").matches) return
  const rows = rowsOf(group).filter((row) => row.animate && at.has(row.dataset.id))
  rows.forEach((row) => row.luiSlide?.cancel())
  const now = rows.map((row) => row.getBoundingClientRect())
  rows.forEach((row, i) => {
    const was = at.get(row.dataset.id)
    const [x, y] = [was.left - now[i].left, was.top - now[i].top]
    if (!was.width || (!x && !y)) return
    row.luiSlide = row.animate({ transform: [`translate(${x}px, ${y}px)`, "none"] }, { duration: 180, easing: "ease-out" })
  })
}

// With an id of its own, a patch takes the node out and never turns it into another item.
let strangers = 0
const stranger = (node) => Object.assign(node, { id: `lui-sortable-${++strangers}` })

const copyOf = (row) => {
  const copy = row.cloneNode(true)
  // Ids and LiveView's own marks belong to the item alone.
  for (const el of [copy, ...all(copy, "*")]) {
    for (const { name } of [...el.attributes]) {
      if (name === "id" || name.startsWith("data-phx-")) el.removeAttribute(name)
    }
  }
  copy.dataset.standIn = ""
  return stranger(copy)
}

// Puts `nodes` in front of the item `beforeId`, or after the last one. A list with only a drop
// zone has no place for items and shows nothing.
const insert = (list, nodes, beforeId, except) => {
  const rows = rowsIn(list).filter((row) => !except.includes(row.dataset.id))
  const next = rows.find((row) => row.dataset.id === beforeId)
  const last = rows.at(-1)
  if (next) next.before(...nodes)
  else if (last) last.after(...nodes)
  else {
    const box = rowsIn(list)[0]?.parentNode || list.querySelector("ul, ol")
    if (box) box.append(...nodes)
    else if (!list.querySelector(ZONE)) list.append(...nodes)
  }
}

// Draws the open moves over what the server rendered.
const draw = (group) => {
  for (const list of lists(group)) {
    all(list, "[data-stand-in]").forEach((copy) => copy.remove())
    all(list, "[data-away]").forEach((row) => row.removeAttribute("data-away"))
  }
  for (const { group: of, ids, to, before_id } of moves) {
    const list = of === group && lists(group).find((l) => l.dataset.key === to)
    if (!list) continue
    const rows = rowsOf(group).filter((row) => ids.includes(row.dataset.id))
    const copies = ids.map((id) => rows.find((row) => row.dataset.id === id)).filter(Boolean).map(copyOf)
    insert(list, copies, before_id, ids)
    for (const row of rows) "standIn" in row.dataset ? row.remove() : (row.dataset.away = "")
  }
  mark(group)
}

const mark = (group) => {
  for (const list of lists(group)) {
    const dragging = drag?.group === group
    list.toggleAttribute("data-refuses", dragging && list.dataset.key !== drag.from && !takes(list, drag.from))
    list.toggleAttribute("data-drop-active", dragging && drag.list === list)
    for (const row of rowsIn(list)) {
      row.toggleAttribute("data-dragging", dragging && drag.ids.includes(row.dataset.id))
    }
  }
}

// A selected item takes every selected item of its group along.
const carried = (group, row) => {
  const rows = row.hasAttribute("data-selected") ? rowsOf(group).filter((r) => r.hasAttribute("data-selected")) : [row]
  return rows.map((r) => r.dataset.id)
}

const nameOf = (row, ids) => {
  const text = row.querySelector('[data-part="main"]') ?? row
  const name = row.getAttribute("aria-label") || (text.innerText ?? text.textContent).trim().split("\n")[0]
  return ids.length > 1 ? `${name} +${ids.length - 1}` : name
}

const start = (hook, row, held) => {
  const { group, key: from } = hook.el.dataset
  const ids = carried(group, row)
  const rows = rowsOf(group).filter((r) => ids.includes(r.dataset.id))
  const height = rows.reduce((sum, r) => sum + r.offsetHeight, 0)
  drag = { hook, row, group, from, ids, height, name: nameOf(row, ids), held, list: null, before: null }
  mark(group)
}

const end = () => {
  gap?.remove()
  const group = drag?.group
  gap = drag = null
  if (group != null) mark(group)
}

// The drag is over `target` at height `y`: show where the items would land.
const over = (list, target, y) => {
  if (!drag) return false
  const ok = !!list && list.dataset.group === drag.group && takes(list, drag.from)
  let next = null
  if (ok && list.hasAttribute("data-reorder") && !target.closest(ZONE)) {
    next = rowsIn(list).find((row) => {
      if (drag.ids.includes(row.dataset.id)) return false
      const box = row.getBoundingClientRect()
      return y < box.top + box.height / 2
    })?.dataset.id ?? null
  }
  if (drag.list === (ok ? list : null) && drag.before === next && (!gap || gap.isConnected)) return ok

  Object.assign(drag, { list: ok ? list : null, before: next })
  animate(drag.group, () => {
    gap?.remove()
    gap = null
    if (ok && changes(list, drag.ids, next)) {
      gap = drag.row.cloneNode(false)
      for (const { name } of [...gap.attributes]) if (!/^(class|style)$/.test(name)) gap.removeAttribute(name)
      stranger(gap).dataset.part = "gap"
      gap.setAttribute("aria-hidden", "true")
      gap.style.height = `${drag.height}px`
      insert(list, [gap], next, drag.ids)
    }
    mark(drag.group)
  })
  return ok
}

// Whether the list would look different with `ids` in front of `beforeId`.
const changes = (list, ids, beforeId) => {
  const now = orderOf(list)
  const rest = now.filter((id) => !ids.includes(id))
  const at = rest.indexOf(beforeId)
  rest.splice(at < 0 ? rest.length : at, 0, ...ids)
  return rest.join("\n") !== now.join("\n")
}

const drop = (hook) => {
  if (!drag) return
  const { group, list, ids, from, name, before: beforeId } = drag
  animate(group, () => {
    end()
    if (list && changes(list, ids, beforeId)) move(hook, list, { ids, from, to: list.dataset.key, before_id: beforeId }, name)
  })
}

const place = (group, id) => {
  const list = rowOf(group, id)?.closest(HOOK)
  return list && { list, at: orderOf(list).indexOf(id) + 1, of: rowsIn(list).length }
}

// LiveView holds back changes to a list with an event under way, so what the server says only
// shows once every move has its answer.
const settle = (group) => {
  if (!moves.every((m) => m.group !== group || m.answered)) return false
  moves = moves.filter((m) => m.group !== group)
  animate(group, () => draw(group))
  return true
}

const move = (hook, list, payload, name) => {
  // Without a connection there is no answer, and the move would be lost.
  if (hook.offline) return
  const { group } = list.dataset
  const { ids, to, before_id } = payload
  const was = place(group, ids[0])
  const sent = { group, ids, to, before_id, hook }
  moves.push(sent)
  animate(group, () => draw(group))

  const answer = () => {
    sent.answered = true
    if (moves.includes(sent) && settle(group)) say(hook.el, name, was, place(group, ids[0]), list)
  }
  const target = list.getAttribute("phx-target")
  if (target) hook.pushEventTo(target, list.dataset.event, payload, answer)
  else hook.pushEvent(list.dataset.event, payload, answer)
}

// Tells screen readers where the item is, in the words of the component.
const say = (el, name, was, is, to) => {
  const status = el.querySelector(':scope > [data-part="status"]')
  if (!status) return
  const same = is && was?.list === is.list && was.at === is.at
  const list = is?.list || to
  const words = { ...is, item: name, list: list.getAttribute("aria-label") || list.dataset.key }
  const text = status.dataset[same ? "same" : is ? "moved" : "gone"]
  status.textContent = text.replace(/%\{(\w+)\}/g, (_, key) => words[key])
}

// Touch. A finger that stays for a moment picks the item up; one that moves scrolls the page.
const HOLD = 250
const SLOP = 8
const EDGE = 48

const touch = (hook, event) => {
  const row = event.touches.length === 1 && event.target.closest(ITEM)
  if (!row || row.getAttribute("draggable") !== "true") return
  if (event.target.closest("input, textarea, select, [contenteditable]")) return
  const { target } = event
  const from = event.touches[0]
  let at = from
  let copy = null
  let frame = 0

  const hold = setTimeout(() => {
    const box = row.getBoundingClientRect()
    copy = copyOf(row)
    delete copy.dataset.standIn
    copy.dataset.part = "held"
    start(hook, row, true)
    // The top layer, so that no list cuts it off.
    copy.popover = "manual"
    Object.assign(copy.style, { left: `${box.left}px`, top: `${box.top}px`, width: `${box.width}px`, height: `${box.height}px` })
    navigator.vibrate?.(10)
    step()
  }, HOLD)

  const step = () => {
    if (!drag) return stop()
    if (!copy.isConnected) {
      ;(row.isConnected ? row.parentNode : hook.el).append(copy)
      copy.showPopover?.()
    }
    copy.style.translate = `${at.clientX - from.clientX}px ${at.clientY - from.clientY}px`
    const under = document.elementFromPoint(at.clientX, at.clientY)
    // At the edge of the screen it scrolls, once the finger has moved there.
    const by = at.clientY < EDGE ? -8 : at.clientY > window.innerHeight - EDGE ? 8 : 0
    if (by * (at.clientY - from.clientY) > SLOP) scrollable(under).scrollBy(0, by)
    // The columns of a board lie beside the screen of a phone.
    const across = at.clientX < EDGE ? -8 : at.clientX > window.innerWidth - EDGE ? 8 : 0
    if (across * (at.clientX - from.clientX) > SLOP) hook.el.closest('[data-part="columns"]')?.scrollBy(across, 0)
    over(under?.closest(HOOK), under, at.clientY)
    frame = requestAnimationFrame(step)
  }

  const onMove = (e) => {
    at = e.touches[0]
    if (!copy && Math.hypot(at.clientX - from.clientX, at.clientY - from.clientY) > SLOP) stop()
  }
  const onEnd = (e) => {
    // No click after a drag.
    if (copy && e.cancelable) e.preventDefault()
    const held = !!copy
    stop()
    if (held) e.type === "touchend" ? drop(hook) : end()
  }
  const stop = () => {
    clearTimeout(hold)
    cancelAnimationFrame(frame)
    copy?.remove()
    copy = null
    target.removeEventListener("touchmove", onMove)
    target.removeEventListener("touchend", onEnd)
    target.removeEventListener("touchcancel", onEnd)
  }
  // On the target: a patch may take it out of the page while the finger is on it.
  target.addEventListener("touchmove", onMove, { passive: false })
  target.addEventListener("touchend", onEnd)
  target.addEventListener("touchcancel", onEnd)
  hook.stopTouch = stop
}

const scrollable = (el) => {
  for (; el; el = el.parentElement) {
    if (el.scrollHeight > el.clientHeight && /auto|scroll/.test(getComputedStyle(el).overflowY)) return el
  }
  return window
}

// The same move by keyboard: Alt with Up or Down in a reorder list, with Left or Right to the
// previous or next list that takes it.
const key = (hook, event) => {
  const { el } = hook
  const row = event.target.closest(ITEM)
  if (!row || row.closest(HOOK) !== el || row.hasAttribute("data-locked")) return
  if (event.target.matches("input:not([type=checkbox]), textarea, select, [contenteditable]")) return
  if (event.altKey) {
    const by = { ArrowUp: -1, ArrowLeft: -1, ArrowDown: 1, ArrowRight: 1 }[event.key]
    if (!by) return
    event.preventDefault()
    return step(hook, row, by, /Up|Down/.test(event.key))
  }
  // The letter of another list sends it there, and does nothing else on the page.
  const { group, key: from } = el.dataset
  const to = !event.ctrlKey && !event.metaKey && lists(group).find((list) => list.dataset.shortcut === event.key)
  if (!to || to === el || !takes(to, from)) return
  event.preventDefault()
  event.stopPropagation()
  const ids = carried(group, row)
  move(hook, to, { ids, from, to: to.dataset.key, before_id: null }, nameOf(row, ids))
}

const step = (hook, row, by, inList) => {
  const { el } = hook
  const { group, key: from } = el.dataset
  const ids = carried(group, row)
  let to = el
  let beforeId = null
  if (inList) {
    if (!el.hasAttribute("data-reorder")) return
    const order = orderOf(el)
    const at = order.indexOf(row.dataset.id)
    const rest = (by < 0 ? order.slice(0, at).reverse() : order.slice(at + 1)).filter((id) => !ids.includes(id))
    if (!rest.length) return
    beforeId = (by < 0 ? rest[0] : rest[1]) ?? null
  } else {
    const every = lists(group)
    let at = every.indexOf(el) + by
    while (every[at] && !takes(every[at], from)) at += by
    to = every[at]
    if (!to) return
  }
  move(hook, to, { ids, from, to: to.dataset.key, before_id: beforeId }, nameOf(row, ids))
}

export const LanternSortable = {
  mounted() {
    const { el } = this
    this.on = {
      keydown: (e) => key(this, e),
      click: (e) => {
        const button = e.target.closest("[data-step]")
        const row = button?.closest(ITEM)
        if (row?.closest(HOOK) === el) step(this, row, +button.dataset.step, true)
      },
      dragstart: (e) => {
        const row = e.target.closest?.(ITEM)
        if (!row) return
        // A finger already holds it: the browser's own touch drag stays out.
        if (drag?.held) return e.preventDefault()
        this.stopTouch?.()
        start(this, row)
        if (!e.dataTransfer) return
        e.dataTransfer.effectAllowed = "move"
        e.dataTransfer.setData("text/plain", drag.ids.join(","))
      },
      dragover: (e) => {
        if (!drag) return
        const ok = over(el, e.target, e.clientY)
        if (ok) e.preventDefault()
        // LiveView lets every page take a drop, for uploads; "none" says that this list does not.
        if (e.dataTransfer) e.dataTransfer.dropEffect = ok ? "move" : "none"
      },
      dragleave: (e) => {
        if (!el.contains(e.relatedTarget)) over(null)
      },
      drop: (e) => {
        if (!over(el, e.target, e.clientY)) return
        e.preventDefault()
        drop(this)
      },
      dragend: end,
      touchstart: (e) => touch(this, e),
      // Must be here before the touch starts, or the browser scrolls without asking.
      touchmove: (e) => drag?.held && e.preventDefault(),
      // A long press opens a menu on some phones.
      contextmenu: (e) => drag?.held && e.preventDefault(),
    }
    for (const [name, listener] of Object.entries(this.on)) el.addEventListener(name, listener, { passive: name === "touchstart" })
  },

  beforeUpdate() {
    const { group } = this.el.dataset
    if (before.has(group)) return
    before.set(group, look(group))
    queueMicrotask(() => before.delete(group))
  },

  // LiveView calls this after the whole patch, once for each list it changed.
  updated() {
    const { group } = this.el.dataset
    if (before.has(group)) animate(group, () => draw(group))
  },

  disconnected() {
    this.offline = true
    this.forget()
  },

  reconnected() {
    this.offline = false
  },

  // No answer will come for these.
  forget() {
    if (drag?.hook === this) end()
    if (!moves.some((m) => m.hook === this)) return
    moves = moves.filter((m) => m.hook !== this)
    settle(this.el.dataset.group)
  },

  destroyed() {
    for (const [name, listener] of Object.entries(this.on || {})) this.el.removeEventListener(name, listener)
    this.stopTouch?.()
    this.forget()
  },
}
