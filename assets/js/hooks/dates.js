// ── Dates ─────────────────────────────────────────────────────────────────
//
// Days are text such as "2026-12-24": they sort and compare as text. The maths runs in UTC, so
// that no clock change can lose a day; only today() asks for the time zone of the browser.

import { send } from "../lazy.js"

const utc = (day) => new Date(`${day}T00:00Z`)
const dayText = (date) => date.toISOString().slice(0, 10)
const addDays = (day, n) => dayText(new Date(+utc(day) + n * 864e5))
const daysIn = (year, month) => new Date(Date.UTC(year, month, 0)).getUTCDate()

const addMonths = (day, n) => {
  const first = utc(day.slice(0, 8) + "01")
  first.setUTCMonth(first.getUTCMonth() + n)
  const last = daysIn(first.getUTCFullYear(), first.getUTCMonth() + 1)
  return addDays(dayText(first), Math.min(+day.slice(8), last) - 1)
}

const today = () => {
  const now = new Date()
  return dayText(new Date(now - now.getTimezoneOffset() * 6e4))
}

// The server sends the same list in `data-words` when the app has another language.
const WORDS =
  "January|February|March|April|May|June|July|August|September|October|November|December|" +
  "Sunday|Monday|Tuesday|Wednesday|Thursday|Friday|Saturday|Su|Mo|Tu|We|Th|Fr|Sa|" +
  "%B %Y|%A, %B %-d, %Y|Previous month|Next month|month|year|Today"
const FIELD_WORDS = "empty|Fill in every part, or clear the field."

const node = (tag, attrs, ...children) => {
  const el = document.createElement(tag)
  for (const name in attrs) el.setAttribute(name, attrs[name])
  el.append(...children)
  return el
}

const toggleAttr = (el, name, value) =>
  value == null || value === false ? el?.removeAttribute(name) : el?.setAttribute(name, value)

