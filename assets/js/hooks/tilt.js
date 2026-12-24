// tilt/1: where the pointer is, as numbers for the CSS. Nothing runs while the pointer is elsewhere.

const MOST = 7 // degrees

export const LanternTilt = {
  mounted() {
    this.still = window.matchMedia("(prefers-reduced-motion: reduce), (hover: none)")
    this.onMove = (e) => {
      if (this.still.matches) return
      const box = this.el.getBoundingClientRect()
      const x = (e.clientX - box.left) / box.width, y = (e.clientY - box.top) / box.height
      this.lean = { x: `${x * 100}%`, y: `${y * 100}%`, rx: `${(0.5 - y) * 2 * MOST}deg`, ry: `${(x - 0.5) * 2 * MOST}deg` }
      this.updated()
    }
    this.onLeave = () => {
      this.lean = null
      delete this.el.dataset.lit
      this.el.style.removeProperty("--lui-tilt-rx")
      this.el.style.removeProperty("--lui-tilt-ry")
    }
    this.el.addEventListener("pointermove", this.onMove)
    this.el.addEventListener("pointerleave", this.onLeave)
  },

  // A patch puts back what the server wrote, while the pointer may still rest on the card.
  updated() {
    if (!this.lean) return
    for (const name in this.lean) this.el.style.setProperty(`--lui-tilt-${name}`, this.lean[name])
    this.el.dataset.lit = ""
  },

  destroyed() {
    this.el.removeEventListener("pointermove", this.onMove)
    this.el.removeEventListener("pointerleave", this.onLeave)
  },
}
