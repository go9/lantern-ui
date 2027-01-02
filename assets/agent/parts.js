// What several agent components do in the browser. README.md says when to use which.

import { copyText } from "../js/clipboard.js"
import { elapsed } from "../js/elapsed.js"
import { claimEscape, isComposing, leaveLayer, topLayer } from "../js/layer.js"

export const calm = () => window.matchMedia("(prefers-reduced-motion: reduce)").matches

// Runs `fn` now and every `ms`, but not while the tab is hidden. Returns a function that stops it.
// `fn` works out where it is from the clock, not from how often it ran.
export const every = (ms, fn) => {
  let timer
  const run = () => {
    clearInterval(timer)
    if (document.hidden) return
    timer = setInterval(fn, ms)
    fn()
  }
  document.addEventListener("visibilitychange", run)
  run()
  return () => {
    clearInterval(timer)
    document.removeEventListener("visibilitychange", run)
  }
}

// Escape runs `close` while `el` is what opened last on the page, also among the dialogs and menus
// of the library, which then leave the key alone. Returns a function that gives the key back.
export const onEscape = (el, close) => {
  const key = (e) => {
    if (e.key !== "Escape" || isComposing(e) || e.defaultPrevented || topLayer() !== el) return
    e.preventDefault()
    close()
  }
  claimEscape(el)
  window.addEventListener("keydown", key, true)
  return () => {
    window.removeEventListener("keydown", key, true)
    leaveLayer(el)
  }
}

// Keeps the height of `content` in `--lui-agent-height` on `el`, so that CSS can animate to it.
// Returns a function that stops it.
export const trackHeight = (el, content, { immediate = true } = {}) => {
  const measure = (entries) => {
    const height = entries?.[0].borderBoxSize?.[0]?.blockSize ?? content.offsetHeight
    el.style.setProperty("--lui-agent-height", `${height}px`)
  }
  const observer = new ResizeObserver(measure)
  observer.observe(content, { box: "border-box" })
  if (immediate) measure()
  return () => observer.disconnect()
}

// Moves the highlight `mark` over `row`, or fades it out where it is. Both share a positioned parent.
export const moveMark = (mark, row) => {
  if (row?.checkVisibility?.() === false) row = null // in a closed dialog, where it has no size
  if (row) {
    mark.style.top = `${row.offsetTop}px`
    mark.style.height = `${row.offsetHeight}px`
  }
  mark.style.opacity = row ? 1 : 0
}

// Gives a text node another text and touches only what differs, so that a selection before it stays.
// Returns how many characters did not change.
export const write = (node, text) => {
  const { data } = node
  let same = 0
  while (same < data.length && data[same] === text[same]) same++
  if (data !== text) node.replaceData(same, data.length - same, text.slice(same))
  return same
}

// Lets `el` glide from the width it had to the one it has now.
export const glideWidth = (el, from, ms) => {
  const to = el.offsetWidth
  if (from === to || calm()) return
  el.animate([{ width: `${from}px` }, { width: `${to}px` }], { duration: ms, easing: "cubic-bezier(0.23, 1, 0.32, 1)" })
}

// `3.4s`, `1m 2.3s` and `1h 4m`, `1:05` and `1:04:05`, or `01:05`. From a day on `2d 3h`.
// LanternUI.Agent.Parts.clock/2 writes the same, so in English on every page.
export const clock = (ms, format) => {
  if (format === "recording") return clock(ms, "clock").padStart(5, "0")
  const seconds = Math.floor(ms / 1000)
  if (seconds >= (format === "clock" ? 86400 : 3600)) return elapsed(seconds)
  const minutes = Math.floor(seconds / 60)
  if (format === "clock") {
    const two = (n) => String(n % 60).padStart(2, "0")
    return `${minutes < 60 ? minutes : `${Math.floor(minutes / 60)}:${two(minutes)}`}:${two(seconds)}`
  }
  const rest = `${seconds % 60}.${Math.floor(ms / 100) % 10}s`
  return minutes ? `${minutes}m ${rest}` : rest
}

export const LanternAgentTimer = {
  mounted() {
    this.start()
  },
  // Every patch of the page comes by here. Only a new time from the server moves the clock.
  updated() {
    if (this.ms !== this.el.dataset.ms) this.start()
  },
  start() {
    const { ms, down, format } = this.el.dataset
    const begin = performance.now()
    this.ms = ms
    this.stop?.()
    this.stop = every(100, () => {
      const passed = performance.now() - begin
      const text = clock(down === undefined ? Number(ms) + passed : Math.max(ms - passed, 0), format)
      if (this.el.textContent !== text) this.el.textContent = text
    })
  },
  destroyed() {
    this.stop?.()
  },
}

