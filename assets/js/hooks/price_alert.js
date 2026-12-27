// The product page's price alert (TcgCheapWeb.ProductLive.PriceAlert). The
// push subscription lives in this browser, one for the whole site; the server
// keeps which products it waits for. The permission is asked for only after
// the visitor presses the button.
const supported = () =>
  "serviceWorker" in navigator && "PushManager" in window && "Notification" in window

const bytes = key =>
  Uint8Array.from(atob(key.replace(/-/g, "+").replace(/_/g, "/")), char => char.charCodeAt(0))

const currentSubscription = async () => {
  const registration = await navigator.serviceWorker.getRegistration("/")
  return (await registration?.pushManager.getSubscription()) || null
}

const subscribe = async key => {
  await navigator.serviceWorker.register("/sw.js")
  const {pushManager} = await navigator.serviceWorker.ready
  const options = {userVisibleOnly: true, applicationServerKey: bytes(key)}
  try {
    return await pushManager.subscribe(options)
  } catch (error) {
    // Subscribed with a key we no longer sign with: only a new subscription works.
    if (error.name !== "InvalidStateError") throw error
    await (await pushManager.getSubscription())?.unsubscribe()
    return await pushManager.subscribe(options)
  }
}

const PriceAlert = {
  mounted() {
    if (!supported()) return
    this.restore()
    this.el.addEventListener("click", event => {
      const button = event.target.closest("#price-alert-toggle")
      if (button && !this.busy) this.toggle(button.getAttribute("aria-pressed") === "true")
    })
  },

  // A reconnect starts a new LiveView process, which does not know the browser.
  reconnected() {
    if (supported()) this.restore()
  },

  async restore() {
    const subscription = await currentSubscription().catch(() => null)
    this.pushEvent("alert-restore", {endpoint: subscription?.endpoint ?? null})
  },

  async toggle(on) {
    this.busy = true
    try {
      if (on) {
        const subscription = await currentSubscription()
        this.pushEvent("alert-off", {endpoint: subscription?.endpoint ?? null})
      } else if ((await Notification.requestPermission()) !== "granted") {
        this.pushEvent("alert-blocked", {})
      } else {
        this.pushEvent("alert-on", (await subscribe(this.el.dataset.key)).toJSON())
      }
    } catch {
      this.pushEvent("alert-failed", {})
    } finally {
      this.busy = false
    }
  },
}

export default PriceAlert
