defmodule TcgCheap.Storage.ReportPhoto do
  @moduledoc """
  A photo sent with a report (`TcgCheapWeb.SiteComponents.report_form/1`),
  such as a card the scanner did not recognise.

  The browser uploads it straight to the storage bucket with a presigned POST
  form, so the photo never passes through the application. The form allows one
  JPEG of at most #{div(3_000_000, 1_000_000)} MB under a random key for a few
  minutes, and fixes its ACL as private: the object stays private in a bucket
  whose other objects are uploaded public-read
  (`TcgCheap.Storage.Service.PublicS3`), and `/img` never relays it
  (`TcgCheapWeb.StoredImageController`). An administrator opens it through a
  presigned URL that expires shortly after.
  """

  alias AshStorage.Service.Context
  alias TcgCheap.Storage

  @max_bytes 3_000_000
  @upload_ms :timer.minutes(5)
  @view_seconds 600
  @content_type "image/jpeg"

  @type upload :: %{url: String.t(), fields: [{String.t(), String.t()}]}

  @doc "A new photo id: 128 random bits, lowercase base32."
  @spec new_id() :: String.t()
  def new_id, do: 16 |> :crypto.strong_rand_bytes() |> Base.encode32(case: :lower, padding: false)

  @doc "Whether `id` has the shape `new_id/0` gives, so it can name no other object."
  @spec valid_id?(term()) :: boolean()
  def valid_id?(id), do: is_binary(id) and String.match?(id, ~r/\A[a-z2-7]{26}\z/)

  @doc """
  The presigned POST form that uploads the photo `id`: post `fields`, then
  the file as `file`. Signed here (AWS Signature Version 4 of a POST policy)
  rather than by `ReqS3.presign_form/1`, which also demands server-side
  encryption and dates its signature at the expiry.
  """
  @spec upload(String.t()) :: upload()
  def upload(id) do
    opts = service_opts()
    bucket = Keyword.fetch!(opts, :bucket)
    key = key(id, opts)
    region = Keyword.get(opts, :region, "us-east-1")
    {access_key_id, secret_access_key} = credentials(opts)

    now = DateTime.utc_now(:second)
    date = Calendar.strftime(now, "%Y%m%d")
    credential = "#{access_key_id}/#{date}/#{region}/s3/aws4_request"

    signed = [
      {"key", key},
      {"acl", "private"},
      {"Content-Type", @content_type},
      {"x-amz-algorithm", "AWS4-HMAC-SHA256"},
      {"x-amz-credential", credential},
      {"x-amz-date", Calendar.strftime(now, "%Y%m%dT%H%M%SZ")}
    ]

    policy =
      %{
        "expiration" => now |> DateTime.add(@upload_ms, :millisecond) |> DateTime.to_iso8601(),
        "conditions" =>
          [%{"bucket" => bucket}, ["content-length-range", 1, @max_bytes]] ++
            Enum.map(signed, fn {name, value} -> %{name => value} end)
      }
      |> Jason.encode!()
      |> Base.encode64()

    signature =
      ("AWS4" <> secret_access_key)
      |> hmac(date)
      |> hmac(region)
      |> hmac("s3")
      |> hmac("aws4_request")
      |> hmac(policy)
      |> Base.encode16(case: :lower)

    %{
      url: "#{Keyword.fetch!(opts, :endpoint_url)}/#{bucket}",
      fields: signed ++ [{"policy", policy}, {"x-amz-signature", signature}]
    }
  end

  @doc "Whether the photo `id` was uploaded."
  @spec exists?(String.t()) :: {:ok, boolean()} | {:error, term()}
  def exists?(id) do
    {service, opts} = Storage.service()
    service.exists?(key(id, []), Context.new(opts))
  end

  @doc "A URL that shows the photo `id` for #{div(@view_seconds, 60)} minutes."
  @spec view_url(String.t()) :: String.t()
  def view_url(id) do
    opts = service_opts()

    {access_key_id, secret_access_key} = credentials(opts)

    ReqS3.presign_url(
      bucket: Keyword.fetch!(opts, :bucket),
      key: key(id, opts),
      region: Keyword.get(opts, :region, "us-east-1"),
      endpoint_url: Keyword.fetch!(opts, :endpoint_url),
      expires: @view_seconds,
      access_key_id: access_key_id,
      secret_access_key: secret_access_key
    )
  end

  @doc "The origin the browser posts the upload form to, for the CSP's `connect-src`."
  @spec upload_origin() :: String.t()
  def upload_origin do
    %URI{scheme: scheme, host: host, port: port} = URI.parse(service_opts()[:endpoint_url])
    to_string(%URI{scheme: scheme, host: host, port: port})
  end

  defp service_opts do
    {_service, opts} = Storage.service()
    opts
  end

  defp key(id, opts), do: (Keyword.get(opts, :prefix) || "") <> "reports/#{id}.jpg"

  # As the service signs its requests: configured keys, else the environment's.
  defp credentials(opts) do
    {Keyword.get(opts, :access_key_id) || System.fetch_env!("AWS_ACCESS_KEY_ID"),
     Keyword.get(opts, :secret_access_key) || System.fetch_env!("AWS_SECRET_ACCESS_KEY")}
  end

  defp hmac(key, data), do: :crypto.mac(:hmac, :sha256, key, data)
end
