// Shows a price alert (TcgCheapWeb.PriceAlertWorker) and opens its product.
// No fetch handler: pages and images load as without it.
self.addEventListener("push", event => {
  const {title, body, url, tag} = event.data.json()
  event.waitUntil(
    self.registration.showNotification(title, {body, tag, icon: "/apple-touch-icon.png", data: {url}}),
  )
})

self.addEventListener("notificationclick", event => {
  event.notification.close()
  event.waitUntil(self.clients.openWindow(event.notification.data.url))
})
