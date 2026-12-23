// task_plan: the person opens a finished plan, and edits a proposed one. The list they edit belongs
// to the browser until they finish, so that no patch can change it.
import { calm, onEscape } from "./parts.js"

const GLIDE = 180
const EASE = "cubic-bezier(0.2, 0, 0, 1)"

export const LanternAgentTaskPlan = {
  mounted() {
    this.list = this.el.querySelector("[data-part=list]")
    this.el.addEventListener("click", (e) => this.click(e))
    this.el.addEventListener("keydown", (e) => this.key(e))
    this.list?.addEventListener("input", () => this.label())
    this.list?.addEventListener("pointerdown", (e) => this.grab(e))
    this.list?.addEventListener("pointermove", (e) => this.drag(e))
    this.list?.addEventListener("pointerup", (e) => this.drop(e))
    this.list?.addEventListener("pointercancel", (e) => this.drop(e))
  },
  beforeUpdate() {
    this.focused = this.el.contains(document.activeElement)
  },
  updated() {
    if (this.el.dataset.state !== "done") this.el.removeAttribute("data-open")
    if (this.el.dataset.state !== "proposed") this.close()
    this.keepFocus()
  },
  destroyed() {
    clearTimeout(this.held?.settle)
    this.release?.()
  },

  // The button or the field that had the focus may be gone, or on its way out.
  keepFocus() {
    const at = document.activeElement
    const gone = `${this.editing() ? "" : "[data-part=list], [data-part=add], "}li:not([data-state=waiting]) .lui-agent-plan-ask`
    if (at === document.body ? this.focused : this.el.contains(at) && at.closest(gone)) {
      ;(this.el.querySelector("[data-part=edit]") ?? this.el).focus({ preventScroll: true })
    }
  },

  editing() {
    return this.el.hasAttribute("data-editing")
  },
  click({ target }) {
    const part = target.closest("[data-part]")
    switch (part?.dataset.part) {
      case "open":
      case "fold": {
        const open = this.el.toggleAttribute("data-open")
        this.el.querySelector(`[data-part=${open ? "fold" : "open"}]`)?.focus()
        break
      }
      case "edit":
        return this.editing() ? this.finish() : this.edit()
      // This event leaves before the one of the button.
      case "run":
        return this.editing() && this.finish()
      case "add":
        return this.add()
      case "remove":
        return this.remove(part.closest("li"))
    }
  },
  key(e) {
    if (!this.editing()) return
    const row = e.target.closest("li")
    const stop = (fn) => {
      e.preventDefault()
      e.stopPropagation()
      fn()
    }
    if (e.target.matches("input")) {
      if (e.key === "Enter" && !e.isComposing) stop(() => e.target.value.trim() && this.add(row))
      else if (e.key === "Backspace" && !e.target.value) stop(() => this.remove(row))
    } else if (e.target.dataset.part === "grip" && /^Arrow(Up|Down)$/.test(e.key)) {
      stop(() => this.nudge(row, e.key === "ArrowUp" ? -1 : 1))
    }
  },

  rows() {
    return [...this.list.children].slice(1).filter((row) => !row.hasAttribute("data-leaving"))
  },
  row(id, title) {
    const row = this.list.firstElementChild.cloneNode(true)
    row.hidden = false
    if (id) row.dataset.id = id
    row.querySelector("input").value = title
    return row
  },
  edit() {
    const steps = [...this.el.querySelectorAll(".lui-agent-plan-steps > li")]
    this.list.replaceChildren(
      this.list.firstElementChild,
      ...steps.map((li) => this.row(li.dataset.id, li.querySelector("[data-part=title]").textContent.trim())),
    )
    this.label()
    this.el.toggleAttribute("data-editing", true)
    this.release = onEscape(this.el, () => this.finish())
  },
  close() {
    this.release?.()
    this.el.removeAttribute("data-editing")
    this.keepFocus()
  },
  // The list goes to the server without its empty rows. It is shown until the answer is in the page.
  finish() {
    this.land()
    this.release()
    const steps = this.rows()
      .map((row) => ({ id: row.dataset.id ?? null, title: row.querySelector("input").value.trim() }))
      .filter(({ title }) => title)
    const close = () => this.close()
    if (!steps.length) return close()
    const target = this.el.getAttribute("phx-target")
    if (target) this.pushEventTo(target, this.el.dataset.onEdit, { steps }, close)
    else this.pushEvent(this.el.dataset.onEdit, { steps }, close)
  },
  // Numbers the names that screen readers hear.
  label() {
    const rows = this.rows()
    rows.forEach((row, i) => {
      const { value } = row.querySelector("input")
      for (const el of row.children) {
        el.dataset.name ??= el.ariaLabel ?? el.getAttribute("aria-label")
        el.setAttribute("aria-label", `${el.dataset.name} ${i + 1}${el.matches("button") && value ? `: ${value}` : ""}`)
      }
      row.lastElementChild.disabled = rows.length === 1
    })
  },
  fold(row, to, done) {
    if (calm()) return done?.()
    const frames = [{ height: "0px", opacity: 0, overflow: "clip" }, { height: `${row.offsetHeight}px`, opacity: 1, overflow: "clip" }]
    const animation = row.animate(to ? frames : frames.reverse(), { duration: GLIDE, easing: EASE, fill: to ? "none" : "forwards" })
    if (done) animation.onfinish = done
  },
  add(after) {
    this.land()
    const row = this.row(null, "")
    if (after) after.after(row)
    else this.list.append(row)
    this.label()
    this.fold(row, true)
    row.querySelector("input").focus({ preventScroll: true })
  },
  remove(row) {
    this.land()
    const rows = this.rows()
    const at = rows.indexOf(row)
    if (at < 0 || rows.length === 1) return
    row.setAttribute("data-leaving", "")
    ;(rows[at - 1] ?? rows[at + 1]).querySelector("input").focus({ preventScroll: true })
    this.label()
    this.fold(row, false, () => row.remove())
  },
  move(row, to) {
    const rows = this.rows()
    if (to > rows.indexOf(row)) rows[to].after(row)
    else rows[to].before(row)
    this.label()
  },
  nudge(row, by) {
    this.land()
    const rows = this.rows()
    const to = rows.indexOf(row) + by
    if (!rows[to]) return
    this.move(row, to)
    row.firstElementChild.focus({ preventScroll: true })
    this.el.querySelector("[data-part=moved]").textContent = `${row.querySelector("input").value} ${to + 1}/${rows.length}`
  },

  // The dragged row follows the pointer, and the others glide aside.
  grab(e) {
    const grip = e.target.closest("[data-part=grip]")
    if (!grip || e.button !== 0 || (this.held && !this.held.settle)) return
    this.land()
    grip.setPointerCapture(e.pointerId)
    const row = grip.closest("li")
    const rows = this.rows()
    const from = rows.indexOf(row)
    this.held = { pointer: e.pointerId, row, rows, from, to: from, y: e.clientY }
  },
  // How far the row is from place `i`.
  offset({ row, rows, from }, i) {
    const { offsetTop, offsetHeight } = rows[i]
    return i > from ? offsetTop + offsetHeight - row.offsetTop - row.offsetHeight : offsetTop - row.offsetTop
  },
  drag(e) {
    const held = this.held
    if (held?.pointer !== e.pointerId || held.settle) return
    const { row, rows, from } = held
    // In pixels of the row, also when the page is zoomed.
    let dy = (e.clientY - held.y) / (row.getBoundingClientRect().height / row.offsetHeight || 1)
    if (!row.hasAttribute("data-dragging")) {
      if (Math.abs(dy) < 4) return
      row.setAttribute("data-dragging", "")
      for (const other of rows) if (other !== row) other.style.transition = calm() ? "none" : `translate ${GLIDE}ms ${EASE}`
    }
    const min = this.offset(held, 0)
    const max = this.offset(held, rows.length - 1)
    const middle = row.offsetTop + row.offsetHeight / 2 + Math.min(max, Math.max(min, dy))
    // It gives a little past the ends.
    const give = (over) => (over * 14) / (over + 40)
    if (dy < min) dy = min - give(min - dy)
    else if (dy > max) dy = max + give(dy - max)
    row.style.translate = `0 ${dy}px`

    const passed = (other, i) => {
      const center = other.offsetTop + other.offsetHeight / 2
      return i < from ? middle <= center : i > from && middle >= center
    }
    const before = rows.findIndex((other, i) => i < from && passed(other, i))
    held.to = before >= 0 ? before : from + rows.filter((other, i) => i > from && passed(other, i)).length
    rows.forEach((other, i) => {
      if (other === row) return
      const by = i > from && i <= held.to ? -1 : i < from && i >= held.to ? 1 : 0
      other.style.translate = by ? `0 ${by * row.offsetHeight}px` : ""
    })
  },
  drop(e) {
    const held = this.held
    if (held?.pointer !== e.pointerId || held.settle) return
    if (calm() || !held.row.hasAttribute("data-dragging")) return this.land()
    held.row.style.transition = `translate ${GLIDE}ms ${EASE}`
    held.row.style.translate = `0 ${this.offset(held, held.to)}px`
    held.settle = setTimeout(() => this.land(), GLIDE)
  },
  land() {
    const held = this.held
    if (!held) return
    clearTimeout(held.settle)
    this.held = null
    if (held.to !== held.from) this.move(held.row, held.to)
    for (const row of held.rows) {
      row.style.transition = row.style.translate = ""
      row.removeAttribute("data-dragging")
    }
  },
}
