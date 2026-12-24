// Puppeteer's waitForNetworkIdle hangs now and then: Chrome does not always say how the request
// for the favicon ended. So this one leaves it out, and says what is still loading.

// Call it before `goto`. The answer waits until nothing was loading for `quiet` milliseconds.
export function watchNetwork(page) {
  const loading = new Set()
  let last = Date.now()
  page.on("request", (request) => {
    if (request.url().includes("/favicon.")) return
    loading.add(request)
    last = Date.now()
  })
  for (const end of ["requestfinished", "requestfailed"])
    page.on(end, (request) => loading.delete(request) && (last = Date.now()))

  return async (quiet = 200, limit = 30_000) => {
    const start = Date.now()
    while (loading.size || Date.now() - last < quiet) {
      if (Date.now() - start > limit)
        throw new Error(`${page.url()} still loads ${[...loading].map((request) => request.url()).join(" ") || "more and more"}`)
      await new Promise((resolve) => setTimeout(resolve, 25))
    }
  }
}
