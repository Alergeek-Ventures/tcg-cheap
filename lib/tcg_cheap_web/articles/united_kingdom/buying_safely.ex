defmodule TcgCheapWeb.Articles.UnitedKingdom.BuyingSafely do
  @moduledoc """
  The United Kingdom: "Buying Pokémon cards safely in the UK" - what the
  guide's own pages show before you pay, then the publishers' words on
  counterfeit cards and certification, and GOV.UK's on customs and returns.

  The article describes the shops page, the product page, the card page and
  the scanner from the code that renders them, and makes no claim about a
  seller or a card's authenticity of its own. Every inspection or legal
  sentence is a verbatim quotation from Pokémon Support, PSA or GOV.UK, each
  attributed and dated with the day the page was read.
  """

  use TcgCheapWeb.Article

  alias TcgCheap.Cards.Graded
  alias TcgCheap.Sealed.ShopDirectory
  alias TcgCheapWeb.{ArticleText, Format, Paths}

  @facts_checked_on ~D[2026-12-12]

  @impl true
  def topic, do: :buying_safely

  @impl true
  def slug, do: "buying-pokemon-cards-safely"

  @impl true
  def title(_data), do: "Buying Pokémon cards safely in the UK"

  @impl true
  def description(_data) do
    "What the guide shows before you pay, what its pages let you check, and the " <>
      "publishers' own words on fakes and certification."
  end

  @impl true
  def updated_on(%{today: %Date{} = today}), do: today
  def updated_on(_no_data), do: @facts_checked_on

  @impl true
  def data(region, _now) do
    directory = ShopDirectory.directory(region.market)
    graded = Graded.graded(region.market, limit: 3)
    stale = Enum.count(directory.shops, &(read_state(&1) == :stale))
    unread = Enum.count(directory.shops, &(read_state(&1) == :never))

    %{
      today: directory.on,
      shops: length(directory.shops),
      stale: stale,
      unread: unread,
      abroad: length(directory.abroad),
      graded: graded.graded,
      graded_path: graded_path(region, graded),
      shops_path: Paths.page_path(region, :shops),
      products_path: Paths.products(sort: :desc),
      cards_path: Paths.cards_sorted(:desc),
      scanner_path: Paths.page_path(region, :scanner),
      facts_checked_on: @facts_checked_on
    }
  end

  # A shop's read is as old as the older of the kinds the guide reads it for:
  # a singles-only shop has no sealed read to wait for.
  defp read_state(shop), do: shop |> reads() |> state()

  defp reads(%{singles_only?: true} = shop), do: [shop.singles_read]
  defp reads(%{singles?: true} = shop), do: [shop.sealed_read, shop.singles_read]
  defp reads(shop), do: [shop.sealed_read]

  defp state(reads) do
    cond do
      Enum.all?(reads, &(&1 == :never)) -> :never
      :stale in reads -> :stale
      true -> :current
    end
  end

  defp graded_path(_region, %{graded: 0}), do: nil
  defp graded_path(region, _graded), do: Paths.page_path(region, :graded_cards)

  @impl true
  def blocks(data) do
    [
      {:lead, lead(data)},
      {:h2, "What the guide shows before you pay"},
      {:p, shops_text(data)},
      {:p, product_text(data)},
      {:p, card_text(data)},
      scanner_block(data),
      {:h2, "What the publishers say about fakes and certification"},
      {:p, counterfeit_text(data)},
      {:p, certification_text(data)},
      {:p, reseal_text()},
      {:h2, "A parcel from outside the UK"},
      {:p, customs_text(data)},
      {:h2, "If you want to send it back"},
      {:p, return_text(data)},
      {:h2, "What the guide does not judge"},
      {:p, limits_text(data)},
      {:note, facts_note(data)},
      {:h2, "Sources"},
      sources()
    ]
    |> List.flatten()
    |> Enum.reject(&(&1 in [nil, false]))
  end

  defp lead(data) do
    "Before you pay, the guide shows the shop on the " <>
      link_or_text("shops page", data.shops_path) <>
      " and every offer on the product page. It does not verify a seller or a " <>
      "card's authenticity; what its pages let you check is below, beside the " <>
      "publishers' own words on fakes and certification." <> freshness_lead(data)
  end

  defp freshness_lead(data) do
    [stale_lead(data.stale), unread_lead(data.unread)] |> Enum.join()
  end

  defp stale_lead(0), do: ""

  defp stale_lead(count) do
    " #{shops_sentence(count)} in the list #{verb(count)} offers older than " <>
      "#{Format.number(read_days())} days; the shops page says which."
  end

  defp unread_lead(0), do: ""

  defp unread_lead(count) do
    " The guide has not read #{shops(count)} in the list yet; the shops page says " <>
      "which."
  end

  # The guide's own freshness limit, in days, rather than a typed number.
  defp read_days, do: TcgCheap.Sealed.current_for_seconds() |> div(86_400)

  # The first word of the lead's continuation sentence, capitalised.
  defp shops_sentence(1), do: "One shop"
  defp shops_sentence(count), do: "#{Format.number(count)} shops"

  # "One shop", "two shops": the counts here are shops, not products.
  defp shops(1), do: "one shop"
  defp shops(count), do: "#{Format.number(count)} shops"

  defp verb(1), do: "has"
  defp verb(_count), do: "have"

  defp shops_text(%{shops: 0} = data) do
    "We know no UK shop in the list today. When there is one, the " <>
      link_or_text("shops page", data.shops_path) <>
      " names it with its delivery, its free-delivery threshold and the day it was " <>
      "last read."
  end

  defp shops_text(%{shops: 1} = data) do
    "The " <>
      link_or_text("shops page", data.shops_path) <>
      " names the one UK shop in the list, with what it publishes, what it had in " <>
      "stock at the last read, its delivery charge and the threshold above which " <>
      "delivery is free. Delivery terms are recorded by hand, so the page may be " <>
      "behind the shop's own terms; check the shop's page before you pay. Where a " <>
      "read is old, the page says so." <> set_table_text() <> abroad_text(data)
  end

  defp shops_text(data) do
    "The " <>
      link_or_text("shops page", data.shops_path) <>
      " names each of the #{Format.number(data.shops)} UK shops in the list, with " <>
      "what it publishes, what it had in stock at the last read, its delivery charge " <>
      "and the threshold above which delivery is free. Delivery terms are recorded " <>
      "by hand, so the page may be behind the shop's own terms; check the shop's " <>
      "page before you pay. Where a read is old, the page says so." <>
      set_table_text() <> abroad_text(data)
  end

  defp set_table_text do
    " Its set table lists the newest sets with the cheapest booster, the shop that " <>
      "has it and the same from abroad."
  end

  defp abroad_text(%{abroad: 0}), do: ""

  defp abroad_text(%{abroad: 1}) do
    " One shop abroad delivers to the UK; the page prices its delivery too."
  end

  defp abroad_text(%{abroad: count}) do
    " #{Format.number(count)} shops abroad deliver to the UK; the page prices " <>
      "their delivery too."
  end

  defp product_text(data) do
    "On a product page every shop's offer is listed with the product, the shop and " <>
      "the price, the price history shows how it moved, and the contents record what " <>
      "the catalogue knows is inside. The " <>
      link_or_text("products list", data.products_path) <>
      " orders the products most expensive first, and shows the English edition by " <>
      "default: a box in another language is a different product, and the list links " <>
      "to those where the catalogue holds them."
  end

  defp card_text(data) do
    "A single card has its own page: the Cardmarket trend, the shop offers with the " <>
      "delivery beside each one, a verdict on the cheapest offer where there is " <>
      "enough to judge, and the stored price history. The " <>
      link_or_text("card list", data.cards_path) <>
      " orders the cards by that trend, which is a reference and not what a shop " <>
      "asks." <> graded_text(data)
  end

  defp graded_text(%{graded: 0}), do: ""

  defp graded_text(%{graded: graded} = data) do
    " The shops also have #{Format.number(graded)} graded offers; " <>
      case data.graded_path do
        nil -> "a card page shows one beside the raw offers."
        path -> ArticleText.link("the graded list", path) <> " names the grader on each."
      end
  end

  defp scanner_block(%{scanner_path: nil}), do: []

  defp scanner_block(%{scanner_path: path}) do
    [
      {:p,
       "If you already have the card, the " <>
         ArticleText.link("scanner", path) <>
         " reads its picture in your browser and shows the card it recognises. It is " <>
         "a way to find the right card page, not a test of whether the card is " <>
         "genuine."}
    ]
  end

  # Pokémon Support, verbatim, read on the facts date. Two sentences.
  defp counterfeit_text(data) do
    "Pokémon Support's page " <>
      ArticleText.link(
        "Did I purchase fake or counterfeit cards?",
        "https://support.pokemon.com/hc/en-us/articles/360002068953-Did-I-purchase-fake-or-counterfeit-cards-"
      ) <>
      ", read on " <>
      Format.date(data.facts_checked_on) <>
      ", says: **Counterfeit cards are often easy to see through if you hold them " <>
      "up to a bright light, so this is a good way to identify a fake.** It adds: " <>
      "**As a general rule, if the price of a pack seems too good to be true, it " <>
      "probably is.**"
  end

  # PSA's certification page, verbatim, read on the facts date. One sentence.
  defp certification_text(data) do
    "PSA's " <>
      ArticleText.link("certification verification page", "https://www.psacard.com/cert") <>
      ", read on " <>
      Format.date(data.facts_checked_on) <>
      ", says: **Verification of certification numbers on the PSA Certification " <>
      "database does not eliminate risk.**"
  end

  defp reseal_text do
    "The guide has no publisher's sentence on checking a resealed box, so it says " <>
      "none of its own. What it can show is the product page: the box, the set, the " <>
      "language the catalogue records and the contents it knows."
  end

  defp customs_text(data) do
    "GOV.UK's page on tax and customs for goods sent from abroad, read on " <>
      Format.date(data.facts_checked_on) <>
      ", says of goods worth more than £135 in total: **You will have to pay VAT " <>
      "to the delivery company either before the goods are delivered or when you " <>
      "collect them.**"
  end

  # GOV.UK's returns page, written for business sellers, quoted verbatim: who
  # it applies to and from when the 14 days run. No advice follows it.
  defp return_text(data) do
    "GOV.UK's page on accepting returns and giving refunds, read on " <>
      Format.date(data.facts_checked_on) <>
      ", is written for shops and other business sellers. Under Items bought online, " <>
      "by mail or phone it says: **You must " <>
      "offer a refund to customers if they've told you within 14 days of receiving " <>
      "their item that they want to cancel. They have another 14 days to return the " <>
      "item once they've told you.**"
  end

  defp limits_text(data) do
    "The guide does not track what cards sold for, so it cannot tell you whether a " <>
      "price was a good deal after the fact. It does not grade a card, judge a slab, " <>
      "or check a marketplace listing. What it does hold is the shop, the price " <>
      "without delivery and the delivery the shop publishes; every offer on a " <>
      "product page and on a card page says how long ago it was checked unless it " <>
      "was checked today. The " <>
      link_or_text("shops page", data.shops_path) <>
      " says which shops have an old read."
  end

  defp facts_note(%{facts_checked_on: date}) do
    "The sentences about counterfeit cards and certification are quoted from " <>
      "Pokémon Support and PSA, and the customs and returns sentences from GOV.UK; " <>
      "all were read on " <> Format.date(date) <> "."
  end

  defp sources do
    {:sources,
     [
       {"Pokémon Support: Did I purchase fake or counterfeit cards?",
        "https://support.pokemon.com/hc/en-us/articles/360002068953-Did-I-purchase-fake-or-counterfeit-cards-"},
       {"PSA: certification verification", "https://www.psacard.com/cert"},
       {"GOV.UK: tax and customs for goods sent from abroad",
        "https://www.gov.uk/goods-sent-from-abroad/tax-and-duty"},
       {"GOV.UK: accepting returns and giving refunds",
        "https://www.gov.uk/accepting-returns-and-giving-refunds"}
     ]}
  end

  defp link_or_text(label, path) when is_binary(path), do: ArticleText.link(label, path)
  defp link_or_text(label, _no_path), do: label
end
