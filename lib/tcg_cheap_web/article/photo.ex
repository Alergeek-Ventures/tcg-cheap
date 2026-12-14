defmodule TcgCheapWeb.Article.Photo do
  @moduledoc """
  A guide photograph stored at several widths, so a screen asks for the file
  it can actually show: a phone takes the 800 px file, a desktop at 2x takes
  the 2400 px one, and the layout never stretches a small picture.

  Every variant lives beside its base name in the guides images directory:
  `pokemon-collection-800.webp`, `-1600.webp` and `-2400.webp` are encoded from
  the photograph's own original at full resolution (WebP, quality 85 for the
  two smaller ones and 82 for the largest, so card text stays crisp), and the
  item names the original's pixel size as the picture's `width` and `height` so
  the column holds its place before the file arrives. `src` is the 1600 px
  file, which every browser that ignores `srcset` can still show.

  `sizes` states the width the picture takes in the layout: the hero breaks out
  of the article's 48rem column up to 64rem on a wide screen, a half figure
  takes half the column, and a full figure the column itself. The page decides
  `loading` and `fetchpriority`: the opening figure is the one a reader sees
  first and loads eagerly; everything below the fold waits.
  """

  @widths [800, 1600, 2400]

  @typedoc """
  One photograph ready for the `:photos` block: the file the browser shows by
  default, its `alt` text, the widths it may pick from, the width the layout
  gives it, the original's pixel size, and how it is fetched.
  """
  @type item :: %{
          required(:src) => String.t(),
          required(:alt) => String.t(),
          required(:srcset) => String.t(),
          required(:sizes) => String.t(),
          required(:width) => pos_integer(),
          required(:height) => pos_integer(),
          required(:loading) => String.t(),
          optional(:fetchpriority) => String.t()
        }

  @doc """
  The opening picture: as wide as the article's column allows and a little
  wider on a desk, loaded eagerly with a high fetch priority.
  """
  @spec hero(String.t(), {pos_integer(), pos_integer()}, String.t()) :: item()
  def hero(base, dims, alt) do
    item(base, dims, alt, "(min-width: 80rem) 1024px, 100vw", "eager", "high")
  end

  @doc """
  A picture that fills the article's column, loaded when it comes near the
  screen.
  """
  @spec column(String.t(), {pos_integer(), pos_integer()}, String.t()) :: item()
  def column(base, dims, alt) do
    item(base, dims, alt, "(min-width: 48rem) 768px, 100vw", "lazy", nil)
  end

  @doc """
  One of two pictures standing side by side on a desk: half the column there,
  the whole width on a phone.
  """
  @spec half(String.t(), {pos_integer(), pos_integer()}, String.t()) :: item()
  def half(base, dims, alt) do
    item(base, dims, alt, "(min-width: 48rem) 384px, 100vw", "lazy", nil)
  end

  # Each width the layout asks for, named as the base, a dash and the width;
  # the original's own size caps the list, since a wider file would only be an
  # upscale.
  defp item(base, {width, height}, alt, sizes, loading, priority) do
    widths = Enum.filter(@widths, &(&1 <= width))

    %{
      src: variant(base, List.last(widths) || List.first(@widths)),
      alt: alt,
      srcset: srcset(base, widths),
      sizes: sizes,
      width: width,
      height: height,
      loading: loading,
      fetchpriority: priority
    }
    |> then(&if(priority, do: &1, else: Map.delete(&1, :fetchpriority)))
  end

  # `src` is the largest file no wider than the original, so a browser without
  # `srcset` never asks for a variant that was not generated. A caller whose
  # original is narrower than 800 px has no correct file; it gets the smallest
  # variant rather than a 404 from a name that was never written.
  defp variant(base, width), do: base <> "-" <> Integer.to_string(width) <> ".webp"

  defp srcset(_base, []), do: nil

  defp srcset(base, widths),
    do: Enum.map_join(widths, ", ", &"#{base}-#{&1}.webp #{&1}w")
end
