defmodule TcgCheap.Cards.ScannerEmbedder do
  @moduledoc """
  Turns a card's reference picture into the scanner model's quantised
  embedding, the way `priv/scanner/model.json` says the model was trained:

  the whole card, its transparency flattened onto white, squashed to the
  model's width and height (no crop, the aspect ratio is not kept), RGB to
  [0, 1], ImageNet-style normalised with the model's mean and standard
  deviation, NCHW `{1, 3, height, width}`, one forward pass, L2 normalised,
  then int8 with the row's scale (`scale = max|v| / 127`,
  `q = round(v / scale)`).

  The ONNX session is loaded once per run (`load/0`, about half a second) and
  passed to every `embed/3`; no process holds it between runs.
  """

  alias TcgCheap.Cards.ScannerModel

  @type embedding :: %{vector: binary(), scale: float()}

  @doc """
  The current model's declaration and its loaded ONNX session, to pass to
  `embed/3` for a run's cards.
  """
  @spec load() :: {ScannerModel.t(), struct()}
  def load do
    model = ScannerModel.load!()

    unless File.exists?(ScannerModel.model_path()) do
      raise "the card scanner's model.onnx is missing from #{ScannerModel.dir()}"
    end

    {model, Ortex.load(ScannerModel.model_path())}
  end

  @doc "Embeds one card picture (JPEG, PNG or WebP bytes) with a session from `load/0`."
  @spec embed(ScannerModel.t(), struct(), binary()) ::
          {:ok, embedding()} | {:error, term()}
  def embed(%ScannerModel{} = model, %Ortex.Model{} = session, image_bytes)
      when is_binary(image_bytes) do
    with {:ok, image} <- Image.from_binary(image_bytes),
         {:ok, tensor} <- tensor(image, model) do
      quantise(session, tensor, model.dim)
    end
  rescue
    error -> {:error, error}
  end

  defp tensor(image, %ScannerModel{} = model) do
    with {:ok, flat} <- Image.flatten(image, background: :white),
         {:ok, resized} <-
           Image.resize(
             flat,
             model.width / Image.width(flat),
             vertical_scale: model.height / Image.height(flat)
           ),
         {:ok, nx} <- Image.to_nx(resized) do
      {:ok,
       nx
       |> Nx.as_type(:f32)
       |> Nx.divide(255.0)
       |> Nx.transpose(axes: [2, 0, 1])
       |> Nx.new_axis(0)
       |> Nx.subtract(channels(model.mean))
       |> Nx.divide(channels(model.std))}
    end
  end

  # A per-channel constant for {1, 3, height, width}.
  defp channels([r, g, b]) do
    Nx.tensor([[r], [g], [b]], type: :f32) |> Nx.reshape({1, 3, 1, 1})
  end

  defp quantise(session, tensor, dim) do
    {output} = Ortex.run(session, tensor)

    values =
      output
      |> Nx.backend_transfer()
      |> Nx.flatten()
      |> Nx.to_flat_list()

    cond do
      length(values) != dim ->
        {:error, {:unexpected_dimension, length(values), dim}}

      norm(values) == 0.0 ->
        {:error, :zero_embedding}

      true ->
        {:ok, quantise_unit(values)}
    end
  end

  # The unit vector's largest value maps to 127, the smallest to -127.
  defp quantise_unit(values) do
    norm = norm(values)
    unit = Enum.map(values, &(&1 / norm))
    scale = unit |> Enum.max_by(&abs/1) |> abs() |> Kernel./(127)
    vector = for value <- unit, into: <<>>, do: <<round(value / scale)::signed-8>>

    %{vector: vector, scale: scale}
  end

  defp norm(values), do: values |> Enum.reduce(0.0, &(&2 + &1 * &1)) |> :math.sqrt()
end
