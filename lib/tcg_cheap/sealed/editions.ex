defmodule TcgCheap.Sealed.Editions do
  @moduledoc """
  The language edition of a product, decided per Cardmarket expansion (every
  product of an expansion shares it), except for the few products Cardmarket
  files with another edition's (`for_product/2`).

  Cardmarket publishes no languages. In order:

    1. The product names, when at least a third of them say it: a language
       word ("JP", "Japanese", "Chinese", "ID/TH", …) or a Chinese set code
       such as "CBB3C:", "CSVH1aC:" or "CSNC:". A third, not one: an English
       expansion may hold a single "JP Raging Bolt" deck. Names come first
       because TCGdex sometimes points a Japanese set at a Chinese expansion.
    2. TCGdex: an expansion holding the cards of a Japanese TCGdex set is
       Japanese, of an English one English (`TcgCheap.Cards.Set`).
       Asian editions other than Japanese point at the Japanese expansions
       there, so only English and Japanese sets are read.
    3. The expansions neither names nor TCGdex decide, listed here by hand:
       Japanese sets TCGdex has no cards for and sealed-only Asian products.
    4. Otherwise English, the international edition sold in Poland.
  """

  use Gettext, backend: TcgCheapWeb.Gettext

  alias TcgCheap.CompiledRegex

  @editions [
    en: "Angielska",
    ja: "Japońska",
    zh: "Chińska",
    ko: "Koreańska",
    id: "Indonezyjska",
    th: "Tajska"
  ]

  # Japanese sets TCGdex lists no cards for (so rule 2 cannot link them) and
  # whose names Cardmarket files in English. Checked on 2026-12-02 against
  # Bulbapedia's lists of Japanese and English expansions: the name is a Japanese
  # main set or subset and no English expansion has it. Cardmarket lists the
  # Korean and Chinese printings of some of them under the same products; they
  # are Japanese here as rule 2 makes the sets TCGdex does link. Includes Shiny
  # Star V, Time Gazer and Aura Seeker (M7, released 2026-11-27). Pokémon VS, the
  # Expansion Sheet Series, the 10th Movie Commemoration Set, the LV.X Collection
  # Packs, Rainbow Island (with Tropical Island) and McDonald's Pokémon-e Minimum
  # Pack were checked on 2026-12-04 against their Bulbapedia product pages
  # ("exclusively released in Japanese") and against the product lists of Pokémon
  # Korea (pokemoncard.co.kr) and the Traditional Chinese publisher
  # (asia.pokemon-card.com), which hold no counterpart; most predate those lists.
  #
  # Reviewed on 2026-12-13: Cardmarket also files four Japanese main sets in
  # English, Shocking Volt Tackle (S4), Matchless Fighters (S5a), Explosive Flame
  # Walker (S2a) and the Pokémon GO Enhanced Expansion Pack (S10b); TCGdex lists
  # each of the four under its Japanese name and has no English set of that name.
  # The 25th Anniversary Collection (S8a) joins them: its booster, booster box,
  # Special Set and Special Set Bundle Box are the Japanese products of
  # pokemon-card.com/ex/25th/products (released 2021-10-22), while the six
  # Premium Collection Boxes and three promo blisters Cardmarket files in the
  # same expansion are Traditional Chinese, Hong Kong and Taiwan (PokéBeach,
  # 2021-10-26), and are excepted per product in `@known_products`.
  @japanese_sets [
    3219,
    3274,
    3279,
    3284,
    3289,
    3294,
    3384,
    3479,
    3580,
    3751,
    3781,
    3826,
    3984,
    3989,
    3994,
    3999,
    4004,
    4009,
    4014,
    4019,
    4024,
    4029,
    4034,
    4039,
    4044,
    4049,
    4054,
    4059,
    4064,
    4069,
    4074,
    4094,
    4168,
    4169,
    4178,
    4180,
    4182,
    4184,
    4185,
    4193,
    4194,
    4195,
    4200,
    4201,
    4203,
    4204,
    4208,
    4209,
    4210,
    4213,
    4214,
    4261,
    4262,
    4265,
    4272,
    4273,
    4280,
    4281,
    4282,
    4283,
    4286,
    4289,
    4297,
    4302,
    4304,
    4305,
    4308,
    4309,
    4310,
    4313,
    4317,
    4318,
    4330,
    4345,
    4357,
    4463,
    4464,
    4465,
    4466,
    4467,
    4506,
    4507,
    4508,
    4509,
    4786,
    4973,
    5021,
    5022,
    5023,
    5024,
    5025,
    5693,
    5700,
    5703,
    5709,
    5710,
    5711,
    5712,
    5713,
    5714,
    5864,
    5869,
    5872,
    5873,
    5877,
    6932
  ]

  # Japanese-only decks, kits and boxes whose Bulbapedia page calls them
  # Japan-exclusive (or lists no release outside Japan), checked on 2026-12-02
  # and 2026-12-04, among them Start Deck 100 Battle Collection CoroCiao
  # Version, the Single Strike and Rapid Strike Premium Trainer Boxes, the
  # constructed starter decks of the e-Card and ADV eras, the V Starter Decks
  # and the Original Era gym decks. The 2026-12-04 ones
  # were also looked up in the product lists of Pokémon Korea
  # (pokemoncard.co.kr) and of the Traditional Chinese publisher
  # (asia.pokemon-card.com): neither has a counterpart (older products predate
  # those lists). Products also released in Korean or Traditional Chinese stay
  # out: the edition of those is not known.
  #
  # Reviewed on 2026-12-13: the decks, boxes, sheets and promo packs Cardmarket
  # files in English under ids 4196, 4217, 4248, 4251 and 4276 were looked for
  # in the product lists of Pokémon Korea (pokemoncard.co.kr/card/category/info1,
  # info2 and info3) and of the Traditional Chinese publisher
  # (asia.pokemon-card.com/tw/products/), which list no counterpart. The same
  # lists were read for every other English-named product line Cardmarket files
  # as an expansion of its own, and they name the Korean or Traditional Chinese
  # release of it (the VMAX and V Starter Decks, the GX Tag Team and Family
  # sets, the Mega Battle and Half Decks, the Beginning Sets, the High-Class
  # Decks, the Start Decks, the VSTAR and ex products, the Deck Build Boxes and
  # Special Sets), so those expansions stay English, except those that
  # `@known_by_hand` files as Japanese: the Ruler of the Black Flame Deck Build
  # Box (5422), the Venusaur & Charizard & Blastoise Special Deck Set ex (5525),
  # the V-UNION Special Card Sets (4381), the VSTAR Special Set (5098), the
  # Generations Start Decks (5927), the Battle Partners and TAG TEAM GX Deck Build
  # Boxes (5997, 4247), the Premium Trainer Boxes ex and VSTAR (5221, 4515) and the
  # ex Special Set (5351).
  @japanese_sealed_only [
    3389,
    3605,
    3610,
    3615,
    3717,
    3974,
    4084,
    4099,
    4104,
    4109,
    4129,
    4134,
    4173,
    4179,
    4181,
    4187,
    4188,
    4189,
    4190,
    4191,
    4192,
    4196,
    4197,
    4198,
    4199,
    4205,
    4206,
    4207,
    4211,
    4217,
    4238,
    4248,
    4249,
    4251,
    4253,
    4254,
    4255,
    4256,
    4257,
    4263,
    4264,
    4268,
    4269,
    4270,
    4271,
    4276,
    4278,
    4279,
    4303,
    4306,
    4307,
    4311,
    4312,
    4315,
    4316,
    4361,
    4490,
    5059,
    5061,
    5410,
    5681,
    5682,
    5683,
    5684,
    5685,
    5686,
    5694,
    5695,
    5698,
    5699,
    5715,
    5716,
    5717,
    5718,
    5719,
    5720,
    5721,
    5722,
    5723,
    5724,
    5725,
    5726,
    5727,
    5728,
    5729,
    5835,
    5863,
    5866,
    5867,
    5868,
    5870,
    5871,
    5874,
    5875,
    5876,
    5914,
    5915,
    6382,
    6509,
    6510,
    6963
  ]

  # Sealed-only expansions without TCGdex data, checked by hand on 2026-11-01.
  @known_by_hand %{
    # Eevee Heroes, Heat Wave Arena
    4239 => :ja,
    6037 => :ja,
    # Starter Set ex, MEGA Starter Sets
    6016 => :ja,
    6017 => :ja,
    6259 => :ja,
    6260 => :ja,
    6637 => :ja,
    6638 => :ja,
    6639 => :ja,
    # Gem Pack badges and the Mid-Autumn gift box
    5838 => :zh,
    # Checked against Polish shop listings ("CHI", "CHINA", "Chiński") or the
    # "CSM2.1C:" code on 2026-11-04: Eevee Evolution Advanced Gift Boxes, Card
    # Display Set Gift Boxes (Eevee, Charizard), Pikachu Legendary Celebration,
    # Golden Energy.
    6401 => :zh,
    6356 => :zh,
    6357 => :zh,
    6348 => :zh,
    6548 => :zh,
    # Checked on 2026-11-09 against the publisher (pokemon-card.com) and
    # TCGplayer's Pokémon Japan line: Stellar Tera Type Starter Sets Sylveon ex
    # and Ceruledge ex, Premium Trainer Box MEGA (Japanese and Korean only).
    5841 => :ja,
    5842 => :ja,
    6239 => :ja,
    # Pikachu & Eevee Quicksand Card Display Pendant Gift Box: Cardmarket's
    # expansion says "Sword & Shield S-Chinese".
    6303 => :zh,
    # Shining Pokémon Poké Ball Gift Box, a Simplified Chinese exclusive released
    # on 2023-03-17 (Bulbapedia "Shining Pokémon Poké Ball Gift Box (ATCG)",
    # checked on 2026-12-04).
    6369 => :zh,
    # "Card Display Set Gift Box Gengar" and its case, as the Eevee and Charizard
    # boxes above: Cardmarket offers it in Simplified Chinese only (checked on
    # 2026-12-25).
    6350 => :zh,
    # "CMTC: Winning Partners": the two-card theme pack and its gift boxes, a
    # Simplified Chinese release of 2027-01-15 (pokemon.cn/tcg/product/22427.html,
    # checked on 2026-12-25). The code has no digit and no leading "CS".
    7023 => :zh,
    # Terastal Starter Sets Skeledirge ex and Mewtwo ex (Japan, 2023-09-22; also
    # Traditional Chinese) and the Eevee Heroes VMAX Special Set with its promo
    # card pack (Japan, 2021-05-28; also Korean), none printed in English
    # (Bulbapedia, checked on 2026-12-06). Cardmarket files the Asian copies as
    # one product; Japanese as for Terastal Festival ex below.
    5476 => :ja,
    5477 => :ja,
    4240 => :ja,
    # Ruler of the Black Flame Deck Build Box (Japan, 2023-07-28,
    # pokemon-card.com/ex/sv3) and Venusaur & Charizard & Blastoise Special Deck
    # Set ex (Japan, 2023-11-10, pokemon-card.com/products/sv/svg.html), checked
    # on 2026-12-28: neither was printed in English; Japanese as for the Terastal
    # Starter Sets above.
    5422 => :ja,
    5525 => :ja,
    # V-UNION Special Card Sets (Japan, 2021-08-20,
    # pokemon-card.com/products/s/sp5.html), VSTAR Special Set (Japan, 2022-08-05,
    # pokemon-card.com/products/s/sp6.html) and Generations Start Decks (Japan,
    # 2024-11-22), checked on 2027-01-01 there and on Bulbapedia, which lists
    # other Asian editions of them but no English one; shops sell them as
    # Japanese.
    4381 => :ja,
    5098 => :ja,
    5927 => :ja,
    # Checked on 2027-01-02 on the publisher's pages: Premium Trainer Boxes ex
    # (2023-01-20, pokemon-card.com/products/sv/svb.html) and VSTAR (2022-01-14,
    # products/s/sk.html), Deck Build Boxes Battle Partners (2025-01-24, ex/sv9)
    # and TAG TEAM GX (2019-03-01, products/sm/smn.html), and the ex Special Set
    # with its promo card pack (2023-05-19, products/sv/svp1.html). Each holds
    # boosters of a set that has no English printing under that name.
    5221 => :ja,
    4515 => :ja,
    5997 => :ja,
    4247 => :ja,
    5351 => :ja,
    # Lillie's Support Gift Box, a Simplified Chinese gift box
    # (pokemon.cn/tcg/product/16365.html, checked on 2026-12-28).
    6366 => :zh,
    # "CSVNC: Land of Kitakami Special Pack" and the four Ogerpon Gift Boxes
    # that hold it (Simplified Chinese, May 2026); one code in five names is
    # below the names' third.
    6579 => :zh,
    # Indonesian and Thai sets whose names say the language in under a third of
    # their products (Bulbapedia, 2026-11-24: "released exclusively in Thailand
    # and Indonesia"): Presence of Champions, Bonds of Destiny, Stellar Lightning,
    # Void Blast, Shadow Threat (Shadowy Threats), and Indigo Flame (Blue Blaze:
    # its Gastly, Jigglypuff and Pawmi 2-Pack Blisters are Blue Blaze cards).
    6413 => :id,
    6415 => :id,
    6419 => :id,
    6519 => :id,
    6596 => :id,
    6417 => :id
  }

  @known Map.merge(Map.new(@japanese_sets ++ @japanese_sealed_only, &{&1, :ja}), @known_by_hand)

  # Products of another edition than their expansion's, by Cardmarket product
  # id, checked against Polish shop listings ("Japoński", "JPN") on 2026-11-04.
  @known_products %{
    # Ninja Spinner (M4) Booster, Booster Box and Booster Box Case, filed with
    # Traditional Chinese value sets
    873_179 => :ja,
    873_182 => :ja,
    873_183 => :ja,
    # Terastal Festival ex (sv8a) Booster, Booster Box and Booster Box Case:
    # Cardmarket lists Japanese and Korean copies as one product, in an
    # expansion whose two Korean accessories make it Korean; Polish shops sell
    # the Japanese edition. Checked on 2026-11-07.
    794_933 => :ja,
    794_934 => :ja,
    800_365 => :ja,
    # Pokémon Center Tohoku, Hiroshima and Fukuoka Special Boxes, filed with the
    # English Scarlet & Violet products
    830_070 => :ja,
    830_071 => :ja,
    830_072 => :ja,
    # Pokémon Center Yokohama Special Box (2018), sold only at Pokémon Center
    # Yokohama and Pokémon Center Online (pokemon.co.jp), checked on 2026-11-09
    575_116 => :ja,
    # Japan Post Stamp Box (2021-08-25): stamps, two promo cards and a family
    # deck set of the Japanese game, sold by Japan Post
    # (post.japanpost.jp/kitte/collection/archive/2021/0825_01), filed with the
    # English Pokémon Products; checked on 2026-12-25
    580_605 => :ja,
    # Japanese boxes filed with the English Pokémon Products, checked on
    # 2026-12-28: It's Mimikyu (Pokémon Center, 2018-02-10) and Lillie & Cosmog
    # (2017-06-17) Special Boxes (pokeboon.com), and the Nessa's Rest and Raihan's
    # Indomitability Trainer Card Collections
    # (pokemon-card.com/info/2021/20210712_002970.html).
    575_117 => :ja,
    575_119 => :ja,
    573_766 => :ja,
    573_763 => :ja,
    # The two Yu Nagaba Special Boxes (Japan, 2021-07 and 2023-05-24,
    # pokemon-card.com/info/2021/20210611_002979.html and info/003911.html) and the
    # Sword & Shield Precious Collector Box (Pokémon Center Online, 2022,
    # pokemon-card.com/info/003394.html), filed with the English Pokémon Products;
    # checked on 2027-01-01
    650_460 => :ja,
    708_470 => :ja,
    657_079 => :ja,
    # Double ex Start Deck "Generations": the name of the Chinese, Indonesian and
    # Thai release of the Generations Start Decks, so not Japanese like the rest
    # of its expansion; which of the three it is, is not known.
    841_268 => :en,
    # 25th Anniversary Collection (S8a): the Booster, Booster Box, Special Set and
    # Special Set Bundle Box are the Japanese products released on 2021-10-22
    # (pokemon-card.com/ex/25th/products, checked on 2026-12-13). The six Premium
    # Collection Boxes and three promo blisters in the same Cardmarket expansion
    # are Traditional Chinese, released in Hong Kong and Taiwan on 2021-10-20,
    # 2021-11-11 and 2021-12-17 (PokéBeach, 2021-10-26).
    570_886 => :ja,
    579_346 => :ja,
    580_608 => :ja,
    586_051 => :ja,
    586_191 => :zh,
    586_192 => :zh,
    586_193 => :zh,
    586_194 => :zh,
    586_195 => :zh,
    586_196 => :zh,
    586_197 => :zh,
    586_198 => :zh,
    586_199 => :zh
  }

  @words [
    {~w(jp japanese), :ja},
    {~w(chinese), :zh},
    {~w(korean), :ko},
    {~w(indonesian), :id},
    {~w(thai), :th}
  ]

  # Most codes hold a digit ("CBB3C", "CSV9.5C"); a few are letters between
  # "CS" and "C" ("CSFC", "CSNC", "CSMAC").
  defp chinese_code_regex,
    do: CompiledRegex.get(fn -> ~r/\A([A-Za-z0-9.]*\d[A-Za-z0-9.]*C|CS[A-Z]*C):\s*(.*)\z/s end)

  defp non_letter_regex, do: CompiledRegex.get(fn -> ~r/[^a-z]+/ end)

  @spec all() :: [atom()]
  def all, do: Keyword.keys(@editions)

  @spec label(atom()) :: String.t()
  def label(edition), do: translate_label(Keyword.fetch!(@editions, edition))

  @spec labels() :: keyword(String.t())
  def labels, do: Enum.map(@editions, fn {key, label} -> {key, translate_label(label)} end)

  defp translate_label("Angielska"), do: gettext("Angielska")
  defp translate_label("Japońska"), do: gettext("Japońska")
  defp translate_label("Chińska"), do: gettext("Chińska")
  defp translate_label("Koreańska"), do: gettext("Koreańska")
  defp translate_label("Indonezyjska"), do: gettext("Indonezyjska")
  defp translate_label("Tajska"), do: gettext("Tajska")

  @doc ~S'A short tag for the edition: "JP", "CN", …'
  @spec tag(atom()) :: String.t()
  def tag(:ja), do: "JP"
  def tag(:zh), do: "CN"
  def tag(edition), do: edition |> Atom.to_string() |> String.upcase()

  @doc """
  The edition of every expansion, given the product names per expansion and
  the TCGdex languages found for expansions (`%{expansion_id => "ja"}`).
  """
  @spec by_expansion(%{integer() => [String.t()]}, %{integer() => String.t()}) ::
          %{integer() => atom()}
  def by_expansion(names, tcgdex) do
    Map.new(names, fn {expansion, names} ->
      edition =
        from_names(names) || from_tcgdex(Map.get(tcgdex, expansion)) ||
          Map.get(@known, expansion, :en)

      {expansion, edition}
    end)
  end

  @doc ~S"""
  Splits a leading Chinese set code off a product name:
  "CBB3C: Gem Pack Vol. 3 Booster" → `{"CBB3C", "Gem Pack Vol. 3 Booster"}`;
  nil for a name without one.
  """
  @spec chinese_code(String.t()) :: {String.t(), String.t()} | nil
  def chinese_code(name) do
    case Regex.run(chinese_code_regex(), name, capture: :all_but_first) do
      [code, rest] -> {code, rest}
      nil -> nil
    end
  end

  @doc "The edition of a product, given its Cardmarket id and its expansion's edition."
  @spec for_product(integer(), atom()) :: atom()
  def for_product(cardmarket_id, expansion_edition),
    do: Map.get(@known_products, cardmarket_id, expansion_edition)

  defp from_names(names) do
    case names |> Enum.map(&from_name/1) |> Enum.reject(&is_nil/1) |> Enum.frequencies() do
      counts when map_size(counts) == 0 ->
        nil

      counts ->
        {edition, count} = Enum.max_by(counts, &elem(&1, 1))
        if count * 3 >= length(names), do: edition
    end
  end

  defp from_tcgdex("ja"), do: :ja
  defp from_tcgdex("en"), do: :en
  defp from_tcgdex(_language), do: nil

  defp from_name(name) do
    words = name |> String.downcase() |> String.split(non_letter_regex(), trim: true)

    cond do
      chinese_code(name) -> :zh
      String.contains?(name, "ID/TH") -> :id
      true -> Enum.find_value(@words, &from_words(&1, words))
    end
  end

  defp from_words({tags, edition}, words), do: Enum.any?(tags, &(&1 in words)) && edition
end