// `cal` holds the days, `day` is the one Tab goes to (its month is on show), `value` the picked
// one. The calendar of a period (`data-range`) has a second month, which CSS shows when there is
// room. `first` is the first day of the first month.
export const LanternCalendar = {
  mounted() {
    this.cal = this.el
    this.listen()
    this.updated()
  },

  // A patch puts the server's copy back. Follow the value or month that changed, keep the rest.
  updated() {
    const { value, month } = this.cal.dataset
    const old = this.server || {}
    this.server = { value, month }
    if (month !== old.month) this.day = month
    // The day that was picked here and comes back is no news: people may have paged on.
    if (value !== old.value && value !== this.value) {
      this.value = value
      if (value && (month === old.month || month?.slice(0, 7) === value.slice(0, 7))) this.day = value
    }
    this.go(this.day || today())
  },

  listen() {
    this.cal.addEventListener("click", (e) => {
      const button = e.target.closest("button")
      const { date, part } = button?.dataset || {}
      if (date) this.pick(date)
      else if (part === "today") this.pick(today())
      else if (part) {
        this.page(part === "prev" ? -1 : 1)
        if (button.disabled) this.go(this.day, true) // the end: keep the focus in the calendar
      }
    })
    for (const type of ["input", "change"])
      this.cal.addEventListener(type, (e) => {
        e.stopPropagation() // a form around it hears about the picked day only
        if (type === "input") return
        const [month, year] = this.lists().map((list) => +list.value)
        const [oldYear, oldMonth] = this.first.split("-")
        this.page((year - oldYear) * 12 + month - oldMonth)
      })
    this.cal.addEventListener("keydown", (e) => {
      const { date } = e.target.dataset
      if (!date) return
      const months = { PageUp: -1, PageDown: 1 }[e.key]
      const column = this.weekday(date)
      const days = { ArrowLeft: -1, ArrowRight: 1, ArrowUp: -7, ArrowDown: 7, Home: -column, End: 6 - column }[e.key]
      if (months == null && days == null) return
      e.preventDefault()
      this.go(months ? addMonths(date, e.shiftKey ? months * 12 : months) : addDays(date, days), true)
    })
  },

  pick(day) {
    this.value = day
    this.go(day, true)
    this.el.dispatchEvent(new CustomEvent("lantern:change", { bubbles: true, detail: { value: day } }))
    const { onChange } = this.el.dataset
    if (onChange) send(this, onChange, { id: this.el.id, value: day })
  },

  // Word `i` of WORDS, or a day written like the pattern that this word is.
  word(i, day) {
    const words = (this.cal.dataset.words || WORDS).split("|")
    if (!day) return words[i]
    const [year, month, date] = day.split("-").map(Number)
    const parts = { A: words[12 + utc(day).getUTCDay()], B: words[month - 1], Y: year, m: month, d: date }
    return words[i].replace(/%-?(\w)/g, (_, key) => parts[key])
  },

  // 0 for the first column.
  weekday(day) {
    return (utc(day).getUTCDay() - (this.cal.dataset.weekStart || 0) + 7) % 7
  },

  page(months) {
    this.first = addMonths(this.first, months)
    this.go(addMonths(this.day, months))
  },

  // The lists of months and years.
  lists() {
    return [...this.cal.querySelectorAll("select")]
  },

  // The day, or the nearest one that may be picked.
  nearest(day) {
    const { min, max } = this.cal.dataset
    return min && day < min ? min : max && day > max ? max : day
  },

  // Shows the month of `day`, or of the nearest day that may be picked.
  go(day, focus) {
    this.day = day = this.nearest(day)
    if (!this.cal.firstElementChild) this.build()

    const { min, max, weekStart = 0, range } = this.cal.dataset
    const grids = [...this.cal.querySelectorAll("[role=grid]")]
    const more = grids[1]?.offsetParent ? 1 : 0
    const month = day.slice(0, 8) + "01"
    if (!this.first || month < this.first) this.first = month
    else if (month > addMonths(this.first, more)) this.first = addMonths(month, -more)
    const { first } = this
    const now = today()
    const part = (name) => this.cal.querySelector(`[data-part="${name}"]`)
    this.cal.querySelector("[aria-live]").textContent = this.word(26, first)
    toggleAttr(part("prev"), "disabled", first <= min)
    toggleAttr(part("next"), "disabled", addMonths(first, more + 1) > max)
    toggleAttr(part("today"), "disabled", this.nearest(now) !== now)
    this.fillLists(first, now)
    this.cal.querySelectorAll(".lui-cal-wd").forEach((el, i) => {
      el.textContent = this.word(19 + ((i + +weekStart) % 7))
    })
    grids.forEach((grid, n) => {
      const first = addMonths(this.first, n)
      const start = addDays(first, -this.weekday(first))
      const title = this.word(26, first)
      grid.setAttribute("aria-label", title)
      if (n) this.cal.querySelectorAll(".lui-cal-title")[n].textContent = title
      grid.querySelectorAll(".lui-cal-day").forEach((el, i) => {
        const date = addDays(start, i)
        const outside = date.slice(0, 7) !== first.slice(0, 7)
        el.textContent = +date.slice(8)
        el.dataset.date = date
        // With two months a day would be there twice.
        el.hidden = outside && range != null
        el.disabled = this.nearest(date) !== date
        el.tabIndex = date === day && !el.hidden ? 0 : -1
        el.setAttribute("aria-label", this.word(27, date))
        toggleAttr(el, "data-outside", outside ? "" : null)
        toggleAttr(el, "aria-current", date === now && "date")
        if (focus && el.tabIndex === 0) el.focus()
      })
    })
    this.mark(day)
  },

  // The picked day, or the days of a period. While its last day is not picked: up to `day`.
  mark(day) {
    const [from, to] = this.start ? [this.start, day].sort() : this.period || [this.value, this.value]
    this.cal.querySelectorAll(".lui-cal-day").forEach((el) => {
      const { date } = el.dataset
      const inside = from && date >= from && date <= (to || from)
      toggleAttr(el, "aria-selected", inside && "true")
      toggleAttr(el, "data-between", inside && date !== from && date !== to && "")
    })
  },

  // The months, and the years between the limits or a hundred each way.
  fillLists(first, now) {
    const [months, years] = this.lists()
    const [year, month] = first.split("-").map(Number)
    const from = Math.min(year, +(this.cal.dataset.min || now).slice(0, 4) - (this.cal.dataset.min ? 0 : 100))
    const to = Math.max(year, +(this.cal.dataset.max || now).slice(0, 4) + (this.cal.dataset.max ? 0 : 100))
    const option = (value, text) => node("option", { value }, text)
    if (years.length !== to - from + 1 || +years.options[0].value !== from)
      years.replaceChildren(...Array.from({ length: to - from + 1 }, (_, i) => option(from + i, from + i)))
    if (months.length !== 12) months.replaceChildren(...Array.from({ length: 12 }, (_, i) => option(i + 1, this.word(i))))
    for (const el of months.options) {
      const at = `${first.slice(0, 5)}${el.value.padStart(2, "0")}-01`
      el.disabled = this.nearest(at).slice(0, 7) !== at.slice(0, 7)
    }
    months.value = month
    years.value = year
  },

  // The same markup as calendar/1, for a picker.
  build() {
    const button = (attrs, ...text) => node("button", { type: "button", ...attrs }, ...text)
    const seven = (make) => Array.from({ length: 7 }, make)
    const range = this.cal.dataset.range != null
    this.cal.append(
      node(
        "div",
        { class: "lui-cal-head" },
        button({ class: "lui-cal-nav", "data-part": "prev", "aria-label": this.word(28) }),
        node(
          "span",
          { class: "lui-cal-title" },
          node("span", {}, node("select", { "data-part": "month", "aria-label": this.word(30) })),
          node("span", {}, node("select", { "data-part": "year", "aria-label": this.word(31) }))
        ),
        range ? node("span", { class: "lui-cal-title" }) : "",
        node("span", { class: "lui-sr-only", "aria-live": "polite" }),
        button({ class: "lui-cal-nav", "data-part": "next", "aria-label": this.word(29) })
      ),
      ...(range ? [1, 2] : [1]).map(() =>
        node(
          "div",
          { role: "grid", class: "lui-cal-grid" },
          ...seven((_, week) =>
            node(
              "div",
              { role: "row", class: "lui-cal-row" },
              ...seven(() =>
                week
                  ? button({ role: "gridcell", class: "lui-cal-day" })
                  : node("span", { role: "columnheader", class: "lui-cal-wd" })
              )
            )
          )
        )
      )
    )
    if (range) return
    this.cal.append(
      button({ class: "lui-btn", "data-variant": "ghost", "data-color": "primary", "data-size": "sm", "data-part": "today" }, this.word(32))
    )
  },
}

