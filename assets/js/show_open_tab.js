// In a row of tabs that scrolls, the open one may be out of sight, or under the fade at the edge.
// Only the row moves, never the page.
const FADE = 40

export function showOpenTab(list) {
  const tab = [...list.querySelectorAll("[data-value]")].find((el) => el.dataset.value === list.dataset.activeTab)
  if (!tab || list.scrollWidth <= list.clientWidth) return
  const [row, box] = [list.getBoundingClientRect(), tab.getBoundingClientRect()]
  if (box.left >= row.left + FADE && box.right <= row.right - FADE) return
  list.scrollLeft += box.left - row.left - (row.width - box.width) / 2
}
