// tilt/1: where the pointer is, as numbers for the CSS. Nothing runs while the pointer is elsewhere.

const MOST = 7 // degrees

export const LanternTilt = {
  mounted() {
    this.still = window.matchMedia("(prefers-reduced-motion: reduce), (hover: none)")
    this.onMove = (e) => {
      if (this.still.matches) return
      const box = this.el.getBoundingClientRect()
      const x = (e.clientX - box.left) / box.width, y = (e.clientY - box.top) / box.height
      const set = (name, value) => this.el.style.setProperty(`--lui-tilt-${name}`, value)
      set("x", `${x * 100}%`)
      set("y", `${y * 100}%`)
      set("rx", `${(0.5 - y) * 2 * MOST}deg`)
      set("ry", `${(x - 0.5) * 2 * MOST}deg`)
      this.el.dataset.lit = ""
    }
    this.onLeave = () => {
      delete this.el.dataset.lit
      this.el.style.removeProperty("--lui-tilt-rx")
      this.el.style.removeProperty("--lui-tilt-ry")
    }
    this.el.addEventListener("pointermove", this.onMove)
    this.el.addEventListener("pointerleave", this.onLeave)
  },

  destroyed() {
    this.el.removeEventListener("pointermove", this.onMove)
    this.el.removeEventListener("pointerleave", this.onLeave)
  },
}
