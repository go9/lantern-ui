// diagram/1: draws the text with the renderer the app gave, and shows the SVG as an image, so
// nothing inside it can run. Draws again when the text or the colours of the theme change.

export const TIME_LIMIT = 10000

const TOKENS = { surface: "surface", fg: "fg", fgMuted: "fg-muted", border: "border", accent: "accent", accentSoft: "accent-soft", accentFg: "accent-fg" }
const PIE = { pieSectionTextColor: "pie-label" }
for (let i = 1; i <= 12; i++) PIE[`pie${i}`] = `pie-${i}`
const tokens = Object.entries({ ...TOKENS, ...PIE })
const themes = new Map()

let canvas
const retiring = new Set()

// Each token as `#rrggbb` over the surface, as renderers such as Mermaid only read hex or rgb.
// A token is read as the colour the browser computes for it, so `light-dark()` and `var()` in a
// theme resolve; a canvas cannot read them and would keep the colour before. Without a canvas
// (no browser) the values stay as CSS gives them.
export function themeOf(el) {
  const style = getComputedStyle(el)
  const values = tokens.map(([, token]) => style.getPropertyValue(`--lantern-${token}`).trim())
  const key = JSON.stringify([
    style.colorScheme, style.color, style.fontFamily,
    el.ownerDocument.defaultView.matchMedia?.("(prefers-color-scheme: dark)")?.matches, values
  ])
  if (themes.has(key)) return themes.get(key)
  if (canvas === undefined) canvas = document.createElement("canvas").getContext?.("2d", { willReadFrequently: true }) ?? null
  const ctx = canvas
  const colors = {}
  let rgb = [255, 255, 255]
  const probe = document.createElement("span")
  probe.hidden = true
  el.append(probe)
  const pie = {}
  for (const [i, [key, token]] of tokens.entries()) {
    const target = key in PIE ? pie : colors
    probe.style.color = ""
    probe.style.color = `var(--lantern-${token})`
    const raw = values[i]
    const computed = raw && getComputedStyle(probe).color
    // A DOM without CSS colours (jsdom) leaves `var()` unresolved: then the token as written.
    const value = computed && !computed.includes("var(") ? computed : raw
    if (!ctx) {
      target[key] = value
      continue
    }
    ctx.fillStyle = colors.surface ?? "#fff"
    ctx.fillRect(0, 0, 1, 1)
    ctx.fillStyle = value || "transparent"
    ctx.fillRect(0, 0, 1, 1)
    const [r, g, b] = ctx.getImageData(0, 0, 1, 1).data
    if (key === "surface") rgb = [r, g, b]
    target[key] = `#${[r, g, b].map((n) => n.toString(16).padStart(2, "0")).join("")}`
  }
  probe.remove()
  const dark = (0.2126 * rgb[0] + 0.7152 * rgb[1] + 0.0722 * rgb[2]) / 255 < 0.5
  Object.assign(pie, {
    pieTitleTextColor: colors.fg, pieLegendTextColor: colors.fg,
    pieStrokeColor: colors.surface, pieOuterStrokeColor: colors.border,
    pieOpacity: "1", pieSectionTextSize: "24px", pieLegendTextSize: "22px"
  })
  const theme = { colors, pie, dark, font: style.fontFamily }
  if (themes.size >= 4) themes.delete(themes.keys().next().value)
  themes.set(key, theme)
  return theme
}

// The SVG with the size of its viewBox, as a `blob:` address, or null when it is not an SVG.
// Mermaid gives `width="100%"`, and an image needs its own size.
export function svgImage(svg) {
  if (typeof svg !== "string") return null
  const doc = new DOMParser().parseFromString(svg, "image/svg+xml")
  const root = doc.documentElement
  if (root.namespaceURI !== "http://www.w3.org/2000/svg" || root.localName !== "svg") return null
  const [, , width, height] = (root.getAttribute("viewBox") || "").split(/[\s,]+/).map(Number)
  if (width > 0 && height > 0) {
    root.setAttribute("width", width)
    root.setAttribute("height", height)
  }
  const url = URL.createObjectURL(new Blob([new XMLSerializer().serializeToString(root)], { type: "image/svg+xml" }))
  return { url, width, height }
}

// It shrinks to fit its box, but not below this share of its size: then it scrolls.
export const MIN_SCALE = 0.75

