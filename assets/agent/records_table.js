// LanternUI.Agent.RecordsTable: column widths, tags that do not fit, and the column whose menu is open.
// The person's widths live here, so a patch puts back the server's and `updated` applies ours again.

const STEP = 16

export const LanternAgentRecords = {
  mounted() {
    this.table = this.el.querySelector("table")
    this.widths = null // pixels by column key, from the first change on
    this.keys = this.columnKeys()
    this.el.addEventListener("pointerdown", (event) => this.drag(event))
    this.el.addEventListener("keydown", (event) => this.key(event))
    this.el.addEventListener("click", (event) => this.click(event))
    // The column whose menu is open.
    this.menus = new MutationObserver(() => this.paint())
    this.menus.observe(this.table.tHead, { subtree: true, attributeFilter: ["data-state"] })
    this.observer = new ResizeObserver(() => this.fit())
    this.observer.observe(this.table)
    this.paint()
  },
  updated() {
    this.paint()
    this.fit()
    const added = this.columnKeys().find((key) => !this.keys.includes(key))
    this.keys = this.columnKeys()
    if (added && this.adding) this.reveal(added)
  },
  destroyed() {
    this.observer?.disconnect()
    this.menus?.disconnect()
  },

  columns() {
    return [...this.table.querySelectorAll("col")]
  },
  columnKeys() {
    return this.columns().map((col) => col.dataset.key)
  },
  // The key of the column whose heading holds `el`.
  keyOf(el) {
    return this.columnKeys()[el.closest("th").cellIndex]
  },

  paint() {
    let sum = 0
    for (const [i, col] of this.columns().entries()) {
      const { key, width } = col.dataset
      const now = this.widths?.[key] ?? Number(width)
      sum += now
      col.style.width = `${now}px`
      const cell = this.table.tHead.rows[0].cells[i]
      col.toggleAttribute("data-open", !!cell.querySelector('.lui-popover > [data-state="open"]'))
      const handle = cell.querySelector("[role=separator]")
      handle?.setAttribute("aria-valuenow", Math.round(now))
    }
    this.table.style.minWidth = `${sum}px`
    this.table.style.width = this.widths ? `${sum}px` : ""
    for (const box of this.el.querySelectorAll("thead input")) box.indeterminate = "some" in box.dataset
  },
  // The table fills its box until the first change. From then on one column changes and no other does.
  hold() {
    const cells = this.table.tHead.rows[0].cells
    const shown = this.columnKeys().map((key, i) => [key, cells[i].getBoundingClientRect().width])
    this.widths = { ...Object.fromEntries(shown), ...this.widths }
  },
  resize(key, handle, width) {
    const min = Number(handle.getAttribute("aria-valuemin"))
    const max = Number(handle.getAttribute("aria-valuemax"))
    this.widths[key] = Math.min(Math.max(width, min), max)
    this.paint()
  },
  drag(event) {
    const handle = event.target.closest("[role=separator]")
    if (!handle || event.button) return
    event.preventDefault()
    this.hold()
    const key = this.keyOf(handle)
    const start = this.widths[key] - event.clientX
    const move = ({ clientX }) => this.resize(key, handle, start + clientX)
    handle.setPointerCapture(event.pointerId)
    handle.addEventListener("pointermove", move)
    handle.addEventListener("lostpointercapture", () => handle.removeEventListener("pointermove", move), { once: true })
  },
  key(event) {
    const by = { ArrowLeft: -STEP, ArrowRight: STEP, Home: -Infinity, End: Infinity }[event.key]
    if (!by || event.target.getAttribute("role") !== "separator") return
    event.preventDefault()
    this.hold()
    const key = this.keyOf(event.target)
    this.resize(key, event.target, this.widths[key] + by)
  },
  click({ target }) {
    if (target.closest("[data-new]")) this.adding = true
    const scale = target.closest("[data-widths]")?.dataset.widths
    if (!scale) return
    this.widths =
      scale === "1"
        ? null
        : Object.fromEntries(this.columns().map(({ dataset }) => [dataset.key, Math.max(dataset.width * scale, 100)]))
    this.paint()
  },
  // A column the person just added: show it, with its menu open.
  reveal(key) {
    this.adding = false
    const region = this.table.parentElement
    region.scrollLeft = region.scrollWidth
    const button = this.table.tHead.rows[0].cells[this.keys.indexOf(key)].querySelector(".lui-popover button")
    // The menu is a hook of its own and starts after this one.
    if (button) setTimeout(() => button.click(), 50)
  },

  // Hides the tags that do not fit. Reads everything before it writes, so 60 rows are one layout.
  fit() {
    const lists = [...this.el.querySelectorAll("tbody .lui-agent-tags")]
    for (const list of lists) {
      delete list.dataset.more
      for (const tag of list.children) tag.toggleAttribute("data-out", false)
    }
    const sizes = lists.map((list) => ({
      room: list.clientWidth,
      ends: Array.from(list.children, (tag) => tag.offsetLeft + tag.offsetWidth - list.offsetLeft),
    }))
    for (const [i, { room, ends }] of sizes.entries()) {
      if (!ends.length || ends.at(-1) <= room) continue
      const shown = ends.filter((end) => end <= room - 36).length
      lists[i].dataset.more = `+${ends.length - shown}`
      for (const tag of [...lists[i].children].slice(shown)) tag.toggleAttribute("data-out", true)
    }
  },
}