// ── Date and time field ───────────────────────────────────────────────────
//
// Each part is an input without a name. The input that has the name holds the value, and fires
// `input` and `change` when an edit is finished, so LiveView treats it like any other input.

// Smallest, largest, digits. A clock without AM and PM has hours from 0 to 23.
const DATE_PARTS = {
  month: [1, 12, 2],
  day: [1, 31, 2],
  year: [1, 9999, 4],
  hour: [1, 12, 2],
  minute: [0, 59, 2],
  second: [0, 59, 2],
  millisecond: [0, 999, 3],
  meridiem: [0, 1, 2],
}

// Hour 14 on a clock of twelve hours, or as it is.
const onClock = (hour, twelve) =>
  twelve ? { hour: String(hour % 12 || 12).padStart(2, "0"), meridiem: hour < 12 ? "AM" : "PM" } : { hour }

const parseValue = (text, twelve) => {
  const [, year, month, day, h, minute, second, fraction] =
    /^(?:(\d{4})-(\d\d)-(\d\d))?[T ]?(?:(\d\d):(\d\d)(?::(\d\d)(?:\.(\d{1,3}))?)?)?/.exec(text)
  const time = h && { minute, second, millisecond: fraction?.padEnd(3, "0"), ...onClock(h, twelve) }
  return { year, month, day, ...time }
}

