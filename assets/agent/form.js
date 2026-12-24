// For the components a person answers in: approval_card, approval_expired, agent_ask and credential_setup.

const FIELDS = "input:not([type=hidden], [type=file]), textarea, select"

const now = (c) => (c.options ? [...c.options].map((o) => o.selected) : [c.value, c.checked])
const given = (c) => (c.options ? [...c.options].map((o) => o.defaultSelected) : [c.defaultValue, c.defaultChecked])
const write = (c, state) => {
  if (c.options) state.forEach((on, i) => c.options[i] && (c.options[i].selected = on))
  else if (/^(radio|checkbox)$/.test(c.type)) c.checked = state[1]
  else c.value = state[0]
}

// A patch writes the server's copy over every field without focus. Call `hold(el)` before it and
// what it returns after it: what the person typed or picked stays, unless the server has a new value.
export const hold = (el) => {
  const kept = [...el.querySelectorAll(FIELDS)]
    .filter((c) => String(now(c)) !== String(given(c)))
    .map((c) => [c, now(c), String(given(c))])
  // A field without an id of its own can be a new element after a reconnect.
  const same = (c) => (o) => o.name === c.name && o.type === c.type && (!/^(radio|checkbox)$/.test(c.type) || o.value === c.value)
  return () =>
    kept.forEach(([was, state, value]) => {
      const c = was.isConnected ? was : [...el.querySelectorAll(FIELDS)].find(same(was))
      if (c && String(given(c)) === value) write(c, state)
    })
}

// Whether there is something to send: a field with an answer, or no field at all.
export const answered = (el) => {
  const fields = [...el.querySelectorAll(`${FIELDS}, [type=file]`)].filter((c) => c.name !== "comment" || (c.required && !c.matches(":disabled")))
  // LiveView empties a file input and keeps what was picked in `data-phx-active-refs`.
  return !fields.length || fields.some((c) => (/^(radio|checkbox)$/.test(c.type) ? c.checked : (c.value.trim() || c.dataset.phxActiveRefs) && !(c.type === "file" && c.hasAttribute("aria-invalid"))))
}

const focusOn = (el) => {
  el.focus({ preventScroll: true })
  if (document.activeElement === el) return
  el.tabIndex = -1
  el.addEventListener("blur", () => el.removeAttribute("tabindex"), { once: true })
  el.focus({ preventScroll: true })
}

// Answering often takes away the button that was just pressed. This knows whether the person was in
// `el`, and puts the focus somewhere useful instead of letting it fall to the page.
export const keepFocus = (el) => {
  let here = el.contains(document.activeElement)
  let last = here && document.activeElement
  const around = []
  for (let at = el.parentElement; at && at !== document.body; at = at.parentElement) around.push(at)
  const see = ({ target }) => (here = el.contains(target))
  const keep = ({ target }) => el.contains(target) && (last = target)
  document.addEventListener("focusin", see)
  document.addEventListener("focusin", keep)
  document.addEventListener("pointerdown", see, true)
  const lost = ({ activeElement: at } = document) => !at || at === document.body || at.disabled
  // Later, because LiveView gives the focus back to the button first, and what is in a fold can still be hidden.
  // With `now`, also away from a control that is still there.
  // A dialog around it gives the focus to its first control as soon as the one that had it is gone.
  const move = (to, now, tries = 9, gone = here && last && (!last.isConnected || !!last.closest("[hidden]"))) =>
    setTimeout(() => {
      const taken = gone && (document.activeElement === last || !el.contains(document.activeElement))
      const next = (taken || (here && (now || lost()))) && to()
      if (!next) return
      if (tries && getComputedStyle(next).visibility === "hidden") return move(to, now, tries - 1, gone)
      focusOn(next)
    }, 50)
  // What the app names with `focus_next`.
  const named = () => document.getElementById(el.dataset.focusNext)
  return {
    here: () => here,
    move,
    named,
    // The whole of it is gone.
    stop() {
      document.removeEventListener("focusin", see)
      document.removeEventListener("focusin", keep)
      document.removeEventListener("pointerdown", see, true)
      move(() => named() || around.find((at) => at.isConnected))
    },
  }
}
