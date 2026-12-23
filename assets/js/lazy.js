// Sends an event to the LiveComponent in the root's `phx-target`, else to the page. The answer is
// the one of `pushEvent` in both cases.
export function send(hook, event, payload, onReply) {
  const target = hook.el.getAttribute("phx-target")
  if (!target) return hook.pushEvent(event, payload, onReply)
  return hook
    .pushEventTo(target, event, payload, onReply)
    ?.then?.(([sent]) => (sent.status === "rejected" ? Promise.reject(sent.reason) : sent.value.reply))
}

// Hooks that load on first mount, so a page only ships the code of what it shows. With a
// `legacy` hook, roots without `data-zag` run that one, spread in (not `.call`ed across) so its
// `this.show()` / `this.hide()` calls resolve.
export const lazyHook = (load, legacy) => {
  const forward = (name) =>
    function () {
      if (legacy && !this.el.hasAttribute("data-zag")) return legacy[name]?.call(this)
      this._zagDelegate?.[name]?.()
    }

  return {
    ...legacy,

    mounted() {
      if (legacy && !this.el.hasAttribute("data-zag")) return legacy.mounted.call(this)
      load().then((Hook) => {
        if (this._zagDestroyed || !this.el.isConnected) return
        this._zagDelegate = Object.assign(Object.create(Hook), {
          el: this.el,
          pushEvent: (...args) => send(this, ...args),
          pushEventTo: this.pushEventTo?.bind(this),
          handleEvent: this.handleEvent.bind(this),
          removeHandleEvent: this.removeHandleEvent?.bind(this),
          upload: this.upload?.bind(this),
          uploadTo: this.uploadTo?.bind(this),
          js: this.js?.bind(this),
          liveSocket: this.liveSocket,
        })
        this._zagDelegate.mounted()
      })
    },

    destroyed() {
      this._zagDestroyed = true
      forward("destroyed").call(this)
    },
    beforeUpdate: forward("beforeUpdate"),
    updated: forward("updated"),
    disconnected: forward("disconnected"),
    reconnected: forward("reconnected"),
  }
}
