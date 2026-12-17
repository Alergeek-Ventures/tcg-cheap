defmodule TcgCheapWeb.ScannerAssets do
  @moduledoc """
  The files the card scanner downloads into the browser, which recognises a
  card on its own (`assets/js/hooks/card_scanner.js` and
  `priv/static/scanner/worker.js`): ONNX Runtime Web, the embedding model, the
  index of every card's embedding with the card ids in its order, the
  language model and zxing-wasm, which reads the barcodes of boxes. The worker, the runtime and the language model are static
  files with digested names; the model and the index come from
  `TcgCheapWeb.ScannerAssetController` under names of their content, cached by
  the browser for a year. The server does no recognition.
  """

  use TcgCheapWeb, :verified_routes

  alias TcgCheap.Cards.{ScannerIndex, ScannerModel}

  @doc "The URLs the scanner element hands to its hook, as JSON in a data attribute."
  @spec urls() :: map() | nil
  def urls do
    case ScannerIndex.current() do
      {:ok, index} ->
        %{
          worker: ~p"/scanner/worker.js",
          ort: ~p"/scanner/ort/ort.wasm.min.mjs",
          ort_mjs: ~p"/scanner/ort/ort-wasm-simd-threaded.mjs",
          ort_wasm: ~p"/scanner/ort/ort-wasm-simd-threaded.wasm",
          model: "/scanner/model/#{index.model.browser.version}.onnx",
          index: "/scanner/index/#{index.version}.bin",
          ids: "/scanner/index/#{index.version}.json",
          language_model: ~p"/scanner/language.onnx",
          # The barcode reader's module imports its share.js by a relative
          # name, which the digest does not rewrite: the version's directory
          # keeps an older module from importing a newer share.js.
          zxing: ~p"/scanner/zxing-3.1.9/reader/index.js",
          zxing_wasm: ~p"/scanner/zxing-3.1.9/zxing_reader.wasm",
          expected_bytes: expected_bytes(index)
        }

      # Without a model declaration (or before the migration) the page still
      # loads and its hook says the browser cannot scan.
      {:error, _reason} ->
        nil
    end
  end

  # The model's and the index's sizes, for the download's progress bar.
  defp expected_bytes(index) do
    model_size =
      case File.stat(ScannerModel.browser_path()) do
        {:ok, %{size: size}} -> size
        {:error, _} -> 0
      end

    model_size + byte_size(index.binary)
  end
end
