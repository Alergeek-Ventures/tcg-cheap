defmodule TcgCheap.Cards.AgentTools.ReportPhoto do
  @moduledoc "The `get_report_photo` tool: a report's scanner picture (`TcgCheap.Storage.ReportPhoto`)."

  use Ash.Resource.Actions.Implementation

  alias Ash.Error.Action.InvalidArgument
  alias TcgCheap.Storage.ReportPhoto

  @impl true
  def run(%{arguments: %{id: id}}, _opts, _context) do
    with true <- ReportPhoto.valid_id?(id) || {:error, invalid_id()},
         {:ok, exists} <- ReportPhoto.exists?(id) do
      {:ok, %{id: id, exists: exists, url: if(exists, do: ReportPhoto.view_url(id))}}
    end
  end

  defp invalid_id,
    do:
      InvalidArgument.exception(
        field: :id,
        message: "not a report photo id (26 lowercase base32 characters)"
      )
end