export const LanternDiagram = {
  mounted() {
    this.runs = 0
    this.onTheme = () => requestAnimationFrame(() => this.draw())
    this.observer = new MutationObserver(this.onTheme)
    this.observer.observe(document.documentElement, { attributes: true })
    this.media = window.matchMedia?.("(prefers-color-scheme: dark)")
    this.media?.addEventListener?.("change", this.onTheme)
    window.addEventListener("lantern:theme", this.onTheme)
    this.onScroll = () => this.mark()
    this.picture().addEventListener("scroll", this.onScroll, { passive: true })
    this.resized = window.ResizeObserver && new ResizeObserver(this.onScroll)
    this.resized?.observe(this.picture())
    this.draw()
  },

  updated() {
    this.draw()
  },

  async draw() {
    const render = this.renderer?.()
    const source = this.el.querySelector("code").textContent
    const theme = themeOf(this.el)
    const key = JSON.stringify([source, theme])
    if (this.img()) this.img().alt = this.label()
    if (key === this.key || this.gone) return
    this.key = key
    const run = ++this.runs
    // The server leaves out `phx-hook` for a text over its limit; a patch can make it that long.
    if (!render || !source.trim() || !this.el.getAttribute("phx-hook")) return this.show(null)

    const prose = !!this.el.closest(".lui-prose")
    for (const entry of retiring) {
      if (entry.key === key && entry.render === render && entry.prose === prose) {
        retiring.delete(entry)
        this.drawn = entry
        return this.show(entry.image, source)
      }
    }

    let image = null
    let timer
    try {
      const svg = await Promise.race([
        render(source, { ...theme, colors: { ...theme.colors }, pie: { ...theme.pie }, id: `${this.el.id}-svg` }),
        new Promise((_, reject) => (timer = setTimeout(reject, TIME_LIMIT))),
      ])
      image = svgImage(svg)
      // The code, or the picture before, stays until the new one can be seen.
      if (image) {
        image.img = document.createElement("img")
        image.img.src = image.url
        await image.img.decode?.().catch(() => {})
      }
    } catch (_) {
      // Shows the code.
    } finally {
      clearTimeout(timer)
    }
    if (this.gone || run !== this.runs) return image && URL.revokeObjectURL(image.url)
    this.drawn = image && { image, key, render, prose }
    this.show(image, source)
  },

  // Puts in the new picture, or none, which shows the code.
  show(image, source) {
    const old = this.img()
    if (old) URL.revokeObjectURL(old.src)
    if (!image) return old?.remove()
    const { img, width, height } = image
    img.alt = this.label()
    if (/^\s*pie\b/i.test(source) && this.el.closest(".lui-prose")) {
      img.dataset.fit = ""
    } else if (width > 0 && height > 0) {
      img.style.minWidth = `${width * MIN_SCALE}px`
      img.style.minHeight = `${height * MIN_SCALE}px`
    }
    if (old) old.replaceWith(img)
    else this.picture().append(img)
    this.mark()
  },

  // Says which edges hide more of it, for the fade there; when there is more, it can be focused
  // and scrolled with the arrow keys.
  mark() {
    const img = this.img()
    if (!img) return
    const { scrollLeft: x, scrollTop: y, scrollWidth, scrollHeight, clientWidth, clientHeight } = this.picture()
    const more = [x > 1 && "left", x + clientWidth < scrollWidth - 1 && "right", y > 1 && "top", y + clientHeight < scrollHeight - 1 && "bottom"]
    img.dataset.more = more.filter(Boolean).join(" ")
    img.tabIndex = scrollWidth > clientWidth || scrollHeight > clientHeight ? 0 : -1
  },

  label() {
    return this.el.querySelector('[data-part="source"] .lui-sr-only').textContent
  },

  picture() {
    return this.el.querySelector('[data-part="picture"]')
  },

  img() {
    return this.picture().querySelector("img")
  },

  destroyed() {
    this.gone = true
    this.observer?.disconnect()
    this.resized?.disconnect()
    this.media?.removeEventListener?.("change", this.onTheme)
    window.removeEventListener("lantern:theme", this.onTheme)
    const entry = this.drawn
    if (entry && this.img() === entry.image.img) {
      retiring.add(entry)
      setTimeout(() => {
        if (retiring.delete(entry)) URL.revokeObjectURL(entry.image.url)
      }, 0)
    }
  },
}
