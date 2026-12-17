// The card scanner (ScannerLive): the camera, the guide frame and the decision
// that a card has been named. Recognition runs in a worker in this browser
// (priv/static/scanner/worker.js); the LiveView only gets the named card's id
// and shows its row. States, which the page's CSS turns into text and
// controls: idle, loading, starting, scanning, found, denied, unsupported,
// error. While scanning, a hint says what the camera sees (data-hint): none,
// align, glare, hold, dark, dark-torch or unknown; once a barcode is found,
// barcode.

// A box's barcode names its product instead (the LiveView looks the code up):
// once the worker can read barcodes, every frame brings the whole picture,
// and a barcode found wins over the card crop of the same frame. One reading
// is enough, its check digit stands behind it.

// A frame names a card when its similarity is at least the model's accept in
// two frames in a row that agree on it. A reprint's picture is a near copy of
// the original's, and a frame of either leads with one or the other about as
// often (measured on real photos: half the time the wrong printing), never
// with another picture. So the printings of a frame are its best and the
// cards the index holds as near copies of it (sibling, the cosine of their
// rows) scoring within tie of it in the frame, at most PRINTINGS: two frames
// agree when they share one, and the page offers them all, each with its
// price, for the visitor to tell by the set symbol and number. The model
// brings accept, tie and sibling (TcgCheap.Cards.ScannerModel), measured on
// real photos of cards and on frames without one.
// How long the frame shows the found state, and how long the named card must
// be out of the frame before it may be named again.
const FOUND_MS = 1200
// The most printings the page offers: the real one was among the first three
// of all but 4 in 151 synthetic frames of reprints (the rest had larger families).
const PRINTINGS = 3
const REPEAT_MS = 4000
// At most this many frames a second go to the worker: the phone stays cool.
const FRAME_MS = 150
// A frame this close under the model's accept holds most of a card (measured:
// frames without one stay under it 95 times in 100; the hint takes the median
// of the recent frames, so one stray frame does not show it): the hint asks to align it,
// and after GLARE_MS without a name, to mind reflections and hold it flat.
const ALIGN_MARGIN = 0.07
const GLARE_MS = 3000
// A card that long in the frame without a name is likely one the index lacks:
// the hint offers to send its photo with a report. Such a card scores lower
// than ALIGN_MARGIN allows (measured on real photos with their card left out
// of the index: median 0.63, 85 in 100 within UNKNOWN_MARGIN of accept), so it
// has a margin of its own; frames without a card stay under it 91 times in 100.
const UNKNOWN_MS = 8000
const UNKNOWN_MARGIN = 0.14
// The shares of a photo's centre its crops take, largest first.
const PHOTO_CROPS = [0.95, 0.8, 0.65, 0.5, 0.4]
// The longer side of a photo sent with a report, in pixels.
const REPORT_PHOTO_SIDE = 1600
// The crop's mean brightness (0-255) under which the hint asks for light.
const DARK = 45
// How many recent frames the hint looks at, so it does not flicker.
const RECENT = 3
// An empty index (a deploy fills it within a minute) or one replaced while the
// page loaded it: the page asks this often for the current one.
const INDEX_RETRY_MS = 10000
// The longer side of the picture searched for a barcode: a box's barcode held
// at reading distance keeps over a pixel and a half per bar.
const BARCODE_SIDE = 1280
// After a barcode, the card hints keep quiet this long: the frames that miss
// the barcode while the box turns are no card to align.
const BARCODE_QUIET_MS = 2000

import {track} from "../analytics"

// What a scanner visit did, for analytics (PostHog through analytics.js):
// scanner_loaded, scanner_failed, scanner_camera_failed, card_scanned,
// barcode_scanned, scanner_card_unknown, scanner_photo_unnamed, scanner_report_opened and, when the camera stops,
// scanner_stopped with the session's totals. TCGdex card ids and scores only.
const round = (value, digits = 3) => Math.round(value * 10 ** digits) / 10 ** digits

