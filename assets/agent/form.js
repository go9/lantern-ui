// For the components a person answers in: approval_card, agent_ask and credential_setup.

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
  return () => kept.forEach(([c, state, was]) => String(given(c)) === was && write(c, state))
}

// Whether there is something to send: a field with an answer, or no field at all.
export const answered = (el) => {
  const fields = [...el.querySelectorAll(`${FIELDS}, [type=file]`)]
  // LiveView empties a file input and keeps what was picked in `data-phx-active-refs`.
  return !fields.length || fields.some((c) => (/^(radio|checkbox)$/.test(c.type) ? c.checked : c.value.trim() || c.dataset.phxActiveRefs))
}
