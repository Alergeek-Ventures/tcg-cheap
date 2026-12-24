defmodule TcgCheap.Sealed.AgentTools.SetPhoto do
  @moduledoc """
  Sets or clears a product's checked photo, which `TcgCheap.Sealed.PhotoMirror`
  stores in place of the shops' photos. The image is downloaded first, as the
  mirror will: an address that holds no image would replace a shop's working
  photo with none.
  """

  use Ash.Resource.Actions.Implementation

  alias Ash.Error.Action.InvalidArgument
  alias TcgCheap.Sealed
  alias TcgCheap.Sealed.AgentTools.Json
  alias TcgCheap.Storage.ImageDownload

  @impl true
  def run(input, _opts, _context) do
    url = input.arguments[:url]

    with {:ok, product} when not is_nil(product) <- Sealed.get_product(input.arguments.product_id),
         :ok <- readable(url),
         {:ok, product} <- Sealed.set_product_photo(product, url) do
      {:ok, Map.put(Json.product(product), :checked_photo_url, product.checked_photo_url)}
    else
      {:ok, nil} -> invalid(:product_id, "no product with this id")
      {:error, error} -> {:error, error}
    end
  end

  defp readable(nil), do: :ok

  defp readable(url) do
    case ImageDownload.fetch(url) do
      {:ok, _body, _type} ->
        :ok

      {:error, :host_not_allowed} ->
        invalid(:url, "#{url} is not an https image on an allowed image host")

      {:error, reason} ->
        invalid(:url, "no image could be read from #{url}: #{inspect(reason)}")
    end
  end

  defp invalid(field, message),
    do: {:error, InvalidArgument.exception(field: field, message: message)}
end