export const LanternDatetimeField = {
  mounted() {
    this.input = this.el.querySelector("input")
    this.el.addEventListener("beforeinput", (e) => this.filter(e))
    for (const type of ["input", "change"])
      this.el.addEventListener(type, (e) => {
        if (e.target === this.input) return
        e.stopPropagation() // the form hears about the value, not about the parts
        if (type === "input") this.type(e.target)
      })
    this.el.addEventListener("keydown", (e) => this.key(e))
    this.el.addEventListener("paste", (e) => this.paste(e))
    this.el.addEventListener("focusin", ({ target }) => {
      // The label, a failed validation and JS.focus all lead here.
      if (target === this.input) (this.parts().find((part) => !part.value) || this.parts()[0]).focus()
      if (!target.dataset.key) return
      this.at = target.dataset.key
      if (this.at === "hour") this.digits = ""
      target.select()
      this.show()
    })
    this.el.addEventListener("focusout", (e) => {
      if (this.typing) this.commit()
      if (this.el.contains(e.relatedTarget)) return
      this.settle()
      this.input.dispatchEvent(new Event("blur")) // phx-debounce="blur" waits for this
    })
    this.el.addEventListener("click", ({ target }) => {
      if (target.closest('[data-part="clear"]')) {
        this.commit({})
        this.parts()[0].focus()
      } else if (target.dataset.key) {
        if (this.typing) this.commit()
        this.digits = ""
        target.select()
      } else if (!target.closest("button")) this.input.focus()
    })
    this.el.addEventListener("lantern:set-date", (e) => {
      const { year, month, day } = parseValue(e.detail.value)
      const values = { ...this.values, year, month, day }
      if (this.el.dataset.mode === "datetime" && !values.hour) Object.assign(values, onClock("00", this.twelve))
      if (values.hour) values.minute ||= "00"
      this.commit(values)
    })
    // The browser resets the inputs after this event.
    this.form = this.input.form
    this.onReset = () => {
      this.server = this.value = null
      setTimeout(() => this.updated())
    }
    this.form?.addEventListener("reset", this.onReset)
    // LiveView patches an input that waited for its own answer without calling updated().
    // It also moves the input out when a hidden one takes over its id. There a write to `value` changes
    // the attribute, so the answer would be a new change, for ever.
    this.watch = new MutationObserver(() => this.el.contains(this.input) && this.updated())
    this.watch.observe(this.input, { attributeFilter: ["value"] })
    this.updated()
  },

  destroyed() {
    this.watch.disconnect()
    this.form?.removeEventListener("reset", this.onReset)
  },

  // A patch puts the server's copy back. Follow a value that changed, else keep the edits. A value
  // that comes back as it was sent is no change: "" for a half-filled date keeps the other parts.
  updated() {
    const server = this.input.defaultValue
    const twelve = !!this.el.querySelector('[data-key="meridiem"]')
    if ((server !== this.server && server !== this.value) || twelve !== this.twelve) {
      this.value = server
      this.values = parseValue(server, twelve)
    }
    this.twelve = twelve
    this.server = server
    this.show()
  },

  parts() {
    return [...this.el.querySelectorAll("[data-key]")]
  },

  dateKeys() {
    return this.parts().map((part) => part.dataset.key).filter((key) => /month|day|year/.test(key))
  },

  part() {
    return this.parts().find((part) => part.dataset.key === this.at)
  },

  // The first digit replaces the whole part, and Backspace empties it, wherever a second click
  // put the caret. In "1/5/2026" and "8:45" a separator ends a part that is being typed.
  filter(e) {
    const part = e.target
    const erase = /^delete/.test(e.inputType)
    const digits = /^\d+$/.test(e.data)
    const fits = part.dataset.key === "meridiem" ? /^[ap]/i.test(e.data) : digits
    this.digits = digits ? this.digits + e.data : ""
    if (erase || (fits && !this.typing)) part.value = ""
    if (fits || (e.data == null && !erase)) return
    e.preventDefault()
    if (erase) this.type(part)
    else if (this.typing) this.move(1)
    else if (digits) this.late()
  },

  // "2030" on a clock of twelve hours: 2:03 so far, and here comes the last digit.
  late() {
    const [, hour, minute, second, millisecond] =
      /^(2[0-3])([0-5]\d)(?:([0-5]\d)(\d{3})?)?$/.exec(this.digits) || []
    if (hour) this.commit({ ...this.values, hour, minute, second, millisecond })
  },

  // Takes "2027-03-15T14:30", the format on show, and both without separators. Text that is no
  // date changes nothing.
  paste(e) {
    if (!e.target.dataset.key) return
    e.preventDefault()
    let text = e.clipboardData.getData("text").trim().replace(/(Z|[+-]\d\d:\d\d)$/, "")
    const { key } = e.target.dataset
    const { mode } = this.el.dataset
    // "14:30" is a time in a field that also has a date, and so is "1430" at its hour.
    const time = mode === "time" || (mode !== "date" && (/^\d\d?:/.test(text) || (key === "hour" && /^\d{3,4}$/.test(text))))
    if (time) text = text.replace(/^\d{4}-\d\d-\d\d\D/, "")
    let groups = text.match(/\d+/g) || []
    const date = groups[0]?.length === 4 ? ["year", "month", "day"] : this.dateKeys()
    const keys = [...(time ? [] : date), "hour", "minute", "second", "millisecond"]
    const enough = time ? 2 : 3

    if (groups.length === 1 && text.length > (time ? 2 : 4)) {
      let at = 0
      groups = keys.map((key) => text.slice(at, (at += DATE_PARTS[key][2]))).filter(Boolean)
    }
    if (groups.length < enough) {
      if (!/^\d+$/.test(text)) return
      e.target.value = text // one part
      return this.type(e.target)
    }

    const values = {}
    keys.slice(0, mode === "date" ? 3 : groups.length).forEach((key, i) => (values[key] = groups[i]))
    if (values.year?.length === 2) values.year = `20${values.year}`
    if (values.hour) {
      const [, half] = /([ap])\.?m/i.exec(text) || []
      if (half) values.hour = String((values.hour % 12) + (/p/i.test(half) ? 12 : 0))
      values.minute ||= "00"
      values.second ||= "00"
      values.millisecond = (values.millisecond || "").padEnd(3, "0").slice(0, 3)
    }
    for (const key in values) {
      const [min, max] = key === "hour" ? [0, 23] : DATE_PARTS[key]
      if (!(values[key] >= min && values[key] <= max)) return
    }
    if (values.day > daysIn(+values.year, +values.month)) return
    if (values.hour) Object.assign(values, onClock(values.hour, this.twelve))
    this.commit({ ...this.values, ...values })
    e.target.select()
  },

  // Smallest, largest and digits of a part.
  limits(key) {
    return key === "hour" && !this.twelve ? [0, 23, 2] : DATE_PARTS[key]
  },

  type(part) {
    const { key } = part.dataset
    const [, max, size] = this.limits(key)
    let text = part.value
    this.typing = true
    if (key === "meridiem") {
      text = text && (/^p/i.test(text) ? "PM" : "AM")
    } else {
      text = text.replace(/\D/g, "").slice(0, size)
      // 14 is an hour on both clocks.
      if (+text > (key === "hour" ? 23 : max)) {
        // "39" is 3:09. A month of 13 starts again with the 3.
        const next = this.parts()[this.parts().indexOf(part) + 1]
        if (next?.dataset.key === "minute") {
          part.value = text[0]
          this.move(1)
          next.value = text[1]
          return this.type(next)
        }
        text = text.slice(-1)
      }
    }
    part.value = text
    // Go on when no other digit can follow.
    if (!text) this.commit()
    else if (text.length === size || text * 10 > max) this.move(1)
  },

  key(e) {
    const { key } = e.target.dataset
    if (!key || e.altKey) return

    const step = { ArrowUp: 1, ArrowDown: -1 }[e.key]
    const move = { ArrowRight: 1, ArrowLeft: -1 }[e.key]
    if (e.key === "Enter") return this.settle()
    const end = key !== "year" && /^(Home|End)$/.test(e.key) // a year has no first or last
    const back = e.key === "Backspace" && !e.target.value
    if (!step && !move && !back && !end) return
    this.digits = ""
    e.preventDefault()
    if (back) return this.move(-1)
    if (move) return this.move(move)

    const [min, max] = this.limits(key)
    const top = key === "day" ? this.lastDay() : max
    const text = e.target.value
    let next
    if (end) next = e.key === "Home" ? min : top
    else if (key === "meridiem") next = +(text === "AM")
    else if (text) next = ((+text - min + step + top - min + 1) % (top - min + 1)) + min
    else next = key === "year" ? new Date().getFullYear() : step > 0 ? min : max
    this.commit({ ...this.values, [key]: key === "meridiem" ? ["AM", "PM"][next] : String(next) })
    e.target.select()
  },

  lastDay() {
    return daysIn(+this.values.year || 2000, +this.values.month || 1)
  },

  // The day, or the last one of a shorter month.
  realDay() {
    const last = this.lastDay()
    return this.values.day > last ? String(last) : this.values.day
  },

  move(by) {
    if (this.typing) this.commit()
    const parts = this.parts()
    const part = this.part()
    const next = parts[parts.indexOf(part) + by]
    if (next) next.focus()
    else part.select()
  },

  // Before the form is sent or the field is left: no 29 may wait for its leap year any longer.
  settle() {
    if (this.typing) this.commit()
    if (this.values.day !== this.realDay()) this.commit({ ...this.values })
  },

  // Takes over the typed part, or `values`, and tells the form when the value is another one.
  commit(values) {
    const typed = !values
    values ||= { ...this.values, [this.at]: this.part().value }
    this.typing = false
    if (this.twelve && values.hour && !(values.hour > 0 && values.hour < 13)) Object.assign(values, onClock(values.hour, true))
    for (const key in values) {
      const [min, max, size] = this.limits(key)
      if (!values[key] || key === "meridiem") continue
      let n = Math.min(Math.max(+values[key], min), max)
      if (key === "year" && n < 100) n += 2000
      values[key] = String(n).padStart(size, "0")
    }
    this.values = values
    // A typed 29 may come before its leap year, so the day waits for the last part of the date,
    // and so does the form.
    if (!typed || !this.dateKeys().slice(0, -1).includes(this.at)) values.day = this.realDay()
    // A typed 12:30 is after noon, a typed 8:45 before it.
    if (this.twelve && values.hour && !values.meridiem) values.meridiem = values.hour === "12" ? "PM" : "AM"

    const value = values.day === this.realDay() ? this.text() : this.value
    const changed = value !== this.value
    this.value = value
    this.show()
    if (!changed) return
    this.input.dispatchEvent(new Event("input", { bubbles: true }))
    this.input.dispatchEvent(new Event("change", { bubbles: true }))
    this.el.dispatchEvent(new CustomEvent("lantern:change", { bubbles: true, detail: { value: value || null } }))
  },

  // The value for the form, or "" while a part is missing.
  text() {
    const { year, month, day, hour, minute, second, millisecond, meridiem } = this.values
    const { mode } = this.el.dataset
    const h = this.twelve ? String((hour % 12) + (meridiem === "PM" ? 12 : 0)).padStart(2, "0") : hour
    const date = year && month && day && `${year}-${month}-${day}`
    const time = hour && minute && `${h}:${minute}:${second || "00"}.${millisecond || "000"}`
    if (mode === "date") return date || ""
    if (mode === "time") return time || ""
    return date && time ? `${date}T${time}` : ""
  },

  show() {
    this.input.value = this.value
    // A half-filled field must not be saved as empty.
    const parts = this.parts()
    const half = !this.value && parts.some((part) => this.values[part.dataset.key])
    const [empty, incomplete] = (this.el.dataset.words || FIELD_WORDS).split("|")
    this.input.setCustomValidity(half ? incomplete : "")
    if (!this.part()) this.at = parts[0].dataset.key
    for (const part of parts) {
      const { key } = part.dataset
      const text = this.values[key] || ""
      if (!this.typing || key !== this.at) part.value = text
      part.tabIndex = key === this.at ? 0 : -1
      if (key !== "meridiem") part.inputMode = "numeric"
      toggleAttr(part, "aria-valuenow", text ? (key === "meridiem" ? +(text === "PM") : +text) : null)
      toggleAttr(part, "aria-valuetext", key === "meridiem" || !text ? text || empty : null)
    }
  },
}

