// The card scanner's recogniser, a module worker (assets/js/hooks/card_scanner.js
// starts it). It loads ONNX Runtime Web, the embedding model and the index of
// every card's embedding once, then names the card in each camera crop it is
// sent: the crop's embedding against every card's, best first. A frame may
// come with the whole picture too, where it first looks for a product's
// barcode (zxing-wasm); a barcode found names the box, and the card crop is
// not embedded. Nothing leaves the browser.

let ort, session, languageSession, barcodeReader, meta, index

// The index file: uint32 rows, uint32 dim, float32 scale per row, then int8
// rows (each row's values divided by its scale and rounded).
const parseIndex = buffer => {
  const [rows, dim] = new Uint32Array(buffer, 0, 2)
  const scales = new Float32Array(buffer, 8, rows)
  const data = new Int8Array(buffer, 8 + rows * 4, rows * dim)
  return {rows, dim, scales, data}
}

// Downloads a file, reporting its share of all the bytes the scanner needs.
const download = async (url, onBytes) => {
  const response = await fetch(url)
  if (!response.ok) throw new Error(`${url}: ${response.status}`)
  const reader = response.body.getReader()
  const chunks = []
  let size = 0
  for (;;) {
    const {done, value} = await reader.read()
    if (done) break
    chunks.push(value)
    size += value.length
    onBytes(value.length)
  }
  const bytes = new Uint8Array(size)
  let at = 0
  for (const chunk of chunks) { bytes.set(chunk, at); at += chunk.length }
  return bytes.buffer
}

const init = async ({urls, threads}) => {
  let received = 0
  const total = urls.expected_bytes || 1
  const onBytes = n => {
    received += n
    postMessage({type: "progress", value: Math.min(99, Math.round((received / total) * 100))})
  }
  ort = await import(urls.ort)
  ort.env.wasm.wasmPaths = {mjs: new URL(urls.ort_mjs, location.href).href, wasm: new URL(urls.ort_wasm, location.href).href}
  ort.env.wasm.numThreads = self.crossOriginIsolated ? Math.min(4, threads || 4) : 1
  const [model, indexBuffer, ids] = await Promise.all([
    download(urls.model, onBytes),
    download(urls.index, onBytes),
    fetch(urls.ids).then(r => r.json()),
  ])
  meta = ids.model
  meta.ids = ids.ids
  index = parseIndex(indexBuffer)
  session = await ort.InferenceSession.create(model, {executionProviders: ["wasm"], graphOptimizationLevel: "all"})
  if (meta.ids.length !== index.rows) throw new Error("the index and its ids differ")
  // The browser's model must embed into the index's space: one blank crop shows its size.
  const probe = await session.run({[session.inputNames[0]]: tensor(new Uint8ClampedArray(meta.width * meta.height * 4), meta.width, meta.height, meta.mean, meta.std)})
  if (probe[session.outputNames[0]].data.length !== index.dim) throw new Error("the model and the index differ in size")
  postMessage({type: "ready", input: [meta.height, meta.width], accept: meta.accept, tie: meta.tie, sibling: meta.sibling, threads: ort.env.wasm.numThreads, rows: index.rows})
  // The language model is small and only needed once a card is named.
  download(urls.language_model, () => {})
    .then(buffer => ort.InferenceSession.create(buffer, {executionProviders: ["wasm"]}))
    .then(s => { languageSession = s })
    .catch(() => {})
  // The barcode reader too: frames bring the whole picture once it is here.
  // Its own default fetches the .wasm from a CDN, so the page names ours.
  import(urls.zxing)
    .then(async zxing => {
      const wasm = new URL(urls.zxing_wasm, location.href).href
      await zxing.prepareZXingModule({overrides: {locateFile: (path, prefix) => path.endsWith(".wasm") ? wasm : prefix + path}, fireImmediately: true})
      barcodeReader = zxing
      postMessage({type: "barcodes", ok: true})
    })
    .catch(() => postMessage({type: "barcodes", ok: false}))
}

// A retail barcode in the picture (EAN-13, or UPC-A as US boxes print it):
// its digits, or null. The check digit and zxing's own checks stand behind
// one reading. A reader that fails leaves the frame to the card model.
const barcode = async ({pixels, width, height}) => {
  if (!barcodeReader) return null
  try {
    const found = await barcodeReader.readBarcodes(new ImageData(new Uint8ClampedArray(pixels), width, height), {formats: ["EAN13", "UPCA"], maxNumberOfSymbols: 1})
    return found.find(result => result.isValid)?.text || null
  } catch (_error) {
    return null
  }
}