export const LanternAgentHeight = {
  mounted() {
    this.stop = trackHeight(this.el, this.el.firstElementChild, { immediate: false })
  },
  destroyed() {
    this.stop?.()
  },
}

export const LanternAgentGlide = {
  mounted() {
    this.show = ({ target }) => {
      const row = target.closest("[data-glide-row]")
      if (row) moveMark(this.el.firstElementChild, row)
    }
    this.rest = () => moveMark(this.el.firstElementChild, this.el.querySelector("[data-glide-row][data-active]"))
    this.leave = ({ relatedTarget }) => this.el.contains(relatedTarget) || this.rest()
    this.el.addEventListener("pointerover", this.show)
    this.el.addEventListener("focusin", this.show)
    this.el.addEventListener("pointerleave", this.rest)
    this.el.addEventListener("focusout", this.leave)
    this.rest()
    // Also when the dialog or tab around it opens.
    this.sizes = new ResizeObserver(() => this.updated())
    this.sizes.observe(this.el)
  },
  updated() {
    if (!this.el.matches(":hover, :focus-within")) this.rest()
  },
  destroyed() {
    this.sizes.disconnect()
  },
}

function saveText(text, name) {
  const href = URL.createObjectURL(new Blob([text], { type: "text/plain" }))
  Object.assign(document.createElement("a"), { href, download: name }).click()
  setTimeout(() => URL.revokeObjectURL(href), 1000)
  return true
}

export const LanternAgentCopy = {
  mounted() {
    this.el.addEventListener("click", async () => {
      const source = document.getElementById(this.el.dataset.from)
      // `innerText` breaks lines as they are on screen, and code brings its own line breaks.
      const text = source.dataset.luiCopy ?? (source.tagName === "PRE" ? source.textContent : source.innerText)
      const { download } = this.el.dataset
      const copied = download ? saveText(text, download) : await copyText(text, this.el)
      if (this.gone) return
      this.say(copied, copied ? "copiedText" : "failedText")
      clearTimeout(this.timer)
      this.timer = setTimeout(() => this.say(false), 1500)
    })
  },
  say(copied, text) {
    this.el.toggleAttribute("data-copied", copied)
    document.getElementById(`${this.el.id}-status`).textContent = this.el.dataset[text] ?? ""
  },
  destroyed() {
    this.gone = true
    clearTimeout(this.timer)
  },
}

export const LanternAgentWidth = {
  beforeUpdate() {
    this.was = this.el.firstElementChild.offsetWidth
  },
  updated() {
    glideWidth(this.el.firstElementChild, this.was, 200)
  },
}

const TAIL = 6 // characters that are still soft at the end

export const LanternAgentStream = {
  mounted() {
    this.shown = this.el.dataset.streaming === undefined ? this.el.dataset.text : ""
    this.head = document.createTextNode("")
    this.tail = Object.assign(document.createElement("span"), { className: "lui-agent-stream-tail" })
    this.caret = Object.assign(document.createElement("span"), { className: "lui-agent-stream-caret" })
    this.el.replaceChildren(this.head, this.tail, this.caret)
    this.updated()
  },
  updated() {
    const { text } = this.el.dataset
    if (!text.startsWith(this.shown)) this.shown = ""
    if (calm()) this.shown = text
    this.paint()
    if (this.shown !== text) this.stop ||= every(9, () => this.type())
  },
  type() {
    const { text } = this.el.dataset
    let end = this.shown.length + 2
    if (/[\uD800-\uDBFF]/.test(text[end - 1])) end++ // never half an emoji
    this.shown = text.slice(0, end)
    this.paint()
    if (this.shown === text) this.halt()
  },
  paint() {
    const { text, streaming } = this.el.dataset
    const typing = this.shown !== text
    const split = typing ? Math.max(this.shown.length - TAIL, 0) : this.shown.length
    write(this.head, this.shown.slice(0, split)) // first, so that a selection in there stays
    this.tail.textContent = this.shown.slice(split)
    this.caret.toggleAttribute("data-busy", typing || streaming !== undefined)
  },
  halt() {
    this.stop?.()
    this.stop = null
  },
  destroyed() {
    this.halt()
  },
}