// ── Date picker ───────────────────────────────────────────────────────────
//
// The field or the two of a period, a button, and a calendar that is drawn when it opens. `lantern_ui_hooks.js` lends it
// `trackPosition`, `trapFocus` and `onDismiss`.

export const LanternPicker = {
  ...LanternCalendar,

  mounted() {
    this.cal = this.el.querySelector('[data-part="panel"]')
    if (!this.cal) return // a time has no calendar
    this.fields = [...this.el.querySelectorAll(".lui-dtf")]
    this.toggle = this.el.querySelector('[data-part="toggle"]')
    this.listen()
    this.toggle.addEventListener("click", () => (this.cleanup ? this.close() : this.open()))
    for (const field of this.fields)
      field.addEventListener("keydown", (e) => {
        if (!e.altKey || e.key !== "ArrowDown") return
        e.preventDefault()
        this.open(this.fields.indexOf(field))
      })
    this.cal.addEventListener("pointerover", ({ target }) => {
      if (this.start && target.dataset.date) this.mark(target.dataset.date)
    })
    this.el.addEventListener("focusout", (e) => {
      const [from, to] = this.days()
      if (to && from > to && !this.cleanup && !this.el.contains(e.relatedTarget)) this.fill([to, from])
    })
    this.updated()
  },

  updated() {
    if (!this.cal) return
    if (this.cleanup && this.toggle.disabled) this.close()
    this.toggle.setAttribute("aria-expanded", !!this.cleanup)
    if (this.cleanup) this.go(this.day)
  },

  // The days in the fields.
  days() {
    return this.fields.map((field) => field.querySelector("input").value.slice(0, 10))
  },

  open(at = 0) {
    if (this.cleanup || this.toggle.disabled) return
    const days = this.days()
    this.period = [days[0], days.at(-1)]
    this.cal.hidden = false
    this.first = null
    this.go(days[at] || days.find(Boolean) || today())
    this.cleanup = [
      this.trackPosition(this.fields.at(-1), this.cal, { placement: "bottom-end" }),
      this.onDismiss(this.cal, () => this.close(), { anchor: this.toggle }),
      this.trapFocus(this.cal, '.lui-cal-day[tabindex="0"]'),
    ]
    this.updated()
  },

  close() {
    this.cal.hidden = true
    this.start = null
    this.destroyed()
    this.updated()
  },

  pick(day) {
    let days = [day]
    if (this.fields.length > 1) {
      if (!this.start) {
        this.start = day
        return this.go(day, true)
      }
      days = [this.start, day].sort()
    }
    this.close()
    this.fill(days)
    this.fields[0].querySelector('[data-key="hour"]')?.focus()
  },

  fill(days) {
    // Both first: a form sends all its fields when one of them changes.
    this.fields.forEach((field, i) => (field.querySelector("input").value = days[i]))
    this.fields.forEach((field, i) =>
      field.dispatchEvent(new CustomEvent("lantern:set-date", { detail: { value: days[i] } }))
    )
  },

  destroyed() {
    const cleanup = this.cleanup || []
    this.cleanup = null
    cleanup.forEach((fn) => fn())
  },
}
