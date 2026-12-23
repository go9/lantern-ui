import { computePosition, flip, offset, shift, size } from "@floating-ui/dom"
import { FLOATING } from "./layer.js"

export { autoUpdate } from "@floating-ui/dom"

// Position `floating` relative to `anchor` via @floating-ui/dom (flip + shift).
// Placement is "bottom-start" | "bottom-end" | "top-start" | "top-end". Returns
// a promise of the chosen placement. `trackPosition` of the main file keeps it
// attached while the overlay is open (scroll / resize / layout).
export function position(anchor, floating, { placement = "bottom-start" } = {}) {
  if (!anchor || !floating) return Promise.resolve(placement)
  // Fix before measuring. A panel still in normal flow takes space next to its
  // trigger and the first open lands in the wrong place (see the previous
  // hand-rolled position()). Zeroing offsets first stops a stale one near the
  // viewport edge from squeezing shrink-to-fit.
  floating.style.position = "fixed"
  floating.style.top = "0px"
  floating.style.left = "0px"
  const padding = FLOATING.overflowPadding
  return computePosition(anchor, floating, {
    placement,
    strategy: FLOATING.strategy,
    middleware: [
      offset(FLOATING.gutter),
      flip({ padding }),
      shift({ padding }),
      // Cap the panel to the room left on the chosen side; it scrolls inside.
      size({
        padding,
        apply({ availableHeight, availableWidth, rects }) {
          floating.style.setProperty("--reference-width", `${Math.round(rects.reference.width)}px`)
          floating.style.setProperty("--available-height", `${Math.max(Math.floor(availableHeight), 96)}px`)
          floating.style.setProperty("--available-width", `${Math.floor(availableWidth)}px`)
        },
      }),
    ],
  }).then(({ x, y, placement: placed }) => {
    floating.style.left = `${x}px`
    floating.style.top = `${y}px`
    return placed
  })
}
