// toc/1: marks the heading whose text is at the top of the screen. An observer calls when a heading
// passes that line. The area it watches has no end below, so a jump over ten headings calls too.

const FAR = "1000000px"
const SLACK = 40 // how far below the place where a jump stops a heading counts as reached
const JUMP = 1000 // how long a smooth scroll may take

const px = (value) => parseFloat(value) || 0

// What scrolls the text, or null for the page itself.
function scroller(el) {
  for (; el && el !== document.body; el = el.parentElement) {
    if (el.scrollHeight > el.clientHeight && /auto|scroll/.test(getComputedStyle(el).overflowY)) return el
  }
  return null
}

export const LanternToc = {
  mounted() {
    this.heads = []
    this.lines = []
    this.passed = new Map()
    this.watch = () => this.observe()
    this.onHash = () => {
      const head = this.linked()
      if (head && head === this.jumped && this.timer) return // pressed in the list
      // LiveView turns off that the browser scrolls when people go back, and does it only for its own
      // pages. It writes down where people were on the page, in the entry they left.
      if (history.scrollRestoration === "manual") {
        const top = (this.root ? null : history.state?.scroll) ?? (location.hash ? null : 0)
        if (top != null) this.box.scrollTo({ top, behavior: "instant" })
        else head?.scrollIntoView({ behavior: "instant" })
      }
      this.jump(this.stopped(head))
    }
    this.onClick = (e) => {
      const link = e.target.closest(".lui-toc-list a")
      if (!link || e.ctrlKey || e.metaKey || e.shiftKey) return
      this.el.querySelector(".lui-toc-list").open = false
      this.jump(this.head(link))
    }
    this.el.addEventListener("click", this.onClick)
    window.addEventListener("hashchange", this.onHash)
    // Also when only a part of the text changed, such as a LiveComponent inside.
    document.addEventListener("phx:update", this.watch)
    window.addEventListener("resize", this.watch)
    this.sizes = new ResizeObserver(this.watch)
    this.sizes.observe(this.el)
    this.observe()
    this.jump(this.stopped(this.linked()))
  },

  linked() {
    const link = this.links().find((link) => link.hash === location.hash)
    return link && this.head(link)
  },

  links() {
    return [...this.el.querySelectorAll(".lui-toc-list a")]
  },

  head(link) {
    return document.getElementById(link.getAttribute("href").slice(1))
  },

  // Where a heading is, counted from the place where a jump to it stops.
  top(head) {
    return head.getBoundingClientRect().top - (this.root?.getBoundingClientRect().top ?? 0) - this.land
  },

  // The heading, if a jump to it stopped here, or at the end of the page because it gets no further.
  stopped(head) {
    const top = head && this.top(head)
    return head && (Math.abs(top) < 2 || (top > 0 && this.box.scrollTop > this.room - 2)) ? head : null
  },

  // Marks a heading at once, before a smooth scroll arrives. It stays marked until people read on.
  jump(head) {
    this.jumped = head
    clearTimeout(this.timer)
    this.timer = setTimeout(() => {
      this.timer = null
      this.jumped = this.stopped(this.jumped)
      this.mark()
    }, JUMP)
    this.mark()
  },

  observe() {
    const heads = this.links().map((link) => this.head(link)).filter(Boolean)
    const root = scroller(this.el)
    const box = root || document.scrollingElement || document.documentElement
    const room = box.scrollHeight - box.clientHeight
    const land = heads[0] ? px(getComputedStyle(box).scrollPaddingTop) + px(getComputedStyle(heads[0]).scrollMarginTop) : 0
    // The list stays in view at the same height, and is no higher than what scrolls. One that starts
    // near the top of the page stays where it starts, so it never moves.
    const nav = this.el.querySelector(".lui-toc-nav")
    const start = this.el.getBoundingClientRect().top - (root?.getBoundingClientRect().top ?? 0) + box.scrollTop
    nav?.style.setProperty("--lui-toc-top", `${start < box.clientHeight / 4 ? Math.max(land, start) : land}px`)
    nav?.style.setProperty("--lui-toc-room", root ? `${root.clientHeight}px` : "100dvh")
    const same = heads.length === this.heads.length && heads.every((head, i) => head === this.heads[i])
    if (!same || root !== this.root || room !== this.room || land !== this.land) {
      Object.assign(this, { heads, root, box, room, land })
      this.lines.forEach((line) => line.disconnect())
      if (root) this.sizes.observe(root)
      this.lines = heads.map((head) => this.line(head))
    }
    this.mark()
  },

  // The last headings never get to the top of the screen. So over the last half screen of the
  // scroll the line goes down, and each of them has its turn.
  line(head) {
    let line = this.land + SLACK
    const at = this.top(head) + this.land + this.box.scrollTop
    const last = Math.min(this.box.clientHeight / 2, this.room)
    const late = at - line - (this.room - last)
    if (last > 0 && late > 0) line += late - late / (1 + (this.box.clientHeight - line) / last)

    const observer = new IntersectionObserver(([{ intersectionRatio, boundingClientRect: rect, rootBounds }]) => {
      // Without a width it is in a closed tab.
      const passed = rect.width ? intersectionRatio < 0.99 && rect.top < rootBounds?.top : null
      if (passed !== this.passed.get(head) && !this.timer) this.jumped = null
      this.passed.set(head, passed)
      this.mark()
    }, { root: this.root, rootMargin: `-${line}px ${FAR} ${FAR}`, threshold: 0.99 })
    observer.observe(head)
    return observer
  },

  mark() {
    const { passed, heads } = this
    const now = this.jumped || heads.findLast((head) => passed.get(head)) || heads.find((head) => passed.get(head) !== null)
    for (const link of this.links()) {
      if (!now || this.head(link) !== now) link.removeAttribute("aria-current")
      else if (link.getAttribute("aria-current") !== "location") link.setAttribute("aria-current", "location")
    }
    this.slide(this.el.querySelector(".lui-toc-list [aria-current]"))
  },

  slide(link) {
    if (!link?.offsetHeight) return // in the closed row
    const { offsetTop, offsetHeight } = link
    const mark = this.el.querySelector(".lui-toc-mark")
    mark.style.translate = `0 ${offsetTop}px`
    mark.style.height = `${offsetHeight}px`
    // A list longer than the screen follows.
    const list = link.closest(".lui-toc-nav")
    const over = offsetTop + offsetHeight - list.scrollTop - list.clientHeight
    if (over > 0) list.scrollTop += over
    else if (offsetTop < list.scrollTop) list.scrollTop = offsetTop
  },

  destroyed() {
    this.lines.forEach((line) => line.disconnect())
    this.sizes.disconnect()
    clearTimeout(this.timer)
    this.el.removeEventListener("click", this.onClick)
    window.removeEventListener("hashchange", this.onHash)
    window.removeEventListener("resize", this.watch)
    document.removeEventListener("phx:update", this.watch)
  },
}
