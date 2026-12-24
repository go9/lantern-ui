// diagram/1: draws the text with the renderer the app gave, and shows the SVG as an image, so
// nothing inside it can run. Draws again when the text or the colours of the theme change.

export const TIME_LIMIT = 10000

const TOKENS = { surface: "surface", fg: "fg", fgMuted: "fg-muted", border: "border", accent: "accent", accentSoft: "accent-soft", accentFg: "accent-fg" }

let canvas

// Each token as `#rrggbb` over the surface, as renderers such as Mermaid only read hex or rgb.
// Without a canvas (no browser) the values stay as CSS gives them.
export function themeOf(el) {
  const style = getComputedStyle(el)
  if (canvas === undefined) canvas = document.createElement("canvas").getContext?.("2d", { willReadFrequently: true }) ?? null
  const ctx = canvas
  const colors = {}
  let rgb = [255, 255, 255]
  for (const [key, token] of Object.entries(TOKENS)) {
    const value = style.getPropertyValue(`--lantern-${token}`).trim()
    if (!ctx) {
      colors[key] = value
      continue
    }
    ctx.fillStyle = colors.surface ?? "#fff"
    ctx.fillRect(0, 0, 1, 1)
    ctx.fillStyle = value || "transparent"
    ctx.fillRect(0, 0, 1, 1)
    const [r, g, b] = ctx.getImageData(0, 0, 1, 1).data
    if (key === "surface") rgb = [r, g, b]
    colors[key] = `#${[r, g, b].map((n) => n.toString(16).padStart(2, "0")).join("")}`
  }
  const dark = (0.2126 * rgb[0] + 0.7152 * rgb[1] + 0.0722 * rgb[2]) / 255 < 0.5
  return { colors, dark, font: style.fontFamily }
}

// A `blob:` address of the SVG with the size of its viewBox, or null when it is not an SVG.
// Mermaid gives `width="100%"`, and an image needs its own size.
export function svgUrl(svg) {
  if (typeof svg !== "string") return null
  const doc = new DOMParser().parseFromString(svg, "image/svg+xml")
  const root = doc.documentElement
  if (root.namespaceURI !== "http://www.w3.org/2000/svg" || root.localName !== "svg") return null
  const [, , width, height] = (root.getAttribute("viewBox") || "").split(/[\s,]+/).map(Number)
  if (width > 0 && height > 0) {
    root.setAttribute("width", width)
    root.setAttribute("height", height)
  }
  return URL.createObjectURL(new Blob([new XMLSerializer().serializeToString(root)], { type: "image/svg+xml" }))
}

export const LanternDiagram = {
  mounted() {
    this.runs = 0
    this.onTheme = () => requestAnimationFrame(() => this.draw())
    this.observer = new MutationObserver(this.onTheme)
    this.observer.observe(document.documentElement, { attributes: true })
    this.media = window.matchMedia?.("(prefers-color-scheme: dark)")
    this.media?.addEventListener?.("change", this.onTheme)
    window.addEventListener("lantern:theme", this.onTheme)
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
    if (!render || !source.trim() || key === this.key || this.gone) return
    this.key = key
    const run = ++this.runs
    // An image without an address yet hides the code and keeps the box empty while it draws.
    if (!this.img()) this.el.querySelector('[data-part="picture"]').append(document.createElement("img"))

    let url = null
    let timer
    try {
      const svg = await Promise.race([
        render(source, { ...theme, id: `${this.el.id}-svg` }),
        new Promise((_, reject) => (timer = setTimeout(reject, TIME_LIMIT))),
      ])
      url = svgUrl(svg)
    } catch (_) {
      // Shows the code.
    } finally {
      clearTimeout(timer)
    }
    if (this.gone || run !== this.runs) return url && URL.revokeObjectURL(url)

    const img = this.img()
    if (img?.src) URL.revokeObjectURL(img.src)
    if (!url) return img?.remove()
    img.alt = this.label()
    img.src = url
  },

  label() {
    return this.el.querySelector('[data-part="source"] .lui-sr-only').textContent
  },

  img() {
    return this.el.querySelector('[data-part="picture"] img')
  },

  destroyed() {
    this.gone = true
    this.observer?.disconnect()
    this.media?.removeEventListener?.("change", this.onTheme)
    window.removeEventListener("lantern:theme", this.onTheme)
    const src = this.img()?.src
    if (src) URL.revokeObjectURL(src)
  },
}
