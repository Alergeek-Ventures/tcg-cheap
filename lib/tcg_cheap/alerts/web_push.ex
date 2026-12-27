defmodule TcgCheap.Alerts.WebPush do
  @moduledoc """
  Sends a notification to a browser through its push service: the message is
  encrypted for the subscription's keys (RFC 8291, one `aes128gcm` record of
  RFC 8188) and the request is signed with our VAPID key (RFC 8292). Without
  a `key` (VAPID_PRIVATE_KEY) the guide offers no alerts.
  """

  @curve :secp256r1
  @record_size 4096
  # How long a push service keeps the message for a browser that is off. The
  # price is of today's read, so not longer than a day.
  @ttl_s 24 * 60 * 60
  # RFC 8292 allows at most 24 hours.
  @token_lifetime_s 12 * 60 * 60

  # Chrome and other Chromium browsers, Firefox, Safari, Edge on Windows.
  @push_hosts ~w(fcm.googleapis.com updates.push.services.mozilla.com web.push.apple.com)
  @push_domains ~w(.push.services.mozilla.com .push.apple.com .notify.windows.com)

  @type subscription :: %{
          required(:endpoint) => String.t(),
          required(:p256dh) => String.t(),
          required(:auth) => String.t(),
          optional(atom()) => term()
        }

  @doc "The public key a browser subscribes with, nil without a configured key."
  @spec public_key() :: String.t() | nil
  def public_key do
    with %{key: <<_::binary-size(32)>> = key} <- config() do
      {public, _private} = :crypto.generate_key(:ecdh, @curve, key)
      encode(public)
    else
      _no_key -> nil
    end
  end

  @doc "Whether the address is a known browser's push service, over HTTPS."
  @spec push_service?(term()) :: boolean()
  def push_service?(endpoint) when is_binary(endpoint) do
    case URI.new(endpoint) do
      {:ok, %URI{scheme: "https", host: host, port: 443, userinfo: nil}} when is_binary(host) ->
        host in @push_hosts or String.ends_with?(host, @push_domains)

      _other ->
        false
    end
  end

  def push_service?(_endpoint), do: false

  @doc "Whether the keys are a subscription's: a P-256 point and a 16-byte secret."
  @spec keys?(term(), term()) :: boolean()
  def keys?(p256dh, auth) when is_binary(p256dh) and is_binary(auth) do
    with {:ok, <<4, _::binary-size(64)>> = point} <- decode(p256dh),
         {:ok, <<_::binary-size(16)>>} <- decode(auth) do
      point?(point)
    else
      _other -> false
    end
  end

  def keys?(_p256dh, _auth), do: false

  @doc """
  Sends `payload` to the subscription. `:gone` when the browser no longer has
  it (the visitor blocked notifications or cleared the site's data).
  """
  @spec send(subscription(), String.t()) :: :ok | :gone | {:error, term()}
  def send(subscription, payload) do
    %{key: key, subject: subject} = config = config()

    request =
      Req.new(
        url: subscription.endpoint,
        method: :post,
        body: encrypt(payload, subscription),
        headers: [
          {"content-encoding", "aes128gcm"},
          {"content-type", "application/octet-stream"},
          {"ttl", Integer.to_string(@ttl_s)},
          {"authorization", authorization(subscription.endpoint, key, subject)}
        ],
        redirect: false,
        retry: false
      )

    case Req.request(request, Map.get(config, :req_options, [])) do
      {:ok, %{status: status}} when status in 200..299 -> :ok
      {:ok, %{status: status}} when status in [404, 410] -> :gone
      {:ok, %{status: status}} -> {:error, {:status, status}}
      {:error, error} -> {:error, error}
    end
  end

  # The body of RFC 8291, section 4: the header (salt, record size, our
  # one-time public key) and the only record, its padding delimiter 2.
  defp encrypt(payload, %{p256dh: p256dh, auth: auth}) do
    {:ok, browser_key} = decode(p256dh)
    {:ok, auth} = decode(auth)
    {public, private} = :crypto.generate_key(:ecdh, @curve)
    salt = :crypto.strong_rand_bytes(16)

    secret =
      hkdf(
        auth,
        :crypto.compute_key(:ecdh, browser_key, private, @curve),
        "WebPush: info" <> <<0>> <> browser_key <> public,
        32
      )

    key = hkdf(salt, secret, "Content-Encoding: aes128gcm" <> <<0>>, 16)
    nonce = hkdf(salt, secret, "Content-Encoding: nonce" <> <<0>>, 12)

    {encrypted, tag} =
      :crypto.crypto_one_time_aead(:aes_128_gcm, key, nonce, payload <> <<2>>, "", true)

    salt <> <<@record_size::32, byte_size(public)>> <> public <> encrypted <> tag
  end

  # HKDF-SHA-256 (RFC 5869) of at most one hash's length.
  defp hkdf(salt, secret, info, length) do
    extracted = :crypto.mac(:hmac, :sha256, salt, secret)
    binary_part(:crypto.mac(:hmac, :sha256, extracted, info <> <<1>>), 0, length)
  end

  # The push service learns who sends, from a token only our key can sign.
  defp authorization(endpoint, key, subject) do
    %URI{scheme: scheme, host: host} = URI.parse(endpoint)

    claims = %{
      aud: "#{scheme}://#{host}",
      exp: System.system_time(:second) + @token_lifetime_s,
      sub: subject
    }

    unsigned =
      encode(Jason.encode!(%{typ: "JWT", alg: "ES256"})) <> "." <> encode(Jason.encode!(claims))

    token = unsigned <> "." <> encode(es256(unsigned, key))
    "vapid t=#{token}, k=#{public_key()}"
  end

  # JWS wants the two numbers of the signature side by side, not in DER.
  defp es256(message, key) do
    {:"ECDSA-Sig-Value", r, s} =
      :public_key.der_decode(
        :"ECDSA-Sig-Value",
        :crypto.sign(:ecdsa, :sha256, message, [key, @curve])
      )

    <<r::256, s::256>>
  end

  # Erlang refuses a point off the curve only when it is used.
  defp point?(point) do
    {_public, private} = :crypto.generate_key(:ecdh, @curve)
    is_binary(:crypto.compute_key(:ecdh, point, private, @curve))
  rescue
    ErlangError -> false
  end

  defp encode(binary), do: Base.url_encode64(binary, padding: false)
  defp decode(text), do: Base.url_decode64(text, padding: false)

  defp config, do: :tcg_cheap |> Application.get_env(__MODULE__, []) |> Map.new()
end
