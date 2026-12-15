defmodule TcgCheap.Country do
  @moduledoc """
  A country the guide names, one module per country in
  `lib/tcg_cheap/countries/` (`TcgCheap.Countries`): how an offer from a
  shop there says where it ships from and, when the guide has a region
  there, the region's definition (`region/0`) and its whole sentences
  (`TcgCheapWeb.RegionText`).

  Its words are in its own Gettext domain, named as its file
  (`dgettext("hungary", …)`), so a country's translations are its own files
  (`priv/gettext/<language>/LC_MESSAGES/hungary.po`).
  """

  @typedoc """
  A region of the guide: a country with its own URLs, shops and prices.

    * `code` – its first path segment (`/hu/…`), cookie and switch value;
    * `currency` – the ISO code its prices are in, with the
      `currency_symbol` prices write after the amount and the `decimals`
      they show (0 for whole units, as forints are);
    * `bands` – the price bands its own amounts fall between, in whole
      units of that currency, lowest first from zero, with strings for edges
      below one ("0.25"); the value guide and the card list read them, and a
      region without them gets no band filter;
    * `language` – the page language unless the visitor chose another, and
      `hreflang`, the language and country search engines are told;
    * `popular_languages` – at most two other languages many people there
      read, which its language menu lists after its own and English (the
      rest of the guide's languages wait behind "more");
    * `cardmarket_letter_tiers` – the ordered `{maximum trend, total Price,
      method class}` single-card delivery tiers, in euro, including packaging;
    * `cardmarket_shipping_eur` – the tracked parcel added to a Cardmarket
      trend, in euro, for verdicts and "with delivery" prices;
    * `slugs` – its path segments for the product, set and card pages and
      the card list: `%{products: …, expansions: …, cards: …}`;
    * `pages` – the guide's own pages it has, by page (`:booster_prices`,
      `:expensive_cards`, `:card_value`, `:bot`), each with its slug; a page
      without a translation is left out;
    * `visitors_from` (optional) – other countries, by ISO code, whose
      visitors the region hint points to this region rather than to Poland's;
    * `whole_prices_from` (optional) – the amount from which prices are
      written in whole units though smaller ones keep their `decimals`
      (Sweden: "999 kr" and "8 kr", but a cheap card's "3,50 kr");
    * `euro_sign_first` (optional, `false` by default) – euro amounts
      written with the sign before the amount and no space, as UK readers
      write them ("€9.34"), whatever the page language; elsewhere the
      language places the sign;
    * `articles_listed` (optional, `true` by default) – `false` while its
      articles stay out of its home page and footer, as
      `TcgCheapWeb.Region` reads it; their pages still answer at their
      slugs;
    * `articles_indexed` (optional, `:all` by default) – the topics search
      engines may index while the articles stay out of the menus. A list
      releases only those to the sitemap and the `hreflang` alternates and
      keeps the rest `noindex`; each listed topic must have an article.
  """
  @type region :: %{
          optional(:visitors_from) => [String.t()],
          optional(:whole_prices_from) => Decimal.t(),
          optional(:articles_listed) => boolean(),
          optional(:euro_sign_first) => boolean(),
          optional(:articles_indexed) => :all | [atom()],
          code: String.t(),
          currency: String.t(),
          currency_symbol: String.t(),
          decimals: non_neg_integer(),
          bands: [integer() | String.t()],
          language: String.t(),
          hreflang: String.t(),
          popular_languages: [String.t()],
          cardmarket_letter_tiers: [TcgCheap.Cards.Reference.tier()],
          cardmarket_shipping_eur: Decimal.t(),
          slugs: %{products: String.t(), expansions: String.t(), cards: String.t()},
          pages: %{optional(atom()) => String.t()}
        }

  @doc "The ISO 3166 code: a shop's `country`, Cloudflare's `cf-ipcountry`."
  @callback code() :: String.t()

  @doc ~S(How an offer row says where a shop ships from: "wysyłka z Węgier".)
  @callback shipped_from() :: String.t()

  @doc ~S(How a price with delivery says where it comes from: "z wysyłką z Węgier".)
  @callback delivered_from() :: String.t()

  @doc "The guide's region in the country, nil without one."
  @callback region() :: region() | nil
end
