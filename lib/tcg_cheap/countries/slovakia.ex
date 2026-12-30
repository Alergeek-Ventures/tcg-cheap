defmodule TcgCheap.Countries.Slovakia do
  @moduledoc "Slovakia: shops there sell to the guide's regions (`TcgCheap.Country`)."

  @behaviour TcgCheap.Country

  use Gettext, backend: TcgCheapWeb.Gettext

  @impl true
  def code, do: "SK"

  @impl true
  def shipped_from, do: dgettext("slovakia", "wysyłka ze Słowacji")

  @impl true
  def delivered_from, do: dgettext("slovakia", "z wysyłką ze Słowacji")

  @impl true
  def region, do: nil
end
