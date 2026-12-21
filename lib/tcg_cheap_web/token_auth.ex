defmodule TcgCheapWeb.TokenAuth do
  @moduledoc """
  Admits requests carrying `Authorization: Bearer <token>`, where the token is
  chosen by the `:token` option (`:mcp` for `MCP_API_TOKEN`, `:api` for
  `API_TOKEN`, both configured in `config/runtime.exs`).

  The token is compared in constant time. Without a configured token every
  request is refused. With `admit_loopback: true` (development) a request from
  this machine's loopback address needs no token. That trusts the TCP peer: a
  proxy on the same machine forwarding to the loopback address would pass its
  own clients through.
  """

  @behaviour Plug

  import Plug.Conn

  @impl true
  def init(opts) do
    %{
      token: Keyword.fetch!(opts, :token),
      realm: Keyword.get(opts, :realm, "tcg_cheap"),
      admit_loopback: Keyword.get(opts, :admit_loopback, false)
    }
  end

  @impl true
  def call(conn, %{admit_loopback: true} = opts) do
    if loopback?(conn.remote_ip), do: conn, else: authorize(conn, opts)
  end

  def call(conn, opts), do: authorize(conn, opts)

  defp authorize(conn, %{token: token_key, realm: realm}) do
    with expected when is_binary(expected) <- token(token_key),
         ["Bearer " <> given] <- get_req_header(conn, "authorization"),
         true <- Plug.Crypto.secure_compare(digest(given), digest(expected)) do
      conn
    else
      _ ->
        conn
        |> put_resp_header("www-authenticate", ~s(Bearer realm="#{realm}"))
        |> put_resp_content_type("application/json")
        |> send_resp(401, ~s({"error":"unauthorized"}))
        |> halt()
    end
  end

  defp loopback?({127, _, _, _}), do: true
  defp loopback?({0, 0, 0, 0, 0, 0, 0, 1}), do: true
  defp loopback?(_address), do: false

  # Equal-length digests keep the comparison from leaking the token length.
  defp digest(token), do: :crypto.hash(:sha256, token)

  defp token(:mcp), do: config()[:mcp_token]
  defp token(:api), do: config()[:api_token]

  defp config, do: Application.get_env(:tcg_cheap, __MODULE__, [])
end
