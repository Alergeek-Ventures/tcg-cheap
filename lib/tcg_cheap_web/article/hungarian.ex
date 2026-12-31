defmodule TcgCheapWeb.Article.Hungarian do
  @moduledoc "The Hungarian definite article before a name the page reads from data."

  @doc ~S'''
  A shop's name behind its article: "a TCGbolt", "az Empik". An abbreviation
  is read letter by letter, so its first letter's name decides: "az RGFK"
  (er-gé-ef-ká), but "a TCG Center" (té-cé-gé); so does an X before a
  consonant: "az Xzone" (iksz-zón).
  '''
  @spec with_article(String.t()) :: String.t()
  def with_article(name) do
    if name =~ ~r/^[aáeéiíoóöőuúüű]/iu or
         name =~ ~r/^([FLMNRSX][B-DF-HJ-NP-TV-XZ]+\b|X[b-df-hj-np-tv-xz])/,
       do: "az " <> name,
       else: "a " <> name
  end
end