export default {
  mounted() {
    this.urls = JSON.parse(this.el.dataset.urls || "null")
    this.video = this.el.querySelector("#card-scanner-video")
    this.frame = this.el.querySelector(".scanner-frame")
    this.progress = this.el.querySelector("#card-scanner-progress")
    this.torch = this.el.querySelector("#card-scanner-torch")
    this.lastNamed = {id: null, at: 0}
    this.requestId = 0
    this.recent = []
    this.hint = "none"
    // The camera's own state: off, starting, on, denied or unsupported.
    this.camera = "off"

    this.el.querySelector("#card-scanner-start")?.addEventListener("click", () => this.start())
    this.el.querySelector("#card-scanner-file")?.addEventListener("change", e => this.scanPhoto(e.target.files?.[0]))
    this.torch?.addEventListener("click", () => this.toggleTorch())
    // The report form (analytics.js) gets what the camera sees as its photo,
    // from the sheet's report icon or from the hint on a card not named.
    this.unknown = this.el.querySelector("#scanner-unknown")
    this.unknown?.addEventListener("click", () => {
      this.reportFromHint = true
      track("scanner_report_opened", {source: "hint"})
      this.attachReportPhoto(this.unknown.dataset.message)
    })
    this.onReport = () => {
      track("scanner_report_opened", {source: "icon", scanning: this.camera === "on"})
      this.attachReportPhoto()
    }
    document.getElementById("scanner-report")?.addEventListener("click", this.onReport)
    // A barcode the guide does not know: its report button in the sheet (the
    // LiveView renders it) sends the picture the code was read in.
    this.onBarcodeReport = event => {
      const button = event.target.closest("[data-barcode-report]")
      if (!button) return
      track("scanner_report_opened", {source: "barcode"})
      // The picture of this row's code only: without it (another code read
      // since, or none kept), the code goes without a photo, once the click
      // has opened the form.
      const shot = this.barcodeShot?.ean === button.dataset.ean ? this.barcodeShot.canvas : null
      if (shot) this.attachReportPhoto(button.dataset.message, shot)
      else setTimeout(() => document.dispatchEvent(new CustomEvent("report:photo", {detail: {photo: null, message: button.dataset.message}})))
    }
    document.getElementById("scanner-results")?.addEventListener("click", this.onBarcodeReport)
    // Once the form closes, the hint starts over. Opened from the hint, whose
    // button that hides (or a new hint hid while the form was open), the focus
    // goes on to the sheet's report icon.
    this.onReportToggle = event => {
      if (event.newState !== "closed") return
      const focused = document.activeElement
      const refocus =
        this.reportFromHint &&
        (!focused || focused === document.body || focused === this.unknown || event.target.contains(focused))
      this.reportFromHint = false
      // A barcode still shown as found keeps saying so.
      if (!(this.found && this.hint === "barcode")) this.resetHint()
      this.show()
      if (refocus) document.getElementById("scanner-report")?.focus()
    }
    document.getElementById("report-panel")?.addEventListener("toggle", this.onReportToggle)
    // The camera stops while the page is hidden and comes back with it.
    this.onVisibility = () => document.hidden ? this.stopCamera() : this.wantCamera && this.start()
    document.addEventListener("visibilitychange", this.onVisibility)

    if (!this.urls || typeof WebAssembly !== "object" || !("Worker" in window)) return this.show()
    this.loadWorker()
    this.start()
  },

  destroyed() {
    // A reply still on its way finds the hook gone and starts nothing.
    this.gone = true
    clearTimeout(this.indexRetry)
    document.removeEventListener("visibilitychange", this.onVisibility)
    document.getElementById("scanner-report")?.removeEventListener("click", this.onReport)
    document.getElementById("scanner-results")?.removeEventListener("click", this.onBarcodeReport)
    document.getElementById("report-panel")?.removeEventListener("toggle", this.onReportToggle)
    this.stopCamera()
    this.worker?.terminate()
  },

  // The state the page shows, from the worker's and the camera's.
  show() {
    this.el.dataset.state =
      !this.worker ? "unsupported"
      : this.found ? "found"
      : this.failed ? "error"
      : this.camera === "denied" || this.camera === "unsupported" ? this.camera
      : !this.ready ? "loading"
      : this.camera === "on" ? "scanning"
      : this.camera === "starting" ? "starting"
      : "idle"
    this.el.dataset.hint = this.hint
  },

  // What the last frames saw, for the hint: a card almost named waits for the
  // next frame, a card nearly in the frame is to be aligned (or, for a while
  // now, held flat without glare), a dark frame wants light.
  setHint(score, tied) {
    this.recent = [...this.recent, score].slice(-RECENT)
    const median = [...this.recent].sort((a, b) => a - b)[Math.floor(this.recent.length / 2)]
    const near = median >= this.accept - ALIGN_MARGIN
    const now = performance.now()
    if (!near) this.nearSince = null
    else this.nearSince ??= now
    if (median < this.accept - UNKNOWN_MARGIN) {
      this.cardSince = null
      this.unknownSent = false
    } else {
      this.cardSince ??= now
    }
    const torchOff = this.torch && !this.torch.hidden && this.torch.getAttribute("aria-pressed") !== "true"
    const hint =
      this.brightness < DARK ? (torchOff ? "dark-torch" : "dark")
      : tied ? "hold"
      : this.cardSince !== null && now - this.cardSince >= UNKNOWN_MS && this.canReport() ? "unknown"
      : near && now - this.nearSince >= GLARE_MS ? "glare"
      : near ? "align"
      : "none"
    if (hint !== this.hint) {
      this.hint = hint
      this.session?.hints.add(hint)
      // Once per card in the frame, however often the hint comes back.
      if (hint === "unknown" && !this.unknownSent) {
        this.unknownSent = true
        track("scanner_card_unknown", {score: round(median), tcgdex_id: this.bestId})
      }
      this.show()
    }
  },

  // The report form is there unless analytics is off, cookies were rejected
  // or the narrow screen's cookie notice stands in its place (site.css).
  canReport() {
    const report = document.getElementById("report")
    return !!report && !report.hidden && getComputedStyle(report).display !== "none"
  },

  // What the guide frame holds now (only the card, not the rest of what the
  // camera sees), else the last photo the visitor picked, as a JPEG for the
  // report form, which shows it and sends it (and fills in `message` when the
  // visitor has written nothing). Drawing it again drops the photo's metadata.
  // A barcode's report brings the picture it was read in (`shot`, a canvas).
  async attachReportPhoto(message, shot = null) {
    const live = !shot && this.stream && this.video.readyState >= 2
    const source = shot || (live ? this.video : this.lastPhoto && await createImageBitmap(this.lastPhoto).catch(() => null))
    if (!source) return
    const region = live ? this.frameInVideo() : {x: 0, y: 0, width: source.width, height: source.height}
    const scale = Math.min(1, REPORT_PHOTO_SIDE / Math.max(region.width, region.height))
    const canvas = document.createElement("canvas")
    canvas.width = Math.round(region.width * scale)
    canvas.height = Math.round(region.height * scale)
    canvas.getContext("2d").drawImage(source, region.x, region.y, region.width, region.height, 0, 0, canvas.width, canvas.height)
    if (!live && !shot) source.close()
    canvas.toBlob(photo => {
      if (photo) document.dispatchEvent(new CustomEvent("report:photo", {detail: {photo, message}}))
    }, "image/jpeg", 0.85)
  },

  resetHint() {
    this.recent = []
    this.nearSince = null
    this.cardSince = null
    this.unknownSent = false
    this.hint = "none"
  },

  // A fresh worker: what the last one had in hand is gone with it.
  loadWorker() {
    clearTimeout(this.indexRetry)
    this.worker?.terminate()
    this.failed = false
    this.ready = false
    // The barcode reader: null while it loads, then whether it did.
    this.barcodes = null
    this.busy = false
    this.photoBusy = false
    this.photoRequest = null
    this.photoCrops = []
    this.workerStarted = performance.now()
    this.worker = new Worker(this.urls.worker, {type: "module"})
    this.worker.onmessage = ({data}) => this.onWorker(data)
    this.worker.onerror = event => this.fail("worker", event?.message)
    this.worker.postMessage({type: "init", urls: this.urls, threads: navigator.hardwareConcurrency})
    this.show()
  },

  // The worker could not load: the start button, or a photo, tries again,
  // and a newer index loads by itself.
  fail(stage = "init", message = null) {
    if (!this.failed) track("scanner_failed", {stage, message: message && String(message).slice(0, 120)})
    this.failed = true
    this.show()
    this.retryIndex()
  },

  // Asks the server for the current index after a while and loads it when it
  // is another one; the same one, or no answer (the socket reconnecting after
  // a deploy), waits for the next try. A new worker stops the tries.
  retryIndex() {
    clearTimeout(this.indexRetry)
    if (this.gone) return
    this.indexRetry = setTimeout(() => {
      this.pushEvent("urls", {})
        .then(({urls}) => {
          if (this.gone) return
          if (urls && urls.index !== this.urls.index) {
            this.urls = urls
            this.loadWorker()
          } else {
            this.retryIndex()
          }
        })
        .catch(() => this.retryIndex())
    }, INDEX_RETRY_MS)
  },

  onWorker(data) {
    if (data.type === "progress") {
      if (this.progress) this.progress.value = data.value
    } else if (data.type === "ready") {
      this.ready = true
      if (data.rows === 0) this.retryIndex()
      track("scanner_loaded", {load_ms: Math.round(performance.now() - this.workerStarted), rows: data.rows, threads: data.threads})
      this.input = data.input
      this.accept = data.accept
      this.tie = data.tie
      this.sibling = data.sibling
      if (this.progress) this.progress.value = 100
      this.show()
      if (this.pendingPhoto) this.scanPhoto(this.pendingPhoto)
    } else if (data.type === "barcodes") {
      this.barcodes = data.ok
      if (this.pendingPhoto && !this.photoBusy) this.scanPhoto(this.pendingPhoto)
    } else if (data.type === "barcode") {
      this.busy = false
      if (data.id === this.photoRequest) {
        this.photoCrops = []
        this.nameBarcode(data.code, "photo", this.photoBitmap)
        this.endPhoto()
      } else {
        this.nameBarcode(data.code, "camera", this.stream && this.video.readyState >= 2 ? this.video : null)
      }
    } else if (data.type === "embedded") {
      this.busy = false
      if (data.id === this.photoRequest) this.onPhoto(data.top)
      else this.decide(data.top)
    } else if (data.type === "language") {
      const r = data.result
      if (r && r.confidence >= 0.95)
        this.pushEvent("language", {id: data.card, language: r.language, confidence: r.confidence})
    } else if (data.type === "error") {
      // The language model runs beside the frames and never holds the worker.
      if (data.stage !== "language") this.busy = false
      if (data.stage === "init") this.fail("init", data.message)
      // A photo whose crop failed gives no answer.
      if (data.id && data.id === this.photoRequest) this.endPhoto()
    }
    // A photo waiting for the camera's frame in the worker goes next.
    if (!this.busy && this.photoCrops?.length) this.nextPhotoCrop()
  },

  async start() {
    if (this.failed) this.loadWorker()
    // One camera at a time: a second call while the browser asks is the first's.
    if (this.stream || this.camera === "starting") return
    if (!navigator.mediaDevices?.getUserMedia) {
      this.camera = "unsupported"
      return this.show()
    }
    this.wantCamera = true
    this.camera = "starting"
    this.show()
    let stream
    try {
      stream = await navigator.mediaDevices.getUserMedia({
        audio: false,
        video: {facingMode: {ideal: "environment"}, width: {ideal: 1280}, height: {ideal: 720}},
      })
    } catch (error) {
      this.wantCamera = false
      this.camera = error?.name === "NotAllowedError" || error?.name === "SecurityError" ? "denied" : "unsupported"
      track("scanner_camera_failed", {reason: this.camera, error: error?.name || null})
      return this.show()
    }
    // The page went to the background (or away) while the browser asked:
    // the camera comes back with the page.
    if (document.hidden || !this.el.isConnected) {
      stream.getTracks().forEach(t => t.stop())
      this.camera = "off"
      return this.show()
    }
    this.stream = stream
    this.camera = "on"
    // The visit's totals until the camera stops (scanner_stopped).
    this.session = {started: performance.now(), since: performance.now(), frames: 0, embedMs: 0, named: 0, barcodes: 0, best: 0, hints: new Set()}
    this.video.srcObject = this.stream
    await this.video.play().catch(() => {})
    const videoTrack = this.stream.getVideoTracks()[0]
    if (this.torch && videoTrack.getCapabilities?.().torch) this.torch.hidden = false
    this.show()
    this.loop()
  },

  stopCamera() {
    this.endSession()
    this.stream?.getTracks().forEach(t => t.stop())
    this.stream = null
    if (this.video) this.video.srcObject = null
    // The next camera starts dark.
    if (this.torch) {
      this.torch.hidden = true
      this.torch.setAttribute("aria-pressed", "false")
    }
    if (this.camera === "on") this.camera = "off"
    this.resetHint()
    this.show()
  },

  async toggleTorch() {
    const videoTrack = this.stream?.getVideoTracks()[0]
    if (!videoTrack) return
    const on = this.torch.getAttribute("aria-pressed") !== "true"
    try {
      await videoTrack.applyConstraints({advanced: [{torch: on}]})
      this.torch.setAttribute("aria-pressed", String(on))
    } catch (_e) { /* the camera refused: the button keeps its state */ }
  },

  loop() {
    let last = 0
    const tick = now => {
      if (!this.stream) return
      if (this.ready && !this.busy && !this.photoBusy && now - last >= FRAME_MS && this.video.readyState >= 2) {
        last = now
        this.sendFrame()
      }
      this.video.requestVideoFrameCallback ? this.video.requestVideoFrameCallback(tick) : requestAnimationFrame(tick)
    }
    this.video.requestVideoFrameCallback ? this.video.requestVideoFrameCallback(tick) : requestAnimationFrame(tick)
  },

  // The part of the video under the guide frame, in the video's own pixels.
  // The video fills its block (object-fit: cover), so part of it is cut off.
  frameInVideo() {
    const v = this.video.getBoundingClientRect()
    const f = this.frame.getBoundingClientRect()
    const vw = this.video.videoWidth, vh = this.video.videoHeight
    const scale = Math.max(v.width / vw, v.height / vh)
    const offsetX = (v.width - vw * scale) / 2, offsetY = (v.height - vh * scale) / 2
    return {
      x: (f.left - v.left - offsetX) / scale,
      y: (f.top - v.top - offsetY) / scale,
      width: f.width / scale,
      height: f.height / scale,
    }
  },

  // Pixels of a region of an image source, scaled to width × height.
  pixels(source, region, width, height) {
    this.canvas ||= document.createElement("canvas")
    this.canvas.width = width
    this.canvas.height = height
    const context = this.canvas.getContext("2d", {willReadFrequently: true})
    context.drawImage(source, region.x, region.y, region.width, region.height, 0, 0, width, height)
    return context.getImageData(0, 0, width, height).data.buffer
  },

  // One scanner_stopped per camera session: how long it ran, how fast the
  // phone embedded, how many cards it named and how close it came otherwise.
  endSession() {
    const session = this.session
    if (!session) return
    this.session = null
    track("scanner_stopped", {
      camera_seconds: Math.round((performance.now() - session.started) / 1000),
      frames: session.frames,
      embed_ms: session.frames ? Math.round(session.embedMs / session.frames) : null,
      cards_named: session.named,
      barcodes_named: session.barcodes,
      best_score: round(session.best),
      hints: [...session.hints].filter(h => h !== "none"),
    })
  },

  sendFrame() {
    const [height, width] = this.input
    const pixels = this.pixels(this.video, this.frameInVideo(), width, height)
    this.brightness = brightness(pixels)
    const whole = this.barcodePicture(this.video, this.video.videoWidth, this.video.videoHeight)
    this.busy = true
    this.frameSent = performance.now()
    this.worker.postMessage({type: "embed", id: ++this.requestId, pixels, width, height, barcode: whole}, whole ? [pixels, whole.pixels] : [pixels])
  },

  // The whole picture, for the worker to look for a barcode in, once it can.
  barcodePicture(source, sourceWidth, sourceHeight) {
    if (this.barcodes !== true || !sourceWidth || !sourceHeight) return null
    const scale = Math.min(1, BARCODE_SIDE / Math.max(sourceWidth, sourceHeight))
    const width = Math.max(1, Math.round(sourceWidth * scale)), height = Math.max(1, Math.round(sourceHeight * scale))
    return {pixels: this.pixels(source, {x: 0, y: 0, width: sourceWidth, height: sourceHeight}, width, height), width, height}
  },

  // A box's barcode: the LiveView shows its product, or says it does not know
  // the code. The same code still in the frame stays found, as a card does.
  // The picture it was read in is kept for a report (`source`, the video or
  // the photo, drawn at once: the camera moves on).
  nameBarcode(code, source, picture) {
    const now = performance.now()
    this.barcodeAt = now
    this.previousTied = []
    this.resetHint()
    this.hint = "barcode"
    const id = `ean:${code}`
    if (this.lastNamed.id === id && now - this.lastNamed.at < REPEAT_MS) {
      this.lastNamed.at = now
      return this.showFound()
    }
    this.lastNamed = {id, at: now}
    // Keyed by the code as the page shows it (a UPC-A gains its leading zero).
    let canvas = null
    if (picture) {
      canvas = document.createElement("canvas")
      canvas.width = picture.videoWidth || picture.width
      canvas.height = picture.videoHeight || picture.height
      canvas.getContext("2d").drawImage(picture, 0, 0, canvas.width, canvas.height)
    }
    this.barcodeShot = canvas && {ean: code.length === 12 ? `0${code}` : code, canvas}
    if (this.session && source === "camera") {
      this.session.barcodes++
      this.session.since = now
    }
    track("barcode_scanned", {ean: code, source})
    this.pushEvent("barcode", {code})
    navigator.vibrate?.(30)
    document.getElementById("scanner-results")?.scrollTo({top: 0})
    this.showFound()
  },

  // A card is named once two frames in a row agree, confidently.
  decide(top) {
    const best = top[0]
    const session = this.session
    if (session) {
      session.frames++
      session.embedMs += performance.now() - this.frameSent
      if (best && best.score > session.best) session.best = best.score
    }
    this.bestId = best?.id ?? null
    const tied = best && best.score >= this.accept ? this.tied(top).map(t => t.id) : []
    const previous = this.previousTied || []
    this.previousTied = tied
    const now = performance.now()
    // The named card still in the frame: it stays found, and is not named again.
    if (tied.includes(this.lastNamed.id) && now - this.lastNamed.at < REPEAT_MS) {
      this.lastNamed.at = now
      return this.showFound()
    }
    if (!(now - this.barcodeAt < BARCODE_QUIET_MS)) this.setHint(best ? best.score : 0, tied.length > 0)
    if (!tied.length || !previous.some(id => tied.includes(id))) return
    this.name(top, "camera")
    // A frame answered after the camera stopped has no picture left to read.
    if (this.stream && this.video.readyState >= 2) this.checkLanguage(best.id, this.video, this.frameInVideo())
  },

  // The best match and the printings of its picture close behind it.
  tied(top) {
    const [best, ...rest] = top
    const printings = rest.filter(t => t.sibling >= this.sibling && t.score >= best.score - this.tie)
    return [best, ...printings].slice(0, PRINTINGS)
  },

  name(top, source) {
    const tied = this.tied(top)
    // A photo's card too: a barcode read again after it is named again.
    this.lastNamed = {id: top[0].id, at: performance.now()}
    const session = this.session
    track("card_scanned", {
      tcgdex_id: top[0].id,
      score: round(top[0].score),
      printings: tied.length,
      source,
      // How long the visitor waited: since the camera started or the last card.
      wait_ms: source === "camera" && session ? Math.round(performance.now() - session.since) : null,
    })
    if (session && source === "camera") {
      session.named++
      session.since = performance.now()
    }
    this.pushEvent("scanned", {ids: tied.map(t => t.id), scores: tied.map(t => Math.round(t.score * 1000) / 1000)})
    navigator.vibrate?.(30)
    // A new card replaces the last one: the sheet scrolls back to its top.
    document.getElementById("scanner-results")?.scrollTo({top: 0})
    this.resetHint()
    this.showFound()
  },

  // The found state, for FOUND_MS after the card was last seen.
  showFound() {
    this.found = true
    this.show()
    clearTimeout(this.foundTimer)
    this.foundTimer = setTimeout(() => {
      this.found = false
      this.show()
    }, FOUND_MS)
  },

  // The card's language, read once from a sharp, large crop of it.
  checkLanguage(card, source, region) {
    const width = 630, height = 880
    const pixels = this.pixels(source, region, width, height)
    this.worker.postMessage({type: "language", card, pixels, width, height}, [pixels])
  },

  // A photo of a card (the file input): its centre at a few sizes, as the
  // card may fill all of it or under half (a card on a screen, a table); the most confident crop names it. The
  // camera waits meanwhile; a photo chosen during another waits for it.
  async scanPhoto(file) {
    if (!file || !this.worker) return
    if (this.failed) this.loadWorker()
    // The barcode reader comes just after the card model: a photo waits for it.
    if (!this.ready || this.photoBusy || this.barcodes === null) { this.pendingPhoto = file; return }
    this.pendingPhoto = null
    this.photoBusy = true
    const bitmap = await createImageBitmap(file).catch(() => null)
    if (!bitmap) return this.endPhoto()
    this.lastPhoto = file
    this.photoResults = []
    this.photoBest = 0
    this.photoCrops = PHOTO_CROPS.map(share => {
      const h = Math.min(bitmap.height * share, (bitmap.width * share * 88) / 63)
      const w = (h * 63) / 88
      return {x: (bitmap.width - w) / 2, y: (bitmap.height - h) / 2, width: w, height: h}
    })
    this.photoBitmap = bitmap
    // A camera frame still in the worker goes first; its answer sends the crop.
    if (!this.busy) this.nextPhotoCrop()
  },

  // The first crop brings the whole photo, for a barcode in it.
  nextPhotoCrop() {
    const first = this.photoCrops.length === PHOTO_CROPS.length
    const region = this.photoCrops.shift()
    this.photoRegion = region
    const [height, width] = this.input
    const pixels = this.pixels(this.photoBitmap, region, width, height)
    const whole = first ? this.barcodePicture(this.photoBitmap, this.photoBitmap.width, this.photoBitmap.height) : null
    this.photoRequest = ++this.requestId
    this.busy = true
    this.worker.postMessage({type: "embed", id: this.photoRequest, pixels, width, height, barcode: whole}, whole ? [pixels, whole.pixels] : [pixels])
  },

  // As with the camera's frames, two crops must agree on the card: the most
  // confident one names it when another confident crop ties with it.
  onPhoto(top) {
    if (top.length) this.photoBest = Math.max(this.photoBest, top[0].score)
    if (top.length && top[0].score >= this.accept) this.photoResults.push({top, region: this.photoRegion})
    if (this.photoCrops.length) return
    const [best, ...others] = this.photoResults.sort((a, b) => b.top[0].score - a.top[0].score)
    const tied = best ? this.tied(best.top).map(t => t.id) : []
    if (others.some(o => this.tied(o.top).some(t => tied.includes(t.id)))) {
      this.name(best.top, "photo")
      this.checkLanguage(best.top[0].id, this.photoBitmap, best.region)
    } else {
      track("scanner_photo_unnamed", {best_score: round(this.photoBest)})
    }
    this.endPhoto()
  },

  endPhoto() {
    this.photoBusy = false
    this.photoRequest = null
    this.photoCrops = []
    this.photoBitmap = null
    if (this.pendingPhoto) this.scanPhoto(this.pendingPhoto)
  },
}
// The mean brightness of RGBA pixels, from every 16th pixel: enough to tell a
// dark room.
function brightness(buffer) {
  const data = new Uint8ClampedArray(buffer)
  let sum = 0, count = 0
  for (let i = 0; i < data.length; i += 64) {
    sum += 0.299 * data[i] + 0.587 * data[i + 1] + 0.114 * data[i + 2]
    count++
  }
  return count ? sum / count : 255
}