// RGBA pixels (width × height) to a normalised CHW float tensor.
const tensor = (rgba, width, height, mean, std) => {
  const plane = width * height
  const data = new Float32Array(3 * plane)
  for (let i = 0; i < plane; i++) {
    data[i] = (rgba[i * 4] / 255 - mean[0]) / std[0]
    data[plane + i] = (rgba[i * 4 + 1] / 255 - mean[1]) / std[1]
    data[2 * plane + i] = (rgba[i * 4 + 2] / 255 - mean[2]) / std[2]
  }
  return new ort.Tensor("float32", data, [1, 3, height, width])
}

// The cards nearest the embedding: [[row, similarity], …], best first.
const nearest = (embedding, k) => {
  const {rows, dim, scales, data} = index
  const best = []
  for (let r = 0; r < rows; r++) {
    let dot = 0
    const base = r * dim
    for (let d = 0; d < dim; d++) dot += data[base + d] * embedding[d]
    const score = dot * scales[r]
    if (best.length < k || score > best[best.length - 1][1]) {
      best.push([r, score])
      best.sort((a, b) => b[1] - a[1])
      if (best.length > k) best.pop()
    }
  }
  return best
}

// How alike the index holds two cards' pictures: the cosine of their rows.
// A reprint's row is a near copy of the original's.
const rowSimilarity = (a, b) => {
  const {dim, scales, data} = index
  let dot = 0
  for (let d = 0; d < dim; d++) dot += data[a * dim + d] * data[b * dim + d]
  return dot * scales[a] * scales[b]
}

const embed = async ({pixels, width, height}) => {
  const started = performance.now()
  const input = tensor(new Uint8ClampedArray(pixels), width, height, meta.mean, meta.std)
  const output = await session.run({[session.inputNames[0]]: input})
  const raw = output[session.outputNames[0]].data
  let norm = 0
  for (let i = 0; i < raw.length; i++) norm += raw[i] * raw[i]
  norm = Math.sqrt(norm) || 1
  const embedding = new Float32Array(raw.length)
  for (let i = 0; i < raw.length; i++) embedding[i] = raw[i] / norm
  // Each candidate says how alike the index holds it and the best: the page
  // offers the printings of the best's picture among them.
  const found = nearest(embedding, 16)
  const top = found.map(([row, score]) => ({id: meta.ids[row], score, sibling: rowSimilarity(found[0][0], row)}))
  return {top, ms: Math.round(performance.now() - started)}
}

const LANGUAGES = ["en", "fr", "de", "es", "it", "pt", "ja", "ko", "zh-Hans", "zh-Hant", "th", "id"]

// The language model reads the name bar, the foot and the rules text of the
// upright card, stacked: 448 × (80 + 80 + 176).
const language = async ({pixels, width, height}) => {
  if (!languageSession) return null
  const source = new OffscreenCanvas(width, height)
  source.getContext("2d").putImageData(new ImageData(new Uint8ClampedArray(pixels), width, height), 0, 0)
  const parts = [[0, 0.02, 0.75, 0.11, 80], [0, 0.88, 0.75, 0.99, 80], [0.04, 0.58, 0.96, 0.84, 176]]
  const canvas = new OffscreenCanvas(448, 336)
  const context = canvas.getContext("2d")
  let y = 0
  for (const [x0, y0, x1, y1, h] of parts) {
    context.drawImage(source, x0 * width, y0 * height, (x1 - x0) * width, (y1 - y0) * height, 0, y, 448, h)
    y += h
  }
  const input = tensor(context.getImageData(0, 0, 448, 336).data, 448, 336, [0.485, 0.456, 0.406], [0.229, 0.224, 0.225])
  const output = await languageSession.run({[languageSession.inputNames[0]]: input})
  const logits = output[languageSession.outputNames[0]].data
  let max = -Infinity
  for (const l of logits) max = Math.max(max, l)
  let sum = 0
  for (const l of logits) sum += Math.exp(l - max)
  let best = 0
  for (let i = 1; i < logits.length; i++) if (logits[i] > logits[best]) best = i
  return {language: LANGUAGES[best], confidence: 1 / sum}
}

onmessage = async ({data}) => {
  try {
    if (data.type === "init") await init(data)
    else if (data.type === "embed") {
      const code = data.barcode && await barcode(data.barcode)
      if (code) postMessage({type: "barcode", id: data.id, code})
      else postMessage({type: "embedded", id: data.id, ...(await embed(data))})
    }
    else if (data.type === "language") postMessage({type: "language", id: data.id, card: data.card, result: await language(data)})
  } catch (error) {
    postMessage({type: "error", stage: data.type, id: data.id, message: String(error && error.message || error)})
  }
}
