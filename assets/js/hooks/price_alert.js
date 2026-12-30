// The price alert of a product's and a card's page (TcgCheapWeb.PriceAlert). The
// push subscription lives in this browser, one for the whole site; the server
// keeps what it waits for. The permission is asked for only after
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
      if (button && !this.busy) this.toggle(button.getAttribute("aria-checked") === "true")
    })
  },

  // A reconnect starts a new LiveView process, which does not know the browser.
  reconnected() {
    if (supported()) this.restore()
  },

  async restore() {
    const subscription = await currentSubscription().catch(() => null)
    this.pushSubscription("alert-restore", subscription)
  },

  // Always under "subscription": the logs and error reports leave that key out.
  pushSubscription(event, subscription) {
    this.pushEvent(event, {subscription: subscription?.toJSON() ?? null})
  },

  async toggle(on) {
    this.busy = true
    try {
      let permission
      if (on) {
        this.pushSubscription("alert-off", await currentSubscription())
      } else if ((permission = await Notification.requestPermission()) !== "granted") {
        this.pushEvent("alert-blocked", {permission})
      } else {
        this.pushSubscription("alert-on", await subscribe(this.el.dataset.key))
      }
    } catch {
      this.pushEvent("alert-failed", {})
    } finally {
      this.busy = false
    }
  },
}

export default PriceAlert
