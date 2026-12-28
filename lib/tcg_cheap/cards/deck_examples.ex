defmodule TcgCheap.Cards.DeckExamples do
  @moduledoc """
  Decks of one large tournament that the deck page prices before a visitor
  pastes their own: twelve kinds of deck from its best 64, each as its best
  placed player listed it at Limitless. Replace the lists together with the
  tournament's name and date.

  `difficulty` is our own judgement of how much a deck asks of its player:

    * 0 – one plan and one attacker, a first deck
    * 1 – the same plan most games, with a choice of attackers
    * 2 – several plans, chosen against the opponent
    * 3 – many small decisions every turn, and one wrong can lose the game
  """

  alias TcgCheap.Cards.Deck
  alias TcgCheap.Sealed.{Cache, Market}

  @tournament %{
    name: "Regional Las Vegas",
    date: ~D[2026-12-03],
    url: "https://limitlesstcg.com/tournaments/587"
  }

  @decks [
    %{
      key: "basic-box",
      name: "Basic Box",
      lead: "Mega Kangaskhan ex",
      place: 1,
      difficulty: 1,
      list: ~S"""
      Pokémon (20)
      4 Mega Kangaskhan ex MEG 104
      3 Meowth ex POR 62
      2 Lillie's Clefairy ex JTG 56
      2 Latias ex SSP 76
      2 Teal Mask Ogerpon ex TWM 25
      1 Iron Leaves ex TEF 25
      1 Passimian SSP 111
      1 Chien-Pao SSP 56
      1 Wellspring Mask Ogerpon ex TWM 64
      1 Raging Bolt ex TEF 123
      1 Fezandipiti ex ASC 142
      1 Talonflame ex DLR 88

      Trainer (26)
      4 Crispin SCR 133
      2 Cyrano SSP 170
      2 Boss's Orders MEG 114
      1 Ciphermaniac's Codebreaking TEF 145
      1 Judge POR 76
      4 Ultra Ball MEG 131
      4 Energy Switch MEG 115
      2 Night Stretcher ASC 196
      1 Glass Trumpet SCR 135
      1 Unfair Stamp TWM 165
      1 Lillie's Pearl JTG 151
      3 Area Zero Underdepths SCR 131

      Energy (14)
      6 Grass Energy MEE 9
      3 Psychic Energy MEE 13
      2 Fighting Energy MEE 14
      2 Lightning Energy MEE 12
      1 Water Energy MEE 11
      """
    },
    %{
      key: "ns-zoroark",
      name: "N's Zoroark",
      lead: "N's Zoroark ex",
      place: 2,
      difficulty: 2,
      list: ~S"""
      Pokémon (17)
      4 N's Zorua JTG 97
      4 N's Zoroark ex JTG 98
      2 Munkidori TWM 95
      2 Pecharunt ex SFA 39
      2 N's Zekrom ASC 155
      1 Fezandipiti ex ASC 142
      1 Meowth ex POR 62
      1 Budew ASC 16

      Trainer (35)
      4 Lillie's Determination MEG 119
      3 Boss's Orders MEG 114
      1 Janine's Secret Art PRE 112
      1 Black Belt's Training JTG 143
      1 Judge POR 76
      1 Cyrano SSP 170
      4 N's PP Up JTG 153
      4 Ultra Ball MEG 131
      4 Buddy-Buddy Poffin TEF 144
      2 Poké Pad POR 81
      2 Night Stretcher ASC 196
      1 Secret Box TWM 163
      1 Special Red Card CRI 82
      2 Binding Mochi PRE 95
      2 Team Rocket's Watchtower DRI 180
      1 N's Castle JTG 152
      1 Gravity Mountain SSP 177

      Energy (8)
      8 Darkness Energy MEE 15
      """
    },
    %{
      key: "mega-excadrill",
      name: "Mega Excadrill",
      lead: "Mega Excadrill ex",
      place: 5,
      difficulty: 1,
      list: ~S"""
      Pokémon (19)
      4 Beldum TEF 113
      4 Metang TEF 114
      2 Metagross CRI 61
      2 Drilbur PBL 46
      2 Mega Excadrill ex PBL 65
      2 Fezandipiti ex ASC 142
      2 Genesect ex BLK 67
      1 Shaymin DRI 10

      Trainer (25)
      4 Team Rocket's Petrel DRI 176
      3 Boss's Orders MEG 114
      2 Brock's Scouting JTG 146
      4 Team Rocket's Transceiver DRI 178
      3 Special Red Card CRI 82
      2 Pokégear 3.0 SVI 186
      1 Buddy-Buddy Poffin TEF 144
      1 Precious Trolley SSP 185
      1 Energy Recycler DRI 164
      2 Team Rocket's Watchtower DRI 180
      1 Jamming Tower TWM 153
      1 Gravity Mountain SSP 177

      Energy (16)
      16 Metal Energy MEE 16
      """
    },
    %{
      key: "dragapult",
      name: "Dragapult",
      lead: "Dragapult ex",
      place: 7,
      difficulty: 3,
      list: ~S"""
      Pokémon (20)
      4 Dreepy TWM 128
      4 Drakloak TWM 129
      3 Dragapult ex TWM 130
      2 Budew ASC 16
      2 Munkidori TWM 95
      1 Dunsparce TEF 128
      1 Dudunsparce TEF 129
      1 Dudunsparce ex JTG 121
      1 Meowth ex POR 62
      1 Fezandipiti ex ASC 142

      Trainer (31)
      4 Lillie's Determination MEG 119
      3 Boss's Orders MEG 114
      2 Crispin SCR 133
      1 Rosa's Encouragement POR 84
      1 Judge POR 76
      4 Buddy-Buddy Poffin TEF 144
      4 Poké Pad POR 81
      4 Crushing Hammer POR 71
      3 Ultra Ball MEG 131
      2 Night Stretcher ASC 196
      1 Unfair Stamp TWM 165
      2 Risky Ruins MEG 127

      Energy (9)
      3 Psychic Energy MEE 13
      3 Fire Energy MEE 10
      3 Darkness Energy MEE 15
      """
    },
    %{
      key: "rockets-honchkrow",
      name: "Rocket's Honchkrow",
      lead: "Team Rocket's Honchkrow",
      place: 11,
      difficulty: 2,
      list: ~S"""
      Pokémon (12)
      4 Team Rocket's Murkrow DRI 127
      3 Team Rocket's Honchkrow ASC 127
      2 Team Rocket's Porygon DRI 153
      1 Team Rocket's Porygon2 DRI 154
      2 Team Rocket's Articuno DRI 51

      Trainer (40)
      4 Team Rocket's Archer DRI 170
      4 Team Rocket's Ariana DRI 171
      4 Team Rocket's Petrel DRI 176
      4 Team Rocket's Proton DRI 177
      4 Team Rocket's Giovanni DRI 174
      4 Team Rocket's Transceiver DRI 178
      4 Roto-Stick PRE 127
      3 Night Stretcher ASC 196
      3 Poké Pad POR 81
      1 Ultra Ball MEG 131
      1 Miracle Headset SSP 183
      1 Brave Bangle WHT 80
      3 Team Rocket's Factory DRI 173

      Energy (8)
      4 Team Rocket's Energy DRI 182
      4 Ignition Energy WHT 86
      """
    },
    %{
      key: "mega-venusaur",
      name: "Mega Venusaur",
      lead: "Mega Venusaur ex",
      place: 17,
      difficulty: 0,
      list: ~S"""
      Pokémon (15)
      4 Teal Mask Ogerpon ex TWM 25
      2 Bulbasaur MEG 1
      2 Ivysaur MEG 2
      2 Mega Venusaur ex MEG 3
      1 Celebi MEG 12
      1 Tapu Bulu SFA 6
      1 Regigigas PRE 86
      1 Meowth ex POR 62
      1 Fezandipiti ex ASC 142

      Trainer (27)
      4 Lillie's Determination MEG 119
      2 Boss's Orders MEG 114
      1 Judge POR 76
      1 Dawn PFL 87
      4 Ultra Ball MEG 131
      4 Bug Catching Set TWM 143
      3 Tera Orb SSP 189
      2 Night Stretcher ASC 196
      1 Scoop Up Cyclone TWM 162
      2 Air Balloon ASC 181
      3 Forest of Vitality MEG 117

      Energy (18)
      18 Grass Energy MEE 9
      """
    },
    %{
      key: "alakazam-dudunsparce",
      name: "Alakazam Dudunsparce",
      lead: "Alakazam",
      place: 18,
      difficulty: 3,
      list: ~S"""
      Pokémon (20)
      3 Abra MEG 54
      1 Abra TWM 80
      4 Kadabra MEG 55
      3 Alakazam MEG 56
      3 Dunsparce JTG 120
      2 Dudunsparce TEF 129
      1 Elgyem BLK 40
      1 Genesect SFA 40
      1 Lillie's Clefairy ex JTG 56
      1 Fezandipiti ex ASC 142

      Trainer (32)
      4 Hilda WHT 84
      4 Dawn PFL 87
      2 Boss's Orders MEG 114
      4 Buddy-Buddy Poffin TEF 144
      4 Poké Pad POR 81
      2 Rare Candy MEG 125
      2 Wondrous Patch PFL 94
      1 Special Red Card CRI 82
      1 Night Stretcher ASC 196
      1 Sacred Ash DRI 168
      2 Counter Gain SSP 169
      1 Lillie's Pearl JTG 151
      3 Nighttime Mine ASC 197
      1 Battle Cage PFL 85

      Energy (8)
      4 Telepathic Psychic Energy POR 88
      2 Psychic Energy MEE 13
      1 Mist Energy TEF 161
      1 Enriching Energy SSP 191
      """
    },
    %{
      key: "cynthias-garchomp",
      name: "Cynthia's Garchomp",
      lead: "Cynthia's Garchomp ex",
      place: 20,
      difficulty: 1,
      list: ~S"""
      Pokémon (18)
      4 Cynthia's Gible DRI 102
      4 Cynthia's Gabite DRI 103
      3 Cynthia's Garchomp ex DRI 104
      2 Cynthia's Roselia DRI 7
      2 Cynthia's Roserade DRI 8
      1 Budew ASC 16
      1 Psyduck ASC 39
      1 Cynthia's Spiritomb DRI 129

      Trainer (34)
      3 Lillie's Determination MEG 119
      3 Judge POR 76
      3 Boss's Orders MEG 114
      3 Team Rocket's Petrel DRI 176
      2 Hilda WHT 84
      3 Buddy-Buddy Poffin TEF 144
      3 Poké Pad POR 81
      3 Fighting Gong MEG 116
      2 Night Stretcher ASC 196
      2 Premium Power Pro MEG 124
      1 Switch MEG 130
      1 Rare Candy MEG 125
      3 Cynthia's Power Weight DRI 162
      2 Battle Cage PFL 85

      Energy (8)
      4 Fighting Energy MEE 14
      3 Rocky Fighting Energy POR 87
      1 Neo Upper Energy TEF 162
      """
    },
    %{
      key: "dhelmise",
      name: "Dhelmise",
      lead: "Dhelmise",
      place: 35,
      difficulty: 2,
      list: ~S"""
      Pokémon (25)
      4 Poltchageist PBL 5
      2 Sinistcha PBL 6
      4 Dhelmise PBL 39
      3 Shuppet PBL 33
      3 Banette PBL 34
      2 Dunsparce JTG 120
      2 Dudunsparce TEF 129
      1 Dudunsparce ex JTG 121
      2 Lillie's Clefairy ex JTG 56
      1 Latias ex SSP 76
      1 Bloodmoon Ursaluna ex TWM 141

      Trainer (28)
      4 Lillie's Determination MEG 119
      3 Boss's Orders MEG 114
      3 Explorer's Guidance TEF 147
      3 Gwynn PBL 78
      4 Poké Pad POR 81
      4 Ultra Ball MEG 131
      3 Night Stretcher ASC 196
      1 Pokégear 3.0 SVI 186
      3 Prism Tower CRI 80

      Energy (7)
      4 Telepathic Psychic Energy POR 88
      2 Psychic Energy MEE 13
      1 Legacy Energy TWM 167
      """
    },
    %{
      key: "lucario-hariyama",
      name: "Lucario Hariyama",
      lead: "Mega Lucario ex",
      place: 46,
      difficulty: 1,
      list: ~S"""
      Pokémon (17)
      3 Riolu MEG 76
      3 Mega Lucario ex MEG 77
      2 Makuhita MEG 72
      2 Hariyama MEG 73
      2 Solrock MEG 75
      2 Lunatone MEG 74
      1 Genesect SFA 40
      1 Shaymin DRI 10
      1 Meowth ex POR 62

      Trainer (32)
      4 Lillie's Determination MEG 119
      2 Judge POR 76
      2 Boss's Orders MEG 114
      1 Wally's Compassion MEG 132
      4 Fighting Gong MEG 116
      4 Poké Pad POR 81
      4 Ultra Ball MEG 131
      4 Premium Power Pro MEG 124
      1 Switch MEG 130
      1 Secret Box TWM 163
      3 Air Balloon ASC 181
      2 Gravity Mountain SSP 177

      Energy (11)
      11 Fighting Energy MEE 14
      """
    },
    %{
      key: "festival-lead",
      name: "Festival Lead",
      lead: "Dipplin",
      place: 52,
      difficulty: 2,
      list: ~S"""
      Pokémon (20)
      2 Applin TWM 17
      2 Applin TWM 126
      3 Dipplin TWM 18
      3 Grookey TWM 14
      4 Thwackey TWM 15
      2 Goldeen TWM 44
      1 Seaking PRE 21
      1 Rellor TEF 23
      1 Rabsca TEF 24
      1 Shaymin DRI 10

      Trainer (35)
      4 Lillie's Determination MEG 119
      2 Boss's Orders MEG 114
      2 Gladion's Final Battle PBL 77
      1 Kieran TWM 154
      1 Lana's Aid TWM 155
      4 Buddy-Buddy Poffin TEF 144
      4 Poké Pad POR 81
      3 Ultra Ball MEG 131
      2 Night Stretcher ASC 196
      1 Switch MEG 130
      1 Tool Scrapper ASC 212
      1 Secret Box TWM 163
      2 Air Balloon ASC 181
      2 Brave Bangle WHT 80
      4 Festival Grounds TWM 149
      1 Forest of Vitality MEG 117

      Energy (5)
      3 Growing Grass Energy POR 86
      2 Grass Energy MEE 9
      """
    },
    %{
      key: "ethans-typhlosion",
      name: "Ethan's Typhlosion",
      lead: "Ethan's Typhlosion",
      place: 54,
      difficulty: 1,
      list: ~S"""
      Pokémon (19)
      4 Ethan's Cyndaquil DRI 32
      4 Ethan's Quilava DRI 33
      3 Ethan's Typhlosion DRI 34
      2 Dreepy TWM 128
      2 Drakloak TWM 129
      2 Victini SSP 21
      1 Shaymin DRI 10
      1 Fezandipiti ex ASC 142

      Trainer (36)
      4 Ethan's Adventure DRI 165
      3 Lillie's Determination MEG 119
      2 Boss's Orders MEG 114
      1 Lana's Aid TWM 155
      1 Kieran TWM 154
      4 Poké Pad POR 81
      4 Ultra Ball MEG 131
      3 Buddy-Buddy Poffin TEF 144
      2 Night Stretcher ASC 196
      2 Rare Candy MEG 125
      1 Redeemable Ticket JTG 156
      1 Special Red Card CRI 82
      1 Secret Box TWM 163
      1 Sacred Ash DRI 168
      2 Brave Bangle WHT 80
      2 Battle Cage PFL 85
      1 Team Rocket's Watchtower DRI 180
      1 Gravity Mountain SSP 177

      Energy (5)
      5 Fire Energy MEE 10
      """
    }
  ]

  @doc "The deck of a key, nil for an unknown one."
  @spec fetch(String.t()) :: map() | nil
  def fetch(key), do: Enum.find(@decks, &(&1.key == key))

  @doc """
  The tournament with its `decks`, the cheapest first: the `price` of the whole
  deck today, how many of its cards are in it (`found`, `from_cardmarket` of
  them not in the market's shops), what the whole deck costs in one order at
  Cardmarket (`whole_order`, nil when not every card has a price there) and pictures of its Pokémon (`fan`).
  """
  @spec priced(Market.t()) :: map()
  def priced(market) do
    Cache.fetch({__MODULE__, market.code}, fn ->
      decks =
        @decks
        |> Enum.map(&price(&1, market))
        |> Enum.sort_by(&{&1.total - &1.found, Decimal.to_float(&1.price)})

      Map.put(@tournament, :decks, decks)
    end)
  end

  defp price(example, market) do
    {:ok, list} = Deck.parse(example.list)
    deck = Deck.price(list, market)
    basket = Enum.at(deck.baskets, deck.cheapest)

    example
    |> Map.take([:key, :name, :place, :difficulty])
    |> Map.merge(%{
      fan: Deck.fan(list, example.lead, market),
      total: deck.total,
      found: basket.found,
      from_cardmarket: Deck.from_cardmarket(basket),
      price: basket.total,
      whole_order: whole_order(deck)
    })
  end

  defp whole_order(%{whole_order: %{left: [], total: total}}), do: total
  defp whole_order(_deck), do: nil
end
