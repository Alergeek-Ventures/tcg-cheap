defmodule TcgCheapWeb.ReportPhotoController do
  @moduledoc """
  The report form's photo (`TcgCheap.Storage.ReportPhoto`): `create` signs an
  upload for a new id, `check` says whether it arrived (the bucket's own answer
  is opaque to the page), and `show` sends an administrator to the photo.

  `check` takes the token `create` gave, not the id: only an upload this
  server signed, for a few minutes, sends a request to the bucket, and a token
  checks as often in an hour as an address signs.
  """

  use TcgCheapWeb, :controller

  alias TcgCheap.Storage.ReportPhoto
  alias TcgCheapWeb.{AdminLoginLimiter, ClientAddress}

  @limiter TcgCheapWeb.ReportPhotoLimiter
  @token_salt "report photo"
  @token_seconds 600

  # Counted per address only: an empty identity adds no key of its own.
  def create(conn, _params) do
    case AdminLoginLimiter.reserve(@limiter, ClientAddress.get(conn), "") do
      :ok ->
        id = ReportPhoto.new_id()
        %{url: url, fields: fields} = ReportPhoto.upload(id)

        json(conn, %{
          token: Phoenix.Token.sign(conn, @token_salt, id),
          url: url,
          fields: Enum.map(fields, &Tuple.to_list/1),
          view: url(~p"/admin/report-photos/#{id}")
        })

      {:error, retry_after} ->
        conn
        |> put_resp_header("retry-after", Integer.to_string(retry_after))
        |> send_resp(429, "")
    end
  end

  def check(conn, %{"token" => token}) do
    with {:ok, id} <- Phoenix.Token.verify(conn, @token_salt, token, max_age: @token_seconds),
         :ok <- AdminLoginLimiter.reserve(@limiter, "check:" <> id, ""),
         {:ok, true} <- ReportPhoto.exists?(id) do
      send_resp(conn, 204, "")
    else
      _missing -> send_resp(conn, 404, "")
    end
  end

  def show(conn, %{"id" => id}) do
    if ReportPhoto.valid_id?(id),
      do: redirect(conn, external: ReportPhoto.view_url(id)),
      else: send_resp(conn, 404, "")
  end
end
