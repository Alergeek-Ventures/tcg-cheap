defmodule TcgCheapWeb.Articles.UnitedKingdom.BuyingSafely do
  @moduledoc """
  The United Kingdom: "Buying Pokémon cards safely in the UK" - three checks
  before a payment, what eBay's Money Back Guarantee and Cardmarket's Trustee
  Service cover, and the one right that separates a shop from a private seller:
  14 days to cancel an online order.

  The page reads no market data: a shop's stock and its delivery answer the
  buying guide's question, not this one. The two platforms' rules, GOV.UK's
  distance-selling page, Citizens Advice and Pokémon Support's counterfeit page
  were read on 12 December 2026 and carry that day in the note.
  """

  use TcgCheapWeb.Article

  alias TcgCheapWeb.Format

  @facts_checked_on ~D[2026-12-12]

  @description "Three checks before you pay, what eBay and Cardmarket cover, and the " <>
                 "14-day right to cancel you get from a shop but not from a private seller."

  @impl true
  def topic, do: :buying_safely

  @impl true
  def slug, do: "buying-pokemon-cards-safely"

  @impl true
  def title(_data), do: "Buying Pokémon cards safely in the UK"

  @impl true
  def description(_data), do: @description

  @impl true
  def updated_on(_data), do: @facts_checked_on

  @impl true
  def data(_region, _now), do: %{facts_checked_on: @facts_checked_on}

  # The home page's cover: this page reads no pictures, so its two deadlines
  # stand in for one - the shop's cancellation and eBay's report window.
  @impl true
  def cover(_data) do
    %{
      figures: [
        %{value: "14 days", label: "to cancel an online shop order"},
        %{value: "30 days", label: "to report a missing parcel to eBay"}
      ]
    }
  end

  @impl true
  def blocks(data) do
    [
      {:lead, lead()},
      {:h2, "Three checks before you pay"},
      {:steps, steps()},
      {:h2, "What the platforms cover"},
      {:compare, platforms()},
      {:p, sellers_text()},
      {:p, limits_text()},
      {:p, fakes_text()},
      {:note, facts_note(data.facts_checked_on)},
      {:h2, "Sources"},
      {:sources, sources()}
    ]
  end

  defp lead do
    "Check the seller, pay through the platform and keep the evidence; what each " <>
      "platform covers is below."
  end

  # The three checks a buyer makes before paying: the seller, the payment and
  # the evidence that carries a complaint or a return.
  defp steps do
    [
      %{
        title: "Check the seller",
        text: "Who sells, what the listing says and what buyers report."
      },
      %{
        title: "Pay on the platform",
        text:
          "Pay at the platform's checkout: a transfer outside it stays outside the platform's cover."
      },
      %{
        title: "Keep the evidence",
        text: "Save the photos, photograph the parcel, note the return deadline."
      }
    ]
  end

  # The two platforms' own rules: what covers the buyer, the conditions they
  # set and the action that keeps the reader inside them.
  defp platforms do
    %{
      columns: ["eBay", "Cardmarket"],
      rows: [
        [
          "Cover",
          "Money Back Guarantee: refund if it doesn't arrive or match the listing",
          "Trustee Service: the seller is paid once you confirm arrival"
        ],
        [
          "Conditions",
          "paid at eBay checkout; a parcel that does not arrive reported within 30 days of the estimated or actual delivery date",
          "tracked shipping, for a fee on the order"
        ],
        [
          "Safe action",
          "pay at eBay checkout, never outside it",
          "choose tracked shipping"
        ]
      ]
    }
  end

  # The seller matters as much as the platform: the cooling-off period comes
  # with a shop, not with a private person.
  defp sellers_text do
    "If you buy from a shop online, you can cancel within 14 days of delivery, and it " <>
      "must refund you within 14 days of getting the card back. A private seller doesn't " <>
      "have to."
  end

  defp limits_text do
    "The guide compares prices and delivery; it grades no card, judges no slab, " <>
      "checks no listing and gives no legal advice."
  end

  # Pokémon Support's counterfeit page, which has no page of its own here.
  defp fakes_text do
    "Pokémon Support says a counterfeit card is often easy to see through in a bright " <>
      "light."
  end

  defp facts_note(checked_on) do
    Format.sentence(
      "The platform rules, GOV.UK, Citizens Advice and Pokémon Support read on " <>
        Format.date(checked_on) <> "."
    )
  end

  defp sources do
    [
      {"eBay: Money Back Guarantee",
       "https://www.ebay.co.uk/help/policies/ebay-money-back-guarantee-policy/ebay-money-back-guarantee?id=4210"},
      {"Cardmarket: Trustee Service", "https://help.cardmarket.com/en/TrusteeService"},
      {"GOV.UK: distance selling",
       "https://www.gov.uk/online-and-distance-selling-for-businesses"},
      {"GOV.UK: accepting returns and giving refunds",
       "https://www.gov.uk/accepting-returns-and-giving-refunds"},
      {"Citizens Advice: cooling-off periods",
       "https://www.citizensadvice.org.uk/consumer/changed-your-mind/changing-your-mind-about-something-youve-bought"},
      {"Pokémon Support: counterfeit cards",
       "https://support.pokemon.com/hc/en-us/articles/360002068953-Did-I-purchase-fake-or-counterfeit-cards-"}
    ]
  end
end
