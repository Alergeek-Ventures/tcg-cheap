defmodule TcgCheap.Cards.AscendedHeroes do
  @moduledoc """
  The pattern of each Ascended Heroes (ME2.5) card's patterned reverse, beside the
  energy one: a ball out of five, or Team Rocket's mark. A card has one of them
  only, so a shop's "Ball Pattern", or its "Poké Ball" for every ball, is the print
  other shops name exactly. Its ordinary holo print, where it has one, is cosmos,
  which a shop may call galaxy.

  The lists are TCGdex's `variants_detailed` of the set, read on 2026-12-31.
  Trainers' Pokémon have the Poké Ball and Team Rocket's theirs; the others are
  listed by name.
  """

  @poke_ball ~w(Hoopa Pecharunt)
  @friend_ball ~w(Chikorita Bayleef Budew Charmander Charmeleon Tepig Pignite Scorbunny Raboot Totodile
                  Croconaw Snom Frosmoth Glastrier Pikachu Raichu Marill Riolu Okidogi Rayquaza Noibat
                  Noivern Drampa)
  @love_ball ~w(Wurmple Silcoon Beautifly Cascoon Dustox Psyduck Golduck Snorunt Clefairy Clefable
                Togepi Togetic Togekiss Ralts Kirlia Swirlix Slurpuff Pancham Carbink Pangoro Dratini
                Dragonair Skitty Delcatty Terapagos)
  @quick_ball ["Tapu Koko"] ++
                ~w(Grubbin Entei Numel Camerupt Salandit Salazzle Tynamo Eelektrik Stunfisk
                   Helioptile Heliolisk Charjabug Vikavolt Meditite Medicham Scraggy Pawniard Bisharp
                   Kingambit Dreepy Drakloak)
  @dusk_ball ["Galarian Zigzagoon", "Galarian Linoone", "Galarian Obstagoon", "Fan Rotom"] ++
               ~w(Sneasel Weavile Misdreavus Mismagius Shuppet Banette Rotom Spectrier Munkidori
                  Hitmontop Lunatone Solrock Groudon Rolycoly Carkol Coalossal Gastly Haunter Poochyena
                  Mightyena Vullaby Mawile)

  @patterns for {pattern, names} <- [
                  {"poke ball", @poke_ball},
                  {"friend ball", @friend_ball},
                  {"love ball", @love_ball},
                  {"quick ball", @quick_ball},
                  {"dusk ball", @dusk_ball}
                ],
                name <- names,
                into: %{},
                do: {name, pattern}

  @title ~r/\b(ascended heroes|me0?2 5|asc|\d{3} 217)\b/
  @pattern_words ~r/\b((poke|friend|love|quick|dusk|master)\s*ball|ball pattern|reverse ball|rocket reverse)\b/

  @doc """
  The words of a title that describe the print (`TcgCheap.Cards.Matcher.print_words/2`)
  with the pattern named as the card's own; those of another set's card unchanged.
  """
  @spec name_print(String.t(), String.t()) :: String.t()
  def name_print(words, card_name) do
    if Regex.match?(@title, words) do
      words
      |> String.replace(@pattern_words, pattern(card_name) || "\\0")
      |> String.replace("galaxy holo", "cosmos holo")
    else
      words
    end
  end

  defp pattern("Team Rocket's " <> _name), do: "rocket reverse"

  defp pattern(card_name),
    do: @patterns[card_name] || if(String.contains?(card_name, "'s "), do: "poke ball")
end
