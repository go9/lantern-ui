import { isComposing } from "../js/layer.js"
import { moveMark } from "./parts.js"

const OPTION = '[role="option"]'

// A list of choices that a field drives: it filters, the arrows move, Enter takes one. The focus
// stays in the field. A choice is a `[role="option"]` with an id; taking it is a click, so its
// `phx-click` or link works. `el` holds the options, their highlight, and what to show without any.
export class Choices {
  constructor(el, field) {
    this.el = el
    this.field = field
    el.addEventListener("pointerover", ({ target }) => {
      const option = target.closest(OPTION)
      if (option) this.point(option)
    })
    el.addEventListener("mousedown", (e) => e.target.closest(OPTION) && e.preventDefault())
  }

  shown() {
    return [...this.el.querySelectorAll(OPTION)].filter((option) => !option.hidden)
  }

  // Ids go by place unless the page gives its own, so another row can have this one after a patch.
  current() {
    const shown = this.shown()
    const same = shown.filter((option) => option.textContent === this.text)
    const mine = ({ id }) => id === this.id
    return same.find(mine) ?? same[0] ?? shown.find(mine)
  }

  // Hides what does not pass `test`. Returns the first that is left.
  filter(test) {
    this.el.querySelectorAll(OPTION).forEach((option, i) => (option.hidden = !test(option, i)))
    const [first] = this.shown()
    const empty = this.el.querySelector('[data-part="empty"]')
    if (empty) empty.hidden = first !== undefined
    return first
  }

  // Makes `option` the one that Enter takes, or none.
  point(option) {
    this.id = option?.id
    this.text = option?.textContent
    const mark = this.el.querySelector(".lui-agent-glide-mark")
    if (mark) moveMark(mark, option)
    if (option) this.field.setAttribute("aria-activedescendant", option.id)
    else this.field.removeAttribute("aria-activedescendant")
  }

  // True when the key was for the list.
  key(e) {
    const shown = this.shown()
    const step = { ArrowDown: 1, ArrowUp: -1 }[e.key]
    const current = this.current()
    // Space writes a space, unless the field is the list itself.
    const take = current && !e.shiftKey && (e.key === "Enter" || (e.key === " " && !this.field.matches("input, textarea")))
    if (isComposing(e) || !shown.length || !(step || take)) return false
    e.preventDefault()
    if (step) {
      const from = current ? shown.indexOf(current) : step > 0 ? -1 : 0
      const next = shown.at((from + step) % shown.length)
      this.point(next)
      next.scrollIntoView({ block: "nearest" })
    } else current.click()
    return true
  }
}
