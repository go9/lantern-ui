import { calm } from "./parts.js"
import { answered, hold } from "./form.js"

const EASE = "cubic-bezier(0.23, 1, 0.32, 1)"
const LEAVE_MS = 120 // `lui-agent-asks-card[data-leaving]` in agent_ask.css takes as long
const FAN_OPEN = 12 // px below the top of the front card, still in its padding
const FAN_CLOSE = 24
const lifted = (depth) => `translateY(-84px) rotate(${depth === 1 ? -3.5 : 3.5}deg) scale(0.98)`

export const LanternAgentAsk = {
  mounted() {
    this.el.addEventListener("input", () => this.ready())
    this.el.addEventListener("submit", ({ submitter }) => {
      const secret = this.el.querySelector("[type=password]")
      if (secret && submitter?.name === "action") secret.value = "" // it answers nothing, so it stays here
    })
    this.ready()
  },
  beforeUpdate() {
    this.restore = hold(this.el)
  },
  updated() {
    this.restore()
    this.ready()
  },
  // The attribute also makes LiveView call `beforeUpdate` for a patch with the same content.
  ready() {
    const ready = answered(this.el)
    this.el.toggleAttribute("data-answered", ready)
    const send = this.el.querySelector(".lui-agent-go")
    if (send) send.disabled = !ready
  },
}

// Which question is in front, and whether they are folded away, is up to the person.
export const LanternAgentAsks = {
  mounted() {
    this.deck = this.el.firstElementChild
    this.order = []
    this.el.addEventListener("click", (event) => this.click(event))
    this.el.addEventListener("keydown", (event) => {
      if (event.key !== "Escape" || event.defaultPrevented || !this.order.length || this.folded()) return
      event.preventDefault()
      this.fold(true, true)
    })
    const point = ({ clientY }) => {
      const y = clientY - (this.front()?.getBoundingClientRect().top ?? 0)
      if (y < FAN_OPEN) this.fan(true)
      else if (y > FAN_CLOSE) this.fan(false)
    }
    this.deck.addEventListener("pointerenter", point)
    this.deck.addEventListener("pointermove", point)
    this.deck.addEventListener("pointerleave", ({ pointerType }) => pointerType !== "touch" && this.fan(false))
    this.deck.addEventListener("focusin", ({ target }) => target.matches(".lui-agent-asks-front:focus-visible") && this.fan(true))
    this.deck.addEventListener("focusout", ({ target }) => target.matches(".lui-agent-asks-front") && !this.deck.matches(":hover") && this.fan(false))
    this.sync()
  },
  beforeUpdate() {
    this.focused = this.front()?.contains(document.activeElement)
  },
  // LiveView marks what leaves after this call, and before the page is drawn.
  updated() {
    queueMicrotask(() => this.sync())
  },
  destroyed() {
    clearTimeout(this.timer)
  },

  cards() {
    return [...this.deck.querySelectorAll(":scope > .lui-agent-asks-card:not([data-leaving])")]
  },
  front() {
    return this.cards().find((card) => card.id === this.order[0])
  },
  folded() {
    return this.el.hasAttribute("data-folded")
  },
  fan(open) {
    this.el.toggleAttribute("data-fanned", open)
  },

  sync() {
    if (this.timer) return // the one in front is still leaving; what is new is read after that
    const ids = this.cards().map((card) => card.id)
    const [was] = this.order
    this.order = [...this.order.filter((id) => ids.includes(id)), ...ids.filter((id) => !this.order.includes(id))]
    if (!was || was === this.order[0]) return this.place()
    this.el.setAttribute("data-changing", "")
    this.timer = setTimeout(() => {
      this.timer = null
      this.el.removeAttribute("data-changing")
      this.deck.querySelectorAll(":scope > [data-leaving]").forEach((card) => (card.hidden = true))
      this.sync()
      const front = this.front()
      if (!front) return
      if (!calm())
        front.animate?.([{ opacity: 0, transform: "translateY(-8px) scale(0.96)" }, { opacity: 1, transform: "none" }], { duration: 280, easing: EASE })
      if (this.focused) this.focus(front.firstElementChild)
    }, calm() ? 0 : LEAVE_MS)
  },
  place() {
    for (const card of this.cards()) {
      const depth = this.order.indexOf(card.id)
      card.dataset.depth = Math.min(depth, 3)
      card.firstElementChild.inert = depth > 0
    }
  },
  focus(el) {
    el?.focus({ preventScroll: true })
  },

  click({ target, detail }) {
    const byKey = detail === 0
    if (target.closest("[data-fold]")) this.fold(true, byKey)
    else if (target.closest(".lui-agent-asks-pill")) this.fold(false, byKey)
    else if (target.matches(".lui-agent-asks-front")) this.flip(target.parentElement, byKey)
  },

  // The picked card lifts clear of the stack, then the two trade places.
  flip(card, byKey) {
    const front = this.front()
    const depth = this.order.indexOf(card.id)
    if (depth < 1 || this.timer || this.lift) return
    const swap = () => {
      this.lift = null
      this.order[0] = card.id
      this.order[depth] = front.id
      this.place()
      if (byKey) this.focus(card.firstElementChild)
    }
    if (calm() || !card.animate) return swap()
    this.lift = card.animate([{ transform: getComputedStyle(card).transform }, { transform: lifted(depth) }], { duration: 140, easing: "ease-out", fill: "forwards" })
    this.lift.onfinish = ({ target }) => {
      swap()
      target.cancel()
      const drop = { duration: 240, easing: EASE }
      card.animate([{ transform: lifted(depth) }, { transform: "none" }], drop)
      front.style.transition = "none"
      const back = getComputedStyle(front).transform
      front.style.transition = ""
      front.animate([{ transform: "none" }, { transform: back }], drop)
    }
  },

  // One surface grows or shrinks between the card and the small button.
  fold(folded, byKey) {
    if (this.folded() === folded || this.timer || this.lift) return
    const [pill, card] = [this.deck.querySelector(".lui-agent-asks-pill"), this.front()]
    const [from, to] = folded ? [card, pill] : [pill, card]
    const size = (el) => ({ width: `${el.offsetWidth}px`, height: `${el.offsetHeight}px`, borderRadius: getComputedStyle(el).borderRadius })
    const start = size(from)
    this.fan(false)
    this.el.toggleAttribute("data-folded", folded)
    if (byKey) this.focus(folded ? pill : card.firstElementChild)
    if (calm() || !to.animate) return
    from.setAttribute("data-out", "")
    to.setAttribute("data-in", "")
    const morph = to.animate([start, size(to)], { duration: folded ? 180 : 280, easing: EASE })
    morph.onfinish = morph.oncancel = () => {
      from.removeAttribute("data-out")
      to.removeAttribute("data-in")
    }
  },
}
