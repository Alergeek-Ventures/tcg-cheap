defmodule TcgCheap.Sealed.ShopFeed do
  @moduledoc """
  The contract of a shop feed client and the hardening every client shares.

  A shop's `source` is the client module that reads its feed
  (`TcgCheap.Sealed.ShopFeed.WooCommerce`, `TcgCheap.Sealed.ShopFeed.Shopify`,
  `TcgCheap.Sealed.ShopFeed.WooCommerceExport`,
  `TcgCheap.Sealed.ShopFeed.GoogleFeed`, `TcgCheap.Sealed.ShopFeed.CeneoFeed`,
  `TcgCheap.Sealed.ShopFeed.ZboziFeed`,
  `TcgCheap.Sealed.ShopFeed.IdoSell`, `TcgCheap.Sealed.ShopFeed.PrestaShop`, and the readers of
  HTML listings, mostly built on `TcgCheap.Sealed.ShopFeed.HtmlListing`); a new kind
  of feed is one more module implementing this behaviour.

  Requests go only to the shop's fixed HTTPS host (its `feed_host`, when
  set), one at a time with a short pause before each (several shops refuse
  quick successive requests; a client may ask for a longer one, and so may
  the host's robots.txt `Crawl-delay`), follow no redirects and read at most
  5 MB per page, or more where a client asks for it (a whole-shop XML export).
  Every request is the bot's (`TcgCheap.Bot`): it carries the bot's User-Agent
  and Web Bot Auth signature, and it is made only where the host's robots.txt
  allows. A policy reason (a path robots.txt disallows, a 401, a 403 or a
  challenge, a `Retry-After` longer than the wait a client allows) ends the
  whole fetch at once and is returned as the fetch's error; for an optional
  request only a refusal (401, 403, challenge) and a robots.txt problem do so:
  a path robots.txt disallows is not requested, and a long `Retry-After` is
  remembered, and both are just a request not read (the host is not asked an
  optional request again while that wait lasts; the fetch's required requests
  wait for it), and a product's page that robots.txt disallows is left to its
  reader (`product_page/5`); `TcgCheap.Sealed.FetchWorker` does not retry it at once. A
  rate-limited (429) or unavailable (503) request with a short `Retry-After`
  is repeated once after it; with no `Retry-After` a 429 is repeated after
  10 s and then fails, and `TcgCheap.Sealed.FetchWorker` retries it minutes
  later. A fetch run by that
  worker passes a `:journal` in its `req_options` (`TcgCheap.Sealed.FetchJournal`),
  which keeps the responses already read so that a restarted fetch does not
  read them again. Every product field
  is untrusted: products with an invalid id, title, URL, price or availability
  are skipped and counted in a warning. Any transport, status, pagination or
  shape problem fails the whole fetch so that
  a partial catalogue is never mistaken for a complete one. That holds for the
  page of one product too, where it decides about the offer (`product_page/5`):
  an offer leaves the result when the shop says so, not because the shop did
  not answer. Only the job's last attempt gives up a few such pages and leaves
  their offers out, so that one broken page does not hold back the whole shop;
  the next fetch asks for them again. A fetch that failed on every attempt stores
  nothing, and the shop's last offers stay until they age out
  (`TcgCheap.Sealed.current_for_seconds/0`).
  """

  require Logger

  alias TcgCheap.{Bot, BoundedRequest}
  alias TcgCheap.Sealed.{FetchJournal, Matcher, Shop}

  @request_pause_ms 1_000
  # Kept short by default: a wait holds up the shops queued behind this one,
  # and the job must stay within its 5-minute timeout.
  @max_retry_after_ms 10_000
  @max_body_bytes 5_000_000
  # The answers that say a product's page is not there: 404, 410, and a redirect,
  # which is not followed.
  @gone [404, 410, 301, 302, 303, 307, 308]
  # The failures a product's page may be given up for on the last attempt. Not a
  # 429: it is about the shop, not the page.
  @unanswered [:transport, :response_too_large | Enum.to_list(201..599) -- [429 | @gone]]
  # How many pages may be given up: this many, or this percent of those the
  # fetch asks for when that is more. More mean that the shop is down.
  @max_given_up 2
  @max_given_up_percent 2
  @max_title_length 300
  @max_url_length 2_000
  @product_id ~r/\A[A-Za-z0-9_-]{1,40}\z/
  @decimal_price ~r/\A[0-9]{1,9}(?:\.[0-9]{1,2})?\z/
  @spaces ~r/\s+/u
  @entity ~r/&(#x[0-9a-f]{1,6}|#[0-9]{1,7}|[a-z]{2,8});/i
  @https_url ~r/\Ahttps:\/\/[^\s]+\z/
  # Shops list products they cannot price yet (pre-orders) at a token 0.01 zł;
  # no sealed product costs under 1 zł, so a lower price is no price.
  @min_price Decimal.new(1)

  # A pre-order is never in stock; feeds that cannot tell leave `preorder` out.
  # `market_prices`: what the offer costs buyers of other countries, by
  # country, where the shop prices them apart (`Shop.deliveries`).
  @type offer :: %{
          optional(:preorder) => boolean(),
          optional(:kind) => :single | :sealed,
          optional(:category) => String.t() | nil,
          optional(:market_prices) => %{
            String.t() => %{price: Decimal.t(), currency: String.t()}
          },
          shop_product_id: String.t(),
          title: String.t(),
          url: String.t(),
          image_url: String.t() | nil,
          ean: String.t() | nil,
          price: Decimal.t(),
          in_stock: boolean()
        }

  @doc """
  Fetches every sealed product and configured single the shop currently lists. `req_options` are
  merged into each request (a `Req.Test` plug, for instance). A client that
  reads singles with requests of their own answers `{:partial, offers,
  reason}` when only those failed, so the sealed offers are still stored
  (`with_singles/3`).
  """
  @callback fetch(Shop.t(), req_options :: keyword()) ::
              {:ok, [offer()]} | {:partial, [offer()], term()} | {:error, term()}

  @doc """
  The hosts the shop's product images may be shown from; a client states them
  only when they are not just the shop's own host (see `image_hosts/1`).
  """
  @callback image_hosts(Shop.t()) :: [String.t()]

  @optional_callbacks image_hosts: 1

  @doc """
  The hosts the shop's product images may be shown from: those its client
  states, else the shop's own host; none for a shop with `images: false`,
  whose offers carry no image (`offers/3`).
  """
  @spec image_hosts(Shop.t()) :: [String.t()]
  def image_hosts(%Shop{images: false}), do: []

  def image_hosts(%Shop{source: source, host: host} = shop) do
    Code.ensure_loaded(source)
    if function_exported?(source, :image_hosts, 1), do: source.image_hosts(shop), else: [host]
  end

  @doc """
  GETs `path` on the shop's host (or `feed_host`), a pause
  (`pause_ms`, default #{@request_pause_ms} ms, or the host's `Crawl-delay` when that is longer)
  after the host's last request, and
  returns the 200 response with its raw body, at
  most `max_body_bytes` long (default 5 MB), over the HTTP `protocols` given
  (default HTTP/1.1). A 429 or 503 is retried after a `Retry-After` of at most
  `max_retry_after_ms` (default #{@max_retry_after_ms} ms). A response the fetch's
  journal holds is returned without a request or a pause. With `optional: true`
  (a request the fetch can do without) the journal also keeps a failure, so the
  request is not made again in the same fetch. A required request names the
  failures its reader goes on without, which the journal keeps the same way, in
  `kept_failures`: HTTP statuses, or the name of another reason
  (`:robots_disallowed`, `:transport`). A refusal or a wait the shop asks for
  still ends the fetch.
  """
  @spec get(Shop.t(), String.t(), keyword(), keyword(), [
          {:kept_failures, [pos_integer() | atom()]}
          | {:max_body_bytes, pos_integer()}
          | {:max_retry_after_ms, pos_integer()}
          | {:optional, boolean()}
          | {:pause_ms, pos_integer()}
          | {:protocols, [:http1 | :http2]}
        ]) ::
          {:ok, Req.Response.t()} | {:error, term()}
  def get(%Shop{} = shop, path, params, req_options, opts \\ []) do
    {journal, req_options} = Keyword.pop(req_options, :journal)
    {optional, opts} = Keyword.pop(opts, :optional, false)
    {kept_failures, opts} = Keyword.pop(opts, :kept_failures, [])
    # The policy reasons that do not end the fetch.
    tolerated = if optional, do: [:robots_disallowed, :retry_after], else: kept_failures

    case FetchJournal.through(
           journal,
           path,
           params,
           fn -> request(shop, path, params, req_options, opts, tolerated) end,
           optional: optional,
           kept_failures: kept_failures
         ) do
      {:ok, %Req.Response{} = response} -> {:ok, response}
      {:error, reason} -> {:error, reason}
    end
  end

  @doc """
  Reads the page of one product, which decides about its offer. `:gone`: the
  shop says there is no such page (404, 410, or a redirect, which is not
  followed), and the journal keeps that answer. `{:error, {:robots_disallowed,
  path}}`: the page is closed to the bot, now and on the next attempt. Any other
  error means the shop did not answer for the product (a timeout, a 5xx): the
  reader ends with it instead of leaving the offer out, and the next attempt asks
  for the page again.

  `:given_up`: the same on the job's last attempt, for at most #{@max_given_up} pages or
  #{@max_given_up_percent} % of the `total` product pages the fetch asks for, whichever is more: the
  reader leaves the offer out and goes on. `opts` as for `get/5`.
  """
  @spec product_page(Shop.t(), String.t(), pos_integer(), keyword(), keyword()) ::
          {:ok, Req.Response.t()} | :gone | :given_up | {:error, term()}
  def product_page(shop, path, total, req_options, opts \\ []) do
    journal = req_options[:journal]
    may_give_up = if FetchJournal.last_attempt?(journal), do: @unanswered, else: []
    opts = [kept_failures: [:robots_disallowed | @gone] ++ may_give_up] ++ opts

    case get(shop, path, [], req_options, opts) do
      {:ok, response} ->
        {:ok, response}

      {:error, {:http_status, status}} when status in @gone ->
        :gone

      {:error, reason} ->
        Logger.warning("sealed fetch #{shop.key}: #{path} not read: #{inspect(reason)}")

        if FetchJournal.kept_failure?(reason, may_give_up) and
             FetchJournal.give_up_page(journal) <= max_given_up(total),
           do: :given_up,
           else: {:error, reason}
    end
  end

  defp max_given_up(total), do: max(@max_given_up, div(total * @max_given_up_percent, 100))

  # A reason the bot's policy ends the shop's fetch with (`TcgCheap.Bot`) leaves
  # the client at once (`ended/2`): the shop is not asked again.
  defp request(shop, path, params, req_options, opts, tolerated) do
    host = shop.feed_host || shop.host
    max_body_bytes = Keyword.get(opts, :max_body_bytes, @max_body_bytes)
    max_retry_after_ms = Keyword.get(opts, :max_retry_after_ms, @max_retry_after_ms)
    pause_ms = Keyword.get(opts, :pause_ms, @request_pause_ms)
    protocols = Keyword.get(opts, :protocols, [:http1])

    # The URL that is requested is the one robots.txt is asked about.
    {url, target} = Bot.request_url(host, path, params)

    request =
      [
        url: url,
        decode_body: false,
        into: &bounded_body(&1, &2, max_body_bytes),
        connect_options: [timeout: 5_000, protocols: protocols],
        # A slow shop's Store API can take over 40 s to answer.
        receive_timeout: 60_000,
        # The whole response, where `receive_timeout` is one read: long enough for
        # the largest exports from a slow shop. Over HTTP/2 `receive_timeout` is
        # already the limit of the whole request.
        request_timeout: :timer.minutes(5),
        adapter: BoundedRequest,
        redirect: false,
        retry: Bot.retry_step(max_retry_after_ms),
        max_retries: 1
      ]
      |> Bot.new()
      |> Req.merge(req_options)

    # Waits for the host's turn: the larger of the shop's `Crawl-delay` and the
    # client's own pause after the request before it, whoever made that.
    permit =
      Bot.permit(host, target, req_options,
        pause_ms: pause_ms,
        protocols: protocols,
        max_retry_after_ms: max_retry_after_ms
      )

    with :ok <- permit_or_end(permit, tolerated) do
      case Req.request(request) do
        {:ok, response} -> answer(host, response, tolerated)
        {:error, exception} -> {:error, Bot.transport_failure(exception)}
      end
    end
  end

  defp permit_or_end(:ok, _tolerated), do: :ok
  defp permit_or_end({:error, reason}, tolerated), do: ended(reason, tolerated)

  defp answer(host, response, tolerated) do
    case Bot.classify(host, response) do
      {:stop, reason} -> ended(reason, tolerated)
      :ok -> status(response)
    end
  end

  # An optional request the fetch can do without (the originals of photos) is
  # not read, and that is all, when robots.txt disallows its path or the host
  # asked for a long wait (`Bot.classify/2` remembers it, so no request goes
  # there before it has passed; the next required request snoozes the job until
  # then, and a fetch with only optional requests left is done without it). Of a
  # product's page only a path robots.txt disallows is returned.
  # Everything else, a refusal first of all, ends the fetch.
  defp ended({tag, _detail} = reason, tolerated) do
    if tag in tolerated, do: {:error, reason}, else: Bot.stop(reason)
  end

  defp status(%Req.Response{status: 200, body: :too_large}), do: {:error, :response_too_large}
  defp status(%Req.Response{status: 200} = response), do: {:ok, response}
  defp status(%Req.Response{status: status}), do: {:error, {:http_status, status}}

  # The `:into` of a request that reads at most `max_body_bytes`: a longer body is
  # `:too_large`. REBEL's pages are read with it too.
  @doc false
  def bounded_body({:data, data}, {request, response}, max_body_bytes \\ @max_body_bytes) do
    body = if is_binary(response.body), do: response.body, else: ""

    if byte_size(body) + byte_size(data) > max_body_bytes,
      do: {:halt, {request, %{response | body: :too_large}}},
      else: {:cont, {request, %{response | body: body <> data}}}
  end

  @doc """
  Parses an HTML response body (UTF-8) into a Floki document. A body some
  shops gzip even though `get/5` returns it raw is unzipped first, to at most
  the page size limit.
  """
  @spec html(Req.Response.t()) ::
          {:ok, Floki.html_tree()}
          | {:error, {:malformed_response, :not_unzipped | :not_utf8 | :not_html}}
  def html(%Req.Response{body: body} = response) when is_binary(body) do
    with {:ok, body} <- gunzip(body, Req.Response.get_header(response, "content-encoding")),
         true <- String.valid?(body),
         {:ok, document} <- Floki.parse_document(body) do
      {:ok, document}
    else
      :error -> {:error, {:malformed_response, :not_unzipped}}
      false -> {:error, {:malformed_response, :not_utf8}}
      {:error, _reason} -> {:error, {:malformed_response, :not_html}}
    end
  end

  defp gunzip(body, ["gzip"]) do
    zlib = :zlib.open()

    try do
      # 16 + 15: a gzip wrapper around the largest deflate window.
      :ok = :zlib.inflateInit(zlib, 31)
      inflate(zlib, :zlib.safeInflate(zlib, body), [], 0)
    rescue
      ErlangError -> :error
    after
      :zlib.close(zlib)
    end
  end

  defp gunzip(body, _encoding), do: {:ok, body}

  # Inflates chunk by chunk so a small body cannot expand past the limit.
  defp inflate(zlib, {status, chunk}, acc, size) do
    size = size + IO.iodata_length(chunk)

    cond do
      size > @max_body_bytes -> :error
      status == :finished -> finish(zlib, [chunk | acc])
      true -> inflate(zlib, :zlib.safeInflate(zlib, []), [chunk | acc], size)
    end
  end

  defp inflate(_zlib, _need_dictionary, _acc, _size), do: :error

  # A truncated body also ends as `:finished`; only `inflateEnd` notices.
  defp finish(zlib, chunks) do
    :ok = :zlib.inflateEnd(zlib)
    {:ok, chunks |> Enum.reverse() |> IO.iodata_to_binary()}
  end

  @doc """
  Decodes a JSON response body. The error names the byte where decoding failed
  (at or near the end of a body that was cut off), its size and how it starts.
  """
  @spec decode(Req.Response.t()) :: {:ok, term()} | {:error, {:malformed_response, tuple()}}
  def decode(%Req.Response{body: body}) do
    case Jason.decode(body) do
      {:ok, decoded} ->
        {:ok, decoded}

      {:error, %Jason.DecodeError{position: position}} ->
        arrived = %{at: position, bytes: byte_size(body), starts: String.slice(body, 0, 80)}
        {:error, {:malformed_response, {:not_json, arrived}}}
    end
  end

  @doc "The error for JSON of another shape than its reader expects, with how it starts."
  @spec unexpected_json(term()) :: {:error, {:malformed_response, tuple()}}
  def unexpected_json(decoded) do
    starts = decoded |> inspect(limit: 5, printable_limit: 80) |> String.slice(0, 200)
    {:error, {:malformed_response, {:unexpected_json, starts}}}
  end

  @doc """
  Turns feed products into unique offers with `normalize`, which returns
  `{:ok, offers}` (one product may list several), `:ignore` (not a sealed
  product) or `:invalid` (counted and logged). Offers whose title holds one of
  the shop's `excluded_title_phrases` as whole words are dropped, and those of
  a shop with `images: false` lose their image, whichever reader made them.
  """
  @spec offers(Shop.t(), [term()], (term() -> {:ok, [offer()]} | :ignore | :invalid)) ::
          [offer()]
  def offers(shop, products, normalize) do
    {offers, skipped} =
      Enum.reduce(products, {[], 0}, fn product, {offers, skipped} ->
        case normalize.(product) do
          {:ok, new} -> {Enum.reverse(new, offers), skipped}
          :ignore -> {offers, skipped}
          :invalid -> {offers, skipped + 1}
        end
      end)

    if skipped > 0,
      do: Logger.warning("sealed fetch #{shop.key}: skipped #{skipped} invalid products")

    offers
    |> Enum.reverse()
    |> Enum.reject(&excluded_text?(shop, &1.title))
    |> Enum.uniq_by(& &1.shop_product_id)
    |> Enum.map(&with_image(shop, &1))
  end

  defp with_image(%Shop{images: false}, offer), do: %{offer | image_url: nil}
  defp with_image(_shop, offer), do: offer

  @doc """
  Whether `text` (a title, or a slug, whose hyphens read as spaces) holds one
  of the shop's `excluded_title_phrases` as whole words.
  """
  @spec excluded_text?(Shop.t(), String.t()) :: boolean()
  def excluded_text?(%Shop{excluded_title_phrases: phrases}, text),
    do: text_holds?(phrases, text)

  # A phrase is matched as whole words of the normalized text, so that "dent"
  # does not hit "accident".
  defp text_holds?(nil, _text), do: false

  defp text_holds?(phrases, text) do
    text = " " <> Matcher.normalize(text) <> " "
    Enum.any?(phrases, &String.contains?(text, " #{Matcher.normalize(&1)} "))
  end

  @doc """
  What a product's description states about a sealed offer, by the shop's own
  marker sentences in it: `:excluded` when it holds one of the shop's
  `excluded_description_phrases` (a damaged, opened or B-stock copy), `:store_only`
  when it holds one of its `store_only_description_phrases` (a product available
  only in a physical shop), `:preorder` when it holds one of its
  `preorder_description_phrases`, and `:plain` otherwise, or when the shop states
  none of them. The order is deliberate: a copy the shop will not sell online at
  all is neither a pre-order nor in stock, so `:store_only` wins over `:preorder`
  when a description holds both kinds of phrase. Every reader that calls this
  function handles `:store_only` as not in stock and not a pre-order. The
  description is HTML: its tags are stripped here and it is not kept.
  """
  @spec description_mark(Shop.t(), term()) :: :excluded | :store_only | :preorder | :plain
  def description_mark(
        %Shop{
          excluded_description_phrases: nil,
          preorder_description_phrases: nil,
          store_only_description_phrases: nil
        },
        _html
      ),
      do: :plain

  def description_mark(shop, html) do
    text = description_text(html)

    cond do
      text_holds?(shop.excluded_description_phrases, text) -> :excluded
      text_holds?(shop.store_only_description_phrases, text) -> :store_only
      text_holds?(shop.preorder_description_phrases, text) -> :preorder
      true -> :plain
    end
  end

  # Floki drops the tags and decodes the entities of a description; its text is
  # all the shop's markers need.
  defp description_text(html) when is_binary(html) do
    case Floki.parse_fragment(html) do
      {:ok, fragment} -> fragment |> Floki.text(sep: " ") |> String.replace(@spaces, " ")
      _malformed -> ""
    end
  end

  defp description_text(_html), do: ""

  @doc """
  Whether a product's permalink slug holds one of the shop's
  `excluded_title_phrases` as whole words, as a shop marks a damaged item in
  its URL alone.
  """
  @spec excluded_slug?(Shop.t(), String.t()) :: boolean()
  def excluded_slug?(shop, url) when is_binary(url) do
    case URI.parse(url) do
      %URI{path: path} when is_binary(path) -> excluded_text?(shop, slug(path))
      _no_path -> false
    end
  end

  def excluded_slug?(_shop, _url), do: false

  defp slug(path), do: path |> String.trim("/") |> String.split("/") |> List.last()

  @doc """
  The result of a fetch whose singles (`{:single, product}`) were read apart
  from its sealed `products`: all offers made with `to_offers`, or, when the
  singles failed, `{:partial, offers, reason}` with the sealed ones alone.
  """
  @spec with_singles([term()], {:ok, [term()]} | {:error, term()}, ([term()] -> [offer()])) ::
          {:ok, [offer()]} | {:partial, [offer()], term()}
  def with_singles(products, {:ok, singles}, to_offers),
    do: {:ok, to_offers.(products ++ singles)}

  def with_singles(products, {:error, reason}, to_offers),
    do: {:partial, to_offers.(products), reason}

  @doc """
  Whether a product of a mixed listing is sealed Pokémon: its title names a
  sealed product (`TcgCheap.Sealed.Matcher.sealed_title?/1`) and its title or
  the shop's category for it (nil when unknown) says Pokémon.
  """
  @spec sealed_pokemon?(String.t(), String.t() | nil) :: boolean()
  def sealed_pokemon?(title, category) do
    Matcher.sealed_title?(title) and (pokemon?(title) or pokemon?(category))
  end

  @doc "Category prefixes take precedence over the sealed title rule."
  def single?(%Shop{singles_categories: prefixes}, category)
      when is_list(prefixes) and is_binary(category),
      do: Enum.any?(prefixes, &String.starts_with?(category, &1))

  def single?(_shop, _category), do: false

  defp pokemon?(nil), do: false
  # "Pokemony", "Pokemonów" in Polish category names count too, and "PKM", the
  # abbreviation some Portuguese shops put in front of their titles.
  defp pokemon?(text),
    do:
      text
      |> Matcher.normalize()
      |> String.split()
      |> Enum.any?(&(&1 == "pkm" or String.starts_with?(&1, "pokemon")))

  @doc "A shop's own product id: 1–40 letters, digits, `_` or `-`."
  @spec product_id(term()) :: {:ok, String.t()} | :error
  def product_id(id) when is_binary(id) do
    if Regex.match?(@product_id, id), do: {:ok, id}, else: :error
  end

  def product_id(_id), do: :error

  @doc """
  A price written as a plain decimal (`"12"`, `"18.5"`, `"139.95"`), within
  the limits of `price/1`.
  """
  @spec decimal_price(term()) :: {:ok, Decimal.t()} | :error
  def decimal_price(value, kind \\ :sealed)

  def decimal_price(value, kind) when is_binary(value) do
    if Regex.match?(@decimal_price, value),
      do: price(Decimal.new(value), kind),
      else: :error
  end

  def decimal_price(_value, _kind), do: :error

  @doc "A product title with HTML entities decoded and whitespace collapsed."
  @spec title(term()) :: {:ok, String.t()} | :error
  def title(name) when is_binary(name) do
    title = name |> html_decode() |> String.replace(@spaces, " ") |> String.trim()

    if String.valid?(title) and String.length(title) in 1..@max_title_length,
      do: {:ok, title},
      else: :error
  end

  def title(_name), do: :error

  @entities %{
    "amp" => "&",
    "quot" => "\"",
    "apos" => "'",
    "lt" => "<",
    "gt" => ">",
    "nbsp" => " ",
    "ndash" => "–",
    "mdash" => "—",
    "rsquo" => "’",
    "lsquo" => "‘",
    "rdquo" => "”",
    "ldquo" => "“",
    "bdquo" => "„",
    "hellip" => "…"
  }

  defp html_decode(value) do
    Regex.replace(@entity, value, fn entity, code ->
      decode_entity(entity, code)
    end)
  end

  defp decode_entity(entity, "#x" <> hex), do: codepoint(entity, Integer.parse(hex, 16))
  defp decode_entity(entity, "#X" <> hex), do: codepoint(entity, Integer.parse(hex, 16))
  defp decode_entity(entity, "#" <> dec), do: codepoint(entity, Integer.parse(dec))
  defp decode_entity(entity, name), do: Map.get(@entities, String.downcase(name), entity)

  defp codepoint(_entity, {value, ""}) when value in 0x20..0xD7FF or value in 0xE000..0x10FFFF,
    do: <<value::utf8>>

  defp codepoint(entity, _parsed), do: entity

  @doc """
  Parses an absolute `https://` URL on one of `hosts` (default port, no
  credentials, fragment or whitespace).
  """
  @spec https_url(term(), [String.t()]) :: {:ok, URI.t()} | :error
  def https_url(url, hosts) when is_binary(url) and byte_size(url) <= @max_url_length do
    uri = URI.parse(url)

    if uri.scheme == "https" and uri.host in hosts and uri.port == 443 and
         is_nil(uri.userinfo) and is_nil(uri.fragment) and is_binary(uri.path) and
         String.match?(url, @https_url),
       do: {:ok, uri},
       else: :error
  end

  def https_url(_url, _hosts), do: :error

  @doc "An image URL on one of `hosts`, or nil."
  @spec image_url(term(), [String.t()]) :: String.t() | nil
  def image_url(url, hosts) do
    case https_url(url, hosts) do
      {:ok, _uri} -> url
      :error -> nil
    end
  end

  @doc """
  A price above the token-price minimum, in the shop's currency. Refresh
  checks the upper limit after conversion to PLN, for every feed client.
  """
  @spec price(Decimal.t()) :: {:ok, Decimal.t()} | :error
  def price(price, kind \\ :sealed)

  def price(%Decimal{} = price, kind) do
    # Bulk commons legitimately cost 0.50 zł; 0.01 zł remains a token price.
    minimum = if kind == :single, do: Decimal.new("0.10"), else: @min_price

    if Decimal.lt?(price, minimum), do: :error, else: {:ok, price}
  end
end
