defmodule TcgCheap.Sealed.ProductList do
  @moduledoc """
  The public product list: one page of the products matching the filters, in
  stock in the market first, then newest (`TcgCheap.Sealed.Stock` says which
  are in stock, `TcgCheap.Sealed.ProductFacets` what the filters offer).
  """

  alias TcgCheap.Sealed
  alias TcgCheap.Sealed.{Market, Stock, Summary}

  @page_size 30
  # The most products an expansion has is about 55: its page lists them all,
  # so its pull rates and cards follow right after.
  @expansion_page_size 60

  # The chosen set's current name is not read here, but a link built from the
  # same filters needs it to point back at the set's page.
  @type filters :: %{
          required(:query) => String.t(),
          required(:kind) => atom() | nil,
          required(:edition) => atom() | nil,
          required(:expansion) => integer() | nil,
          optional(:expansion_name) => String.t() | nil,
          optional(:sort) => :asc | :desc | nil
        }

  @doc """
  One page of the public list: products matching the filters, in stock in
  the market first, then newest; with a `sort` `:asc` or `:desc`, cheapest
  or dearest first at the price each row shows. Returns the summaries, whether
  more pages follow and the total count.
  """
  @spec browse(filters(), non_neg_integer(), DateTime.t(), Market.t()) ::
          {[Summary.t()], boolean(), non_neg_integer()}
  def browse(filters, offset, %DateTime{} = now, market) do
    page =
      Sealed.browse_products!(
        filters.query,
        filters.kind,
        filters.edition,
        filters.expansion,
        Stock.list_order(market, now, filters[:sort]),
        page: [limit: page_size(filters), offset: offset, count: true],
        query: [select: Summary.fields()],
        load: [
          :stored_photo_small_url,
          :stored_photo_card_url,
          :stored_photo_page_url,
          :photo_placeholder
        ]
      )

    {Summary.list(page.results, now, market), page.more?, page.count || 0}
  end

  @doc """
  The product a barcode identifies (`Sealed.known_eans/0`), as the list's
  row, or `nil` for a code no product has. `ean` is a normalized EAN-13
  (`TcgCheap.Sealed.Ean.normalize/1`).
  """
  @spec by_barcode(String.t(), DateTime.t(), Market.t()) :: Summary.t() | nil
  def by_barcode(ean, %DateTime{} = now, market) do
    case Map.fetch(Sealed.known_eans(), ean) do
      {:ok, id} ->
        [
          query: [filter: [id: id], select: Summary.fields()],
          load: [
            :stored_photo_small_url,
            :stored_photo_card_url,
            :stored_photo_page_url,
            :photo_placeholder
          ]
        ]
        |> Sealed.list_products!()
        |> Summary.list(now, market)
        |> List.first()

      :error ->
        nil
    end
  end

  defp page_size(%{expansion: id}) when is_integer(id), do: @expansion_page_size
  defp page_size(_filters), do: @page_size
end
