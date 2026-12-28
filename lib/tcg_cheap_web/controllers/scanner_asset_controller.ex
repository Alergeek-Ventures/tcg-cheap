defmodule TcgCheapWeb.ScannerAssetController do
  @moduledoc """
  Serves the card scanner's files under versioned names: the browser's model
  at `/scanner/model/:version.onnx` (the version `priv/scanner/model.json`
  declares for it, which a new model file must change) and the index at
  `/scanner/index/:version.bin` (a hash of its content, with its ids at
  `.json`). A version never changes its bytes, so the answers are immutable.
  Only the current version is served: an older one is a 404, never another
  version's file, since the model, the vectors and the ids must belong together.
  No session, cookies or CSRF token: the browser's worker downloads these.
  """

  use TcgCheapWeb, :controller

  alias Plug.Conn.Adapter
  alias TcgCheap.Cards.{ScannerIndex, ScannerModel}

  @index_file ~r/\A([0-9a-f]{16})\.(bin|json)\z/
  @model_file ~r/\A([A-Za-z0-9][A-Za-z0-9._-]{0,99})\.onnx\z/
  @immutable "public, max-age=31536000, immutable"

  @doc "The index of every card's embedding, as the binary or its ids' JSON."
  def index(conn, %{"file" => file}) do
    case Regex.run(@index_file, file) do
      [_, version, extension] -> index_asset(conn, version, extension)
      _invalid -> not_found(conn)
    end
  end

  @doc "The browser's ONNX model."
  def model(conn, %{"file" => file}) do
    case Regex.run(@model_file, file) do
      [_, version] -> model_asset(conn, version)
      _invalid -> not_found(conn)
    end
  end

  defp index_asset(conn, version, extension) do
    case ScannerIndex.current() do
      {:ok, %{version: ^version} = index} ->
        conn
        |> send_cached(
          if(extension == "bin", do: index.binary, else: index.json),
          content_type(extension)
        )

      _other ->
        not_found(conn)
    end
  end

  defp model_asset(conn, version) do
    case ScannerModel.load() do
      {:ok, %{browser: %{version: ^version}}} ->
        path = ScannerModel.browser_path()

        if File.regular?(path),
          do: send_model(conn, path),
          else: not_found(conn)

      _other ->
        not_found(conn)
    end
  end

  defp content_type("bin"), do: "application/octet-stream"
  defp content_type("json"), do: "application/json"

  defp send_cached(conn, body, type) do
    conn
    |> put_resp_header("cache-control", @immutable)
    |> put_resp_header("x-content-type-options", "nosniff")
    |> put_resp_content_type(type, nil)
    |> send_resp(200, body)
  end

  # The model is sent from disk: the file itself is what the browser caches
  # for a year under that name.
  defp send_model(conn, path) do
    conn
    |> put_resp_header("cache-control", @immutable)
    |> put_resp_header("x-content-type-options", "nosniff")
    |> put_resp_content_type("application/octet-stream", nil)
    |> send_file(200, path)
  rescue
    # A client that leaves during the transfer has had its 200. Plug notes a
    # response as sent only after the whole file, so without this note Phoenix
    # would render a 500 for it that nobody receives. Bandit still gets the
    # error and closes the connection.
    error in Bandit.TransportError ->
      send(self(), Adapter.already_sent())
      reraise error, __STACKTRACE__
  end

  defp not_found(conn), do: send_resp(conn, 404, "Not found")
end
