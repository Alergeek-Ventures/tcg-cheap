defmodule TcgCheap.Cards.ScannerModel do
  @moduledoc """
  The card scanner's two models and the preprocessing each expects, as
  `priv/scanner/model.json` declares them:

      {"version": "pokeum-int8-1", "height": 224, "width": 224,
       "mean": [0.485, 0.456, 0.406], "std": [0.229, 0.224, 0.225], "dim": 384,
       "browser": {"version": "mnv4s-student-1", "height": 224, "width": 160,
                   "mean": [0.485, 0.456, 0.406], "std": [0.229, 0.224, 0.225],
                   "accept": 0.72, "tie": 0.10, "sibling": 0.85}}

  The server's model (`priv/scanner/model.onnx`) embeds the cards' pictures
  for the index; its version names the rows (`TcgCheap.Cards.ScannerEmbedding`)
  and the index (`TcgCheap.Cards.ScannerIndex`) follows it. The browser's
  model (`priv/scanner/browser.onnx`) is a small one trained to embed camera
  crops into the same space, so the phone runs it on every frame against the
  server model's vectors. Its similarities run lower than the server model's
  own, so it brings its thresholds: the similarity a frame needs to name a
  card (`accept`), and which other cards of a frame are printings of the same
  picture: those the index holds as near copies of the best (`sibling`, the
  cosine of the two cards' rows) that score close to it in the frame (`tie`).
  A reprint's frame scores about as well for the original as for itself, so
  the page offers all of them. Nothing here assumes a size or a dimension: a
  new model is new files with a new version.
  """

  @enforce_keys [:version, :height, :width, :mean, :std, :dim, :browser]
  defstruct @enforce_keys

  @type browser :: %{
          version: String.t(),
          height: pos_integer(),
          width: pos_integer(),
          mean: [float()],
          std: [float()],
          accept: float(),
          tie: float(),
          sibling: float()
        }

  @type t :: %__MODULE__{
          version: String.t(),
          height: pos_integer(),
          width: pos_integer(),
          mean: [float()],
          std: [float()],
          dim: pos_integer(),
          browser: browser()
        }

  @dir "priv/scanner"

  @doc "The directory the model files live in."
  @spec dir() :: String.t()
  def dir, do: Application.app_dir(:tcg_cheap, @dir)

  @doc "The server model's ONNX weights, which embed the cards' pictures."
  @spec model_path() :: String.t()
  def model_path, do: Path.join(dir(), "model.onnx")

  @doc "The browser model's ONNX weights, which embed the camera's crops."
  @spec browser_path() :: String.t()
  def browser_path, do: Path.join(dir(), "browser.onnx")

  @doc "Reads and validates the models' declaration."
  @spec load() :: {:ok, t()} | {:error, term()}
  def load do
    with {:ok, body} <- File.read(Path.join(dir(), "model.json")),
         {:ok, data} <- Jason.decode(body) do
      parse(data)
    end
  end

  @doc "Reads the models' declaration, raising when it is missing or malformed."
  @spec load!() :: t()
  def load! do
    case load() do
      {:ok, model} -> model
      {:error, reason} -> raise "the card scanner's model.json is unusable: #{inspect(reason)}"
    end
  end

  defp parse(data) when is_map(data) do
    with {:ok, input} <- input(data),
         dim when is_integer(dim) and dim > 0 <- data["dim"],
         {:ok, browser} <- browser(data["browser"]) do
      {:ok, struct!(__MODULE__, Map.merge(input, %{dim: dim, browser: browser}))}
    else
      _invalid -> {:error, :invalid_model_json}
    end
  end

  defp parse(_data), do: {:error, :invalid_model_json}

  defp browser(data) when is_map(data) do
    with {:ok, input} <- input(data),
         accept when is_number(accept) and accept > 0 and accept < 1 <- data["accept"],
         tie when is_number(tie) and tie >= 0 and tie < 1 <- data["tie"],
         sibling when is_number(sibling) and sibling > 0 and sibling < 1 <- data["sibling"] do
      {:ok, Map.merge(input, %{accept: accept * 1.0, tie: tie * 1.0, sibling: sibling * 1.0})}
    end
  end

  defp browser(_data), do: :error

  # A model's version and the picture it takes.
  defp input(data) when is_map(data) do
    with version when is_binary(version) and version != "" <- data["version"],
         height when is_integer(height) and height > 0 <- data["height"],
         width when is_integer(width) and width > 0 <- data["width"],
         {:ok, mean} <- channels(data["mean"]),
         {:ok, std} <- channels(data["std"]),
         true <- Enum.all?(std, &(&1 > 0)) do
      {:ok, %{version: version, height: height, width: width, mean: mean, std: std}}
    end
  end

  # One value per colour channel, as the model was trained.
  defp channels([_, _, _] = values) do
    if Enum.all?(values, &is_number/1), do: {:ok, Enum.map(values, &(&1 * 1.0))}
  end

  defp channels(_values), do: :error
end
