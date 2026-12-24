import { calm } from "./parts.js"
import { answered, hold, keepFocus } from "./form.js"

const SLIDE = { duration: 360, easing: "cubic-bezier(0.22, 1, 0.36, 1)" }
const ROLL = { duration: 350, easing: "cubic-bezier(0.4, 0, 0.2, 1)" }
const GAP = 26 // px between two questions while they slide
const NEXT_MS = 480 // from a click on a single choice to the next question

// The page a person is on is theirs: it is kept by id, and the server never turns it.
export const LanternAgentApproval = {
  mounted() {
    this.at = 0
    this.focus = keepFocus(this.el)
    this.el.addEventListener("pointerdown", () => (this.pointer = true))
    this.el.addEventListener("keydown", () => (this.pointer = false))
    this.el.addEventListener("input", () => this.ready())
    this.el.addEventListener("click", (event) => this.click(event))
    this.el.addEventListener("submit", (event) => this.submit(event))
    this.sync()
  },
  beforeUpdate() {
    const page = this.page()
    this.restore = hold(this.el)
    this.height = page?.parentElement.offsetHeight
  },
  updated() {
    this.restore()
    const answeredHere = this.id && !this.page()
    this.sync()
    if (answeredHere && this.page()) this.slide(null, this.page(), 1, this.height)
    this.focus.move(() => (!this.part("pages")?.hidden && this.page()) || this.el)
  },
  destroyed() {
    clearTimeout(this.timer)
    this.focus.stop()
  },

  part(name) {
    return this.el.querySelector(`.lui-agent-approval-${name}`)
  },
  pages() {
    return [...(this.part("pages")?.children || [])]
  },
  page() {
    return this.pages().find((page) => page.id === this.id)
  },
  last() {
    return this.at === this.pages().length - 1
  },

  click({ target }) {
    const step = target.closest("[data-step]")?.dataset.step
    if (step === "skip" && this.last()) this.part("dismiss").click()
    else if (step) this.go(this.at + (step === "back" ? -1 : 1), /next|skip/.test(step))
    // A click on a choice says enough to go on. Arrow keys only try one, and nothing is ever sent by itself.
    else if (this.pointer && target.matches(".lui-agent-choice [type=radio]") && this.part("next") && !this.last()) {
      clearTimeout(this.timer)
      this.timer = setTimeout(() => this.go(this.at + 1, true), NEXT_MS)
    }
  },
  // Enter in a field submits the form. Before the last page it goes on instead.
  submit(event) {
    if (event.target !== this.el || this.last() || event.submitter?.matches(".lui-agent-approval-send") === false) return
    event.preventDefault()
    event.stopPropagation()
    this.go(this.at + 1, true)
  },

  go(to, focus) {
    clearTimeout(this.timer)
    this.settle()
    const [from, next] = [this.page(), this.pages()[to]]
    if (!next) return
    const height = from.parentElement.offsetHeight
    const button = document.activeElement
    const step = to - this.at
    this.id = next.id
    this.sync()
    this.slide(from, next, step, height)
    const status = this.part("pager").querySelector("[role=status]")
    status.textContent = status.dataset.text.replace("%{page}", to + 1).replace("%{total}", this.pages().length)
    if (focus || button.disabled) next.focus({ preventScroll: true })
  },

  // Shows the page with the kept id, or the one that took its place.
  sync() {
    const pages = this.pages()
    if (!pages.length) return
    const found = pages.findIndex((page) => page.id === this.id)
    this.at = found < 0 ? Math.min(this.at, pages.length - 1) : found
    this.id = pages[this.at].id
    for (const page of pages) page.hidden = page.id !== this.id && !page.hasAttribute("data-leaving")
    this.el.toggleAttribute("data-last", this.last())
    for (const button of this.el.querySelectorAll(".lui-agent-approval-pager button"))
      button.disabled = button.dataset.step === "back" ? !this.at : this.last()
    this.count(`${this.at + 1}/${pages.length}`)
    this.ready()
  },
  // `data-answered` also tells LiveView that this element is not as the server left it, so that a
  // patch with the same content comes by `beforeUpdate` as well.
  ready() {
    const ready = !!this.page() && answered(this.page())
    this.el.toggleAttribute("data-answered", ready)
    for (const name of ["next", "send"]) if (this.part(name)) this.part(name).disabled = !ready
  },

  slide(from, next, step, height) {
    const box = next.parentElement
    if (calm() || !box.animate) return
    const by = step > 0 ? height + GAP : -(next.offsetHeight + GAP)
    this.moving = [
      box.animate([{ height: `${height}px`, overflow: "clip" }, { height: `${box.offsetHeight}px`, overflow: "clip" }], SLIDE),
      next.animate([{ transform: `translateY(${by}px)`, opacity: 0 }, { transform: "none", opacity: 1 }], SLIDE),
    ]
    if (!from) return
    from.hidden = false
    from.setAttribute("data-leaving", "")
    const leave = from.animate([{ transform: "none", opacity: 1 }, { transform: `translateY(${-by}px)`, opacity: 0 }], SLIDE)
    leave.onfinish = () => {
      this.settle()
      this.sync()
    }
    this.moving.push(leave)
  },
  settle() {
    this.moving?.forEach((animation) => animation.cancel())
    this.el.querySelector("[data-leaving]")?.removeAttribute("data-leaving")
  },

  // Each digit that changes rolls: up to a higher number, down to a lower one.
  count(text) {
    const el = this.part("count")
    if (!el) return void (this.text = null)
    const was = this.text ?? el.textContent.trim()
    this.text = text
    if (was === text || calm() || !el.animate) return void (was !== text && (el.textContent = text))
    const down = parseInt(text) < parseInt(was)
    el.replaceChildren(
      ...[...text].map((digit, i) => {
        const cell = document.createElement("span")
        if (digit === was[i]) return Object.assign(cell, { textContent: digit })
        const reel = cell.appendChild(document.createElement("span"))
        for (const one of down ? [digit, was[i]] : [was[i], digit])
          reel.appendChild(document.createElement("span")).textContent = one ?? ""
        const [from, to] = down ? ["-1em", "0"] : ["0", "-1em"]
        const roll = reel.animate([{ transform: `translateY(${from})` }, { transform: `translateY(${to})` }], { ...ROLL, fill: "forwards" })
        roll.onfinish = () => cell.replaceChildren(digit)
        return cell
      }),
    )
  },
}

// One choice, or words of one's own: the one takes the other back.
export const LanternAgentChoices = {
  mounted() {
    this.limit()
    this.el.addEventListener("input", ({ target }) => {
      this.limit()
      const radios = this.el.querySelectorAll("[type=radio]")
      const other = this.el.querySelector("[type=text]")
      if (target === other && other.value) radios.forEach((radio) => (radio.checked = false))
      else if (other && target.type === "radio") other.value = ""
    })
  },
  updated() {
    this.limit()
  },
  // At the most, the others are off. Below the least, the form does not go.
  limit() {
    const { min = 0, max = Infinity } = this.el.dataset
    const boxes = [...this.el.querySelectorAll("[type=checkbox]")]
    const picked = boxes.filter((box) => box.checked).length
    for (const box of boxes) box.disabled = !box.checked && picked >= max
    boxes[0]?.setCustomValidity(picked && picked < min ? this.el.querySelector(".lui-agent-choices-hint").textContent : "")
  },
}
