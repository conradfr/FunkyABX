// @note from https://www.yellowduck.be/posts/making-your-phoenix-flash-messages-disappear-automatically

const delayMs = 2500
const fadeMs = 500

export default {
  mounted() {
    this.timer = setTimeout(() => {
      this.el.style.transition = `opacity ${fadeMs / 1000}s`
      this.el.style.opacity = '0'
      this.timer = setTimeout(() => this.clear(), fadeMs)
    }, delayMs)
  },
  destroyed() {
    clearTimeout(this.timer)
  },
  clear() {
    // pages rendered by a controller have no LiveView to notify
    if (this.el.closest('[data-phx-session]') === null) {
      this.el.remove()
      return
    }

    // clears the flash server side too: otherwise the same message put again later is not
    // (fails if the socket is disconnected at that moment, nothing to do then)
    this.pushEvent('lv:clear-flash', { key: this.el.dataset.kind }).catch(() => {})
  },
};
