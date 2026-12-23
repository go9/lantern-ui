// A page under the real LiveView client, with a server that answers when the test says so.
// Use it when a hook must survive a patch, a slow answer or a lost connection.

import { JSDOM } from "jsdom"

const client = new URL("../../../deps/phoenix_live_view/priv/static/phoenix_live_view.esm.js", import.meta.url)

const GLOBALS = `window document history location Node Element Event CustomEvent KeyboardEvent MutationObserver
  DOMParser FormData File sessionStorage localStorage getComputedStyle requestAnimationFrame
  cancelAnimationFrame CSS customElements`.split(/\s+/)

/**
 * `render()` gives the page as a list of `[open tag, content, close tag]`. Like LiveView, the
 * server only sends the contents that changed, and the client skips the other elements.
 * `handle(event, value)` changes your state, and may return a reply.
 */
export async function live({ hooks, render, handle = () => {} }) {
  const { window } = new JSDOM(
    `<!doctype html><html><body><div id="view" data-phx-main data-phx-session="s" data-phx-static=""></div></body></html>`,
    { pretendToBeVisual: true, url: "https://lantern.test/" }
  )
  window.matchMedia ||= () => ({ matches: true })
  window.CSS ||= { escape: (text) => String(text).replace(/[^\w-]/g, "\\$&") }
  const elements = Object.getOwnPropertyNames(window).filter((name) => /^HTML\w*Element$/.test(name))
  for (const name of [...GLOBALS, ...elements]) {
    Object.defineProperty(globalThis, name, { value: window[name], configurable: true, writable: true })
  }
  const { LiveSocket } = await import(client)

  let sent
  const changed = () => {
    const now = render().map(([, content]) => content)
    const diff = {}
    now.forEach((content, i) => { if (content !== sent?.[i]) diff[i] = { 0: content } })
    sent = now
    return diff
  }
  const first = () => {
    const parts = render()
    sent = parts.map(([, content]) => content)
    const rendered = { s: Array(parts.length + 1).fill(""), r: 0 }
    parts.forEach(([open, content, close], i) => { rendered[i] = { 0: content, s: [open, close], r: 1 } })
    return { rendered, liveview_version: socket.version() }
  }

  const waiting = []
  let channel
  let online = true
  class Socket {
    constructor() { this.opens = [] }
    onOpen(callback) { this.opens.push(callback) }
    onClose() {}
    onError() {}
    off() {}
    connect() { this.opens.forEach((callback) => callback()) }
    disconnect() {}
    isConnected() { return online }
    channel() {
      const on = {}
      const self = {
        push(_name, message) {
          const receives = {}
          waiting.push({ message, receives })
          return chain(receives)
        },
        join() {
          channel = { fire: on }
          const receives = {}
          queueMicrotask(() => receives.ok?.(first()))
          return chain(receives)
        },
        on: (name, callback) => { on[name] = callback },
        onError: (callback) => { on.error = callback },
        onClose: (callback) => { on.close = callback },
        // LiveView destroys the hooks when the server has let go.
        leave() {
          const receives = {}
          queueMicrotask(() => receives.ok?.({}))
          return chain(receives)
        },
        canPush: () => online,
      }
      return self
    }
  }
  const chain = (receives) => {
    const self = { receive: (status, callback) => { receives[status] = callback; return self } }
    return self
  }

  const socket = new LiveSocket("/live", Socket, { hooks, params: {} })
  socket.connect()
  const settle = () => new Promise((resolve) => setTimeout(resolve, 5))
  await settle()

  return {
    window,
    document: window.document,
    waiting: () => waiting.length,
    /** The server gets the oldest event and answers it. */
    async answer() {
      const { message, receives } = waiting.shift()
      const reply = handle(message.event, message.value)
      const diff = changed()
      if (reply) diff.r = reply
      receives.ok(Object.keys(diff).length ? { diff } : {})
      await settle()
    },
    /** The server changed something by itself. */
    async patch() {
      channel.fire.diff(changed())
      await settle()
    },
    /** The connection is lost: nothing that waits is answered. */
    async drop() {
      online = false
      waiting.length = 0
      channel.fire.error("lost")
      await settle()
    },
    settle,
    async close() {
      socket.destroyAllViews()
      await settle()
      window.close()
    },
  }
}
