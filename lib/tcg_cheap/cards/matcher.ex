defmodule TcgCheap.Cards.Matcher do
  @moduledoc """
  Pure, conservative identity matching of English singles. Conflicting set
  evidence blocks matching; the longest named set wins over its parent. A printed
  denominator can suggest sets, but never resolves two cards on its own.
  A name must corroborate the number. Manual decisions belong to Offer,
  not this parser. No shop title or category is executable input.
  """
  alias TcgCheap.CompiledRegex
  alias TcgCheap.Sealed.Matcher

  # Each language's code and names, normalized, in the languages the shops write
  # in ("Japansk" is Danish and Swedish, "Japanse" Dutch, "Kitajski" Slovenian for
  # Chinese): whole words, then stems whose endings vary.
  defp languages,
    do:
      CompiledRegex.get(fn ->
        [
          {"ja",
           words(
             ~w(jp jap jpn japan japanese japans japanse japones japonesa japonia japonstina),
             ~w(japansk japanisch japonsk)
           )},
          {"zh",
           words(
             ~w(cn chn china chiny chinese chinees chines chinesa kinai),
             ~w(chinsk chinesisch cinsk kinesisk kinesk kitajsk)
           )},
          {"ko",
           words(
             ~w(kr kor korea korean koreai koreaans koreaanse coreano coreana),
             ~w(koreansk koreanisch korejsk)
           )},
          {"pl", ~r/\b(polska|polski|polskie|polskiej|polska wersja|lengyel)\b|\bpl\s*$/u},
          {"de",
           words(
             ~w(ger german deutsch deutsche deutscher deutsches deutschen deutschem duits duitse tysk tyska tyskt tyske alemao alema nemet),
             ~w(niemieck nemeck njemack nemsk)
           )},
          {"fr",
           words(
             ~w(french frans franse fransk franska franskt franske frances francesa francia),
             ~w(francais franzosisch francusk francosk francouzsk)
           )},
          {"it",
           words(
             ~w(italian italiaans italiaanse italiano italiana olasz),
             ~w(italiensk italienisch wlosk italsk italijansk talijansk)
           )},
          {"es",
           words(
             ~w(spanish spaans spaanse espanhol espanhola espanol espanola spanyol),
             ~w(spansk spanisch hiszpansk spanelsk spanjolsk)
           )},
          {"pt",
           words(
             ~w(portuguese portugues portuguesa portugees portugese portugal),
             ~w(portugisisk portugiesisch portugalsk)
           )},
          {"en", ~r/\b(eng|english|angielsk\w*|anglick\w*|angol)\b/u}
        ]
      end)

  defp words(whole, stems),
    do:
      Regex.compile!("\\b(#{Enum.join(whole ++ Enum.map(stems, &(&1 <> "\\w*")), "|")})\\b", "u")

  defp conditions,
    do:
      CompiledRegex.get(fn ->
        [
          {:near_mint, ~r/\b(nm\d?|near mint)\b/},
          {:light_played, ~r/\b(lp|light played|lightly played)\b/},
          {:excellent, ~r/\b(excellent|exc)\b/},
          {:good, ~r/\b(gd|good)\b/},
          {:played, ~r/\b(played|heavily played|hp)\b/},
          {:poor, ~r/\b(po|poor|damaged)\b/},
          {:mint, ~r/\bmint\b/}
        ]
      end)

  # A grade may follow its label: "CGC Pristine 10", "PSA Gem Mint 10", and a
  # hyphen or an en dash may stand between the two: "PSA - 10", "PSA – 10". The
  # dash belongs to PSA, CGC, BGS and Beckett only: "TAG - 1/181" is a tag-team
  # label and "ACE - 8/122" a name. Graded slabs are also written out of ten
  # ("PSA 10/10", "BGS - 9.5/10"), and a grade never ends in a printed fraction:
  # "TAG 1/181" is a card number. Cardmarket's service is named in full: the
  # marketplace's name alone is no grade.
  defp grading_regex,
    do:
      CompiledRegex.get(fn ->
        ~r/\b(?:(PSA|CGC|BGS|Beckett|Cardmarket\s+Grading)\s*(?:(?:pristine|gem\s*mint|mint|perfect|black\s*label)\s*)?[-\x{2013}]?\s*(10|[1-9](?:[.,]5)?)(?:\s*\/\s*10)?(?![\d\/]|[.,]\d)|(ACE|TAG)\s*(?:(?:pristine|gem\s*mint|mint|perfect|black\s*label)\s*)?(10|[1-9](?:[.,]5)?)\b(?!\s*\/))/iu
      end)

  defp not_card_regex,
    do:
      CompiledRegex.get(fn ->
        ~r/\b((?<!\btheme )deck|deck(?! exclusive\b)|talia|lot|bundle|zestaw|koszulki|sleeves|boosters?|box|display|jumbo|oversized?|proxy|replika|random|losow\w*|nahodn\w*|poskozen\w*|damaged|rip (?:and )?ship|portfolio|binder|album|toploader|playmat|komplet|pakiet)\b/u
      end)

  # Patterned and stamped printings, including the stamped promos of Play!
  # Pokémon prize packs ("PPS7"), Pokémon Day, holiday calendars
  # ("Snowflake"), store events ("GameStop", "Thank you"), tournament
  # placements ("TOP 32"), the decks' and blisters' cracked ice foil,
  # promos in another foil than the set's card ("Alternate Holo Promo"), the
  # non-holo copies only theme decks hold, Pokémon GO's peelable Ditto and the
  # Battle Academy cards, which print their deck's symbol.
  defp special_regex,
    do:
      CompiledRegex.get(fn ->
        ~r/\b((poke|master|quick|dusk|friend|love)\s*ball(pattern)?|ball pattern|energy\s*(symbol|pattern)|stamped|stamp|cosmos?|tinsel|cosmic holo|galaxy holo|galactic holo|holo energy pattern|rocket reverse|prize pack|pps\s*\d+|pokemon day|snowflake|gamestop|cracked ice|theme deck exclusive|(\w+) deck \g{-1} symbol|alt(ernate)? holo|thank you|peelable|top\s*(4|8|16|32|64|128))\b/
      end)

  # Celebrations' Classic Collection is 25 reprints of older cards, and shops
  # write one as "Name (CEL <original code> <original number>)": the code and
  # number after CEL are the source print's, which the reprint keeps. TCGdex
  # numbers the reprints CC001-CC025, and the source set alone does not say
  # which reprint a title means, so this table maps every reprint to the set and
  # number it was originally printed as. Verified card by card against TCGdex's
  # cel25cc-CC001..CC025: the reprint and its source carry the same card name
  # and the same illustrator, which is what tells the right source apart.
  @classic_collection_sources %{
    "CC001" => {"base1", "2"},
    "CC002" => {"base1", "4"},
    "CC003" => {"base1", "15"},
    "CC004" => {"base1", "73"},
    "CC005" => {"base5", "8"},
    "CC006" => {"base5", "15"},
    "CC007" => {"gym2", "15"},
    "CC008" => {"basep", "24"},
    "CC009" => {"neo1", "20"},
    "CC010" => {"neo3", "66"},
    "CC011" => {"ex4", "9"},
    "CC012" => {"ex7", "86"},
    "CC013" => {"ex12", "88"},
    "CC014" => {"ex15", "93"},
    "CC015" => {"pop5", "17"},
    "CC016" => {"dp4", "15"},
    "CC017" => {"pl2", "109"},
    "CC018" => {"pl3", "145"},
    "CC019" => {"hgss1", "107"},
    "CC020" => {"bw1", "113"},
    "CC021" => {"bw1", "114"},
    "CC022" => {"bw4", "54"},
    "CC023" => {"xy1", "97"},
    "CC024" => {"xy6", "76"},
    "CC025" => {"sm2", "60"}
  }

  # The source sets as the feeds write them. TCGdex abbreviates several older
  # sets differently from the shops ("N1" for what they call "NG", "G2" for
  # "GC"), and abbreviates both Team Rocket and Team Rocket Returns "TR", so a
  # code can stand for more than one set and the number tells them apart.
  @classic_source_codes %{
    "BS" => ["base1"],
    "BP" => ["basep"],
    "TR" => ["base5", "ex7"],
    "G2" => ["gym2"],
    "GC" => ["gym2"],
    "N1" => ["neo1"],
    "NG" => ["neo1"],
    "N3" => ["neo3"],
    "NR" => ["neo3"],
    "MA" => ["ex4"],
    "TRR" => ["ex7"],
    "DF" => ["ex15"],
    "LM" => ["ex12"],
    "GE" => ["dp4"],
    "RR" => ["pl2"],
    "SV" => ["pl3"],
    "HS" => ["hgss1"],
    "BLW" => ["bw1"],
    "NXD" => ["bw4"],
    "ROS" => ["xy6"],
    "XY" => ["xy1"],
    "GRI" => ["sm2"],
    "P5" => ["pop5"],
    "POP5" => ["pop5"]
  }

  # 30th Classic Collection reprints print their original number (Charizard
  # 4/102), which shops quote; TCGdex numbers them 001–030 in order of it.
  # Three cards print 106 and two print 11, so the name still has to agree.
  @classic_collection_printed %{
    "001" => "4",
    "002" => "5",
    "003" => "11",
    "004" => "11",
    "005" => "18",
    "006" => "19",
    "007" => "25",
    "008" => "33",
    "009" => "41",
    "010" => "43",
    "011" => "47",
    "012" => "50",
    "013" => "57",
    "014" => "58",
    "015" => "69",
    "016" => "85",
    "017" => "89",
    "018" => "94",
    "019" => "99",
    "020" => "100",
    "021" => "101",
    "022" => "106",
    "023" => "106",
    "024" => "106",
    "025" => "108",
    "026" => "114",
    "027" => "123",
    "028" => "138",
    "029" => "149",
    "030" => "203"
  }

  # Black Star Promo numbers carry the era prefix instead of a set code. "XY"
  # alone is also the XY base set's abbreviation, so a promo prefix names its
  # promo set explicitly, and only when no total is printed. "DP" is likewise
  # Diamond & Pearl's abbreviation.
  @promo_sets %{
    "svp" => "svp",
    "swsh" => "swshp",
    "sm" => "smp",
    "xy" => "xyp",
    "mep" => "mep",
    "dp" => "dpp",
    "bw" => "bwp",
    "hgss" => "hgssp"
  }
  @promo_prefixes @promo_sets |> Map.keys() |> Enum.join("|")

  # Cardmarket's codes of the promo sets TCGdex gives no abbreviation:
  # "(DPPR 53)", "(WP 32)", "(NP 012)".
  @promo_abbreviations %{"dpp" => "DPPR", "basep" => "WP", "np" => "NP"}

  # The sets whose cards shops number "SV064" without naming the set: the
  # Scarlet & Violet promos and the two Shiny Vaults.
  @sv_number_sets ~w(svp sma swsh4.5sv)

  # The sets with a Classic Collection, and those subsets themselves.
  @sets_with_reprints ~w(cel25 cel25cc 30th 30th-c)

  # The basic energies of the Scarlet & Violet and Mega Evolution packs, which
  # are numbered in sets of their own.
  @energy_sets ~w(sve mee)

  # The letters the cards' texts are quoted with: [W] is Water.
  @energy_letters %{
    "grass" => "g",
    "fire" => "r",
    "water" => "w",
    "lightning" => "l",
    "psychic" => "p",
    "fighting" => "f",
    "darkness" => "d",
    "metal" => "m"
  }
  @energy_types @energy_letters |> Map.keys() |> Enum.join("|")

  # What shops call a set whose TCGdex name differs, or whose label holds
  # another set's name too: Arceus is the last set of the Platinum series.
  @shop_set_names %{
    "mcdonald s collection 25th anniversary" => "mcdonald s collection 2021",
    "scarlet and violet energies" => "scarlet and violet energy",
    "platinum arceus" => "arceus"
  }

  # Words of a print or a condition a letter or two away from a card's name:
  # Norman, Cosmog, Sealeo, Goldeen, Avery.
  @print_words ~w(normal cosmo cosmos sealed golden very)

  # English promo set labels. A bare "SvP Promo" is left out: it also labels
  # Japanese "053/SV-P" numbering.
  defp promo_labels,
    do:
      CompiledRegex.get(fn ->
        [
          {"svp", ~r/\b(?:scarlet (?:and )?violet(?: black star)?|svp? black star) promos?\b/},
          {"swshp", ~r/\b(?:sword (?:and )?shield(?: black star)?|swsh black star) promos?\b/},
          {"smp", ~r/\b(?:sun (?:and )?moon(?: black star)?|sm black star) promos?\b/},
          {"xyp", ~r/\bxy(?: black star)? promos?\b/},
          {"mep", ~r/\b(?:mega evolution|mep)(?: black star)? promos?\b/},
          {"basep", ~r/\b(?:wizards|wotc)(?: black star)? promos?\b/},
          {"np", ~r/\bnintendo(?: black star)? promos?\b/}
        ]
      end)

  @doc "Build once per batch from English synced sets with their loaded cards."
  def index(sets) do
    sets = Enum.filter(sets, &(&1.language == "en" and is_list(&1.cards) and &1.cards != []))
    names = for set <- sets, card <- set.cards, into: MapSet.new(), do: identity_name(card.name)

    %{
      sets: Enum.map(sets, &set_index/1),
      names: names,
      name_extensions: name_extensions(names),
      cards_by_number: sets |> Enum.flat_map(& &1.cards) |> Enum.group_by(&number(&1.number)),
      set_words:
        sets
        |> Enum.map(&Matcher.normalize(&1.name))
        |> Enum.filter(&String.contains?(&1, " "))
        |> Enum.flat_map(&String.split/1)
        |> MapSet.new(),
      cards: Map.new(for set <- sets, card <- set.cards, do: {card.id, card})
    }
  end

  defp set_index(set) do
    abbreviation = set.abbreviation || Map.get(@promo_abbreviations, set.tcgdex_id)

    %{
      id: set.tcgdex_id,
      name: set.name,
      normalized: compact(set.name || ""),
      title_pattern:
        Regex.compile!(
          "(?:^| )" <>
            Regex.escape(Matcher.normalize(set.name || "")) <>
            "(?= |$)(?! (?:s|promo|promos|black star)(?: |$))"
        ),
      base_abbreviation:
        abbreviation && abbreviation |> String.downcase() |> String.split(":") |> hd(),
      abbreviation: abbreviation && String.downcase(abbreviation),
      total: set.official_card_count,
      cards: Enum.group_by(set.cards, &set_number(set.tcgdex_id, &1.number))
    }
  end

  # A Classic Collection card is found by the number it prints, the original
  # card's. One TCGdex adds later stays unreachable (nil) until that number is
  # known, rather than answering to TCGdex's.
  defp set_number("30th-c", tcgdex_number),
    do: Map.get(@classic_collection_printed, tcgdex_number)

  defp set_number("cel25cc", tcgdex_number) do
    case @classic_collection_sources do
      %{^tcgdex_number => {_source_set, printed}} -> number(printed)
      _ -> nil
    end
  end

  # TCGdex numbers most promos with their prefix ("SWSH001", "DP45"); the
  # offer's promo prefix already chose the set, so look its cards up by the
  # digits alone.
  defp set_number(set_id, value) do
    if set_id in Map.values(@promo_sets),
      do: String.replace(number(value), CompiledRegex.get(fn -> ~r/^[a-z]+(?=\d)/ end), ""),
      else: number(value)
  end

  @doc "Identity result; explain/2 includes the evidence and rejected candidates."
  def match(offer, index), do: offer |> explain(index) |> Map.fetch!(:result)

  def explain(offer, index),
    do:
      offer
      |> parse()
      |> with_joined_code(offer, index)
      |> explain_parsed(index)
      |> without_other_product(offer, index)

  # A reader that knows which Cardmarket product a shop's card is puts that
  # product's id in the offer's own ("cardmarket851056-…"). It tells apart two
  # versions of a promo under one number, which the title does not. A stamped
  # print is rightly another product than the card it is a print of.
  defp without_other_product(
         %{result: {:matched, id, variant}} = parsed,
         %{shop_product_id: "cardmarket" <> rest},
         index
       )
       when variant != :special do
    known = index.cards[id].cardmarket_id

    case Integer.parse(rest) do
      {product, "-" <> _hash} when product != known and not is_nil(known) ->
        %{parsed | result: {:unmatched, :other_cardmarket_product}}

      _ ->
        parsed
    end
  end

  defp without_other_product(parsed, _offer, _index), do: parsed

  # "(PRE106)" is read as "(PRE 106)" when PRE is a set's code and the title holds
  # no other number, which could be the card's ("Eevee 107 (PRE106)").
  defp with_joined_code(%{code: nil, total: nil} = parsed, offer, index) do
    with [joined, code, number] <-
           Regex.run(CompiledRegex.get(fn -> ~r/\(([A-Z]{3})(\d{1,3})\)/ end), offer.title),
         false <- offer.title |> String.replace(joined, "") |> String.match?(~r/\d/),
         true <- Enum.any?(index.sets, &(&1.base_abbreviation == String.downcase(code))) do
      parse(%{offer | title: String.replace(offer.title, joined, "(#{code} #{number})")})
    else
      _ -> parsed
    end
  end

  defp with_joined_code(parsed, _offer, _index), do: parsed

  defp explain_parsed(%{celebrations_classic: source} = parsed, index) when is_tuple(source),
    do: explain_celebrations_classic(parsed, index)

  defp explain_parsed(parsed, index), do: explain_catalogue(parsed, index)

  # A Celebrations Classic Collection reprint keeps its source print's set code
  # and number, which is what the title carries, and its own CC number is not
  # written anywhere. Only the table places it, and only the reprint of that
  # exact source print may match; the original set's card never may.
  defp explain_celebrations_classic(parsed, index) do
    {code, source_number} = parsed.celebrations_classic
    cc = classic_source(code, source_number)
    sets = Enum.filter(index.sets, &(&1.id == "cel25cc"))

    parsed =
      Map.put(
        parsed,
        :identity_title,
        Regex.replace(
          CompiledRegex.get(fn ->
            ~r/\bCEL\s+[A-Z][A-Z0-9]{0,4}\s+\d{1,3}(?:\s*\/\s*\d+)?\b/
          end),
          parsed.title,
          " "
        )
      )

    cards =
      case cc && Enum.find(sets, &(&1.id == "cel25cc")) do
        nil ->
          []

        set ->
          for card <- Map.get(set.cards, number(source_number), []),
              card.number == cc,
              do: card_candidate(set, card, :classic_source, parsed, index.name_extensions)
      end

    result = result(parsed, sets, cards)

    Map.merge(parsed, %{
      set_conflict: false,
      set_evidence: Enum.map(sets, &Map.take(&1, [:id, :name])),
      sets: Enum.map(sets, fn set -> %{id: set.id, name: set.name, why: :classic_source} end),
      candidates: Enum.map(cards, &Map.drop(&1, [:card])),
      result: result
    })
  end

  # The reprint of that source print, or nil when the table has none.
  defp classic_source(code, source_number) do
    set_ids = Map.get(@classic_source_codes, code, [])
    source_number = number(source_number)

    Enum.find_value(@classic_collection_sources, fn {cc, {id, printed}} ->
      if id in set_ids and number(printed) == source_number, do: cc
    end)
  end

  defp explain_catalogue(parsed, index) do
    set_title = set_title(parsed, index)

    set_parse = %{
      parsed
      | normalized_title: set_title,
        compact_title: String.replace(set_title, " ", "")
    }

    promo_labels = promo_label_sets(parsed, index.sets)
    # Only the title's own text can name the card's set; a code or name found in
    # the shop's category is category evidence, never the title's identity.
    named = title_named_sets(set_parse, index.sets)
    category = category_evidence(parsed, index.sets)
    sets = candidates(set_parse, index.sets, promo_labels, category)
    evidence = Enum.uniq_by(named ++ category ++ promo_labels, & &1.id)

    identity =
      Enum.reduce(named, identity_title(parsed), fn set, text ->
        Regex.replace(
          Regex.compile!(
            "(?:^| )" <>
              Regex.escape(Matcher.normalize(set.name)) <>
              "(?= [0-9]|$| (?:poor|good|nm|reverse|holo|ex|gd|lp)(?: |$))"
          ),
          text,
          " "
        )
      end)

    parsed = Map.put(parsed, :identity_title, identity)
    {sets, cards} = card_by_total(sets, parsed, index)
    cards = cards |> with_short_energy(parsed) |> with_misspelt(parsed, index)
    agreed = Enum.filter(cards, & &1.name_agrees)

    # The title's own code, set name or promo label may name the card outright.
    # A set taken only from the shop's category cannot then veto that card, but
    # it still does when it could be the same card: the same name at the same
    # number. Otherwise the category is only where the shop filed the offer.
    title_decided =
      Enum.any?(agreed, fn card ->
        title_set?(card.why) and
          title_labels_agree?(named ++ promo_labels, card, parsed, index) and
          no_rival?(category, card, parsed, index)
      end)

    conflict =
      Enum.any?(agreed, &unpriced_foil?(&1, parsed)) or
        (not title_decided and sets_conflict?(sets, agreed, named ++ promo_labels, category))

    parsed = parsed |> Map.put(:set_conflict, conflict) |> with_card_print(agreed, index)
    result = result(parsed, sets, cards)

    Map.merge(parsed, %{
      set_evidence: Enum.map(evidence, &Map.take(&1, [:id, :name])),
      sets: Enum.map(sets, fn {set, why} -> %{id: set.id, name: set.name, why: why} end),
      candidates: Enum.map(cards, &Map.drop(&1, [:card])),
      result: result
    })
  end

  # Check every independent label against the final identity, not the union
  # of candidates: two contradictory labels cannot validate each other.
  defp sets_conflict?(sets, agreed, labels, category) do
    possible_sets =
      if agreed == [],
        do: Enum.map(sets, fn {set, _} -> set.id end),
        else: Enum.map(agreed, & &1.set)

    possible_sets != [] and
      not Enum.any?(possible_sets, fn id ->
        Enum.all?(labels, &related_set?(id, &1.id)) and category_agrees?(id, category)
      end)
  end

  # Once one card is found, the words left without its name and code tell its
  # print, and whether the title sells a single card at all.
  defp with_card_print(parsed, [card], index) do
    name = Map.get(card, :misspelt, card.name)

    residual =
      parsed
      |> title_without_code(card, index)
      |> print_words(name)
      |> without_promo_foil(card.set)

    Map.merge(parsed, %{
      not_a_card: Regex.match?(not_card_regex(), without_deck_symbol(residual, parsed, name)),
      variant: card_variant(parsed, residual, card.set)
    })
  end

  defp with_card_print(parsed, _agreed, _index), do: parsed

  # "Great Ball - 164/202 - Pikachu Deck (Pikachu Symbol 29)" is a card of a
  # Battle Academy deck, not the deck. Neither the symbol's number nor its
  # Pokémon is the card's: the title has to give both beside it.
  defp without_deck_symbol(words, %{number_evidence: %{code: nil, fraction: nil}}, _name),
    do: words

  defp without_deck_symbol(words, parsed, name) do
    symbol = CompiledRegex.get(fn -> ~r/\b(\w+) deck \1 symbol\b/ end)
    title = Regex.replace(symbol, parsed.normalized_title, " ")

    if contains_name?(normalize_identity(title), identity_name(name)),
      do: Regex.replace(symbol, words, " "),
      else: words
  end

  defp card_variant(parsed, residual, set) do
    if set_promo?(residual, set),
      do: :special,
      else: variant_without_name(parsed, residual)
  end

  # The title without the code and number that found the card: "(LOT 158)" is
  # Lost Thunder's, not a lot of cards. Out of brackets it is a lot ("LOT 4
  # szt."), and "TOP 32" is no set's code but a print.
  defp title_without_code(parsed, card, index) do
    codes = parsed |> coded_sets(index) |> Enum.map(& &1.id)

    if card.set in codes and (parsed.code != "lot" or bracketed_lot?(parsed.title)),
      do: identity_title(parsed),
      else: parsed.normalized_title
  end

  defp bracketed_lot?(title),
    do: Regex.match?(CompiledRegex.get(fn -> ~r/[(\[]\s*LOT\s+\d+\s*[)\]]/i end), title)

  defp coded_sets(parsed, index),
    do:
      Enum.uniq(
        promo_code_sets(parsed, index.sets) ++ Enum.filter(index.sets, &code_matches?(&1, parsed))
      )

  defp identity_title(%{code: nil} = parsed), do: parsed.normalized_title

  defp identity_title(parsed) do
    code_number = parsed.number_evidence.code |> String.downcase() |> Regex.escape()
    pattern = Regex.compile!("\\b" <> Regex.escape(parsed.code) <> "\\s*" <> code_number <> "\\b")
    Regex.replace(pattern, parsed.normalized_title, " ")
  end

  defp set_title(parsed, index) do
    coded = coded_sets(parsed, index)

    cards =
      if coded == [],
        do:
          Enum.filter(
            Map.get(index.cards_by_number, parsed.number, []),
            &(not MapSet.member?(index.set_words, Matcher.normalize(&1.name)))
          ),
        else: Enum.flat_map(coded, &Map.get(&1.cards, parsed.number, []))

    title =
      Enum.reduce(cards, tcgdex_set_names(parsed.normalized_title), fn card, text ->
        String.replace(" " <> text <> " ", " " <> Matcher.normalize(card.name) <> " ", " ")
      end)

    # These phrases describe a printing/era rather than independent set labels.
    title
    |> without_delta_species(parsed, index)
    |> String.replace("team rocket reverse", " ")
    |> without_base_set_description()
    |> era_151_label()
    |> classic_collection_label()
  end

  defp tcgdex_set_names(text),
    do: String.replace(text, Map.keys(@shop_set_names), &Map.fetch!(@shop_set_names, &1))

  # The card's own mark, also written out: "Nidoqueen (Delta Species) 7/101 - EX
  # Dragon Frontiers". In brackets it is that mark only beside another set of
  # the printed size; "Jolteon 7/113 (Delta Species)" names the set.
  defp without_delta_species(title, parsed, index) do
    without = String.replace(title, "delta species", " ")

    if String.contains?(parsed.title, ["δ", "Δ"]) or
         (Regex.match?(CompiledRegex.get(fn -> ~r/\(delta species\)/i end), parsed.title) and
            names_sized_set?(without, parsed.total, index.sets)),
       do: without,
       else: title
  end

  defp names_sized_set?(title, total, sets) do
    %{normalized_title: title, compact_title: String.replace(title, " ", ""), title: title}
    |> title_named_sets(sets)
    |> Enum.any?(&total?(&1, total))
  end

  defp without_base_set_description(text) do
    Regex.replace(
      CompiledRegex.get(fn ->
        ~r/\b(sword and shield|scarlet and violet|sun and moon) base set\b/
      end),
      text,
      "\\1"
    )
  end

  # "Scarlet & Violet 151" names the 151 set, not the Scarlet & Violet base
  # set whose name it starts with.
  defp era_151_label(text),
    do:
      Regex.replace(
        CompiledRegex.get(fn -> ~r/\b(?:scarlet and violet|sv)\s*(?=151\b)/ end),
        text,
        ""
      )

  # Shops name the subset "30th Celebration: Classic Collection", TCGdex
  # "30th Classic Collection"; otherwise the parent set's name would win.
  defp classic_collection_label(text),
    do: String.replace(text, "30th celebration classic collection", "30th classic collection")

  # PokeStasch writes a Celebrations Classic Collection reprint as "Name (CEL
  # <original set code> <original number>)": the set code and the number after
  # CEL are the reprint's source, not its identity, and TCGdex numbers the
  # reprint series CC001-CC025, so only the name places it. "CEL 025" alone is
  # the Celebrations set proper and keeps the ordinary path.
  defp celebrations_classic?(title) do
    case Regex.run(
           CompiledRegex.get(fn ->
             ~r/\bCEL\s+([A-Z][A-Z0-9]{0,4})\s+(\d{1,3})(?:\s*\/\s*\d+)?\b/
           end),
           title
         ) do
      [_, code, number] -> {code, number}
      nil -> nil
    end
  end

  @doc """
  The words of a title that describe the print: normalized, without the card's
  own name, so that a card called "Quick Ball" does not read as the Quick Ball
  pattern. Only the first mention is the name: "Quick Ball (Quick Ball holo)"
  is that card in that pattern.
  """
  @spec print_words(String.t(), String.t()) :: String.t()
  def print_words(title, card_name),
    do:
      title
      |> Matcher.normalize()
      |> String.replace(Matcher.normalize(card_name), " ", global: false)

  @doc "Whether `print_words/2` name a patterned or stamped print."
  @spec marked_print?(String.t()) :: boolean()
  def marked_print?(words), do: marked_print?(words, words)

  @doc """
  Whether `print_words/2` name a print that carries a stamp: they say so, or
  they name a release whose cards all have one (the Pokémon Center's copies, Play!
  Pokémon prize packs, Pokémon Day, and the events of `event_stamp?/1`).
  """
  @spec stamped?(String.t()) :: boolean()
  def stamped?(words),
    do:
      event_stamp?(words) or
        Regex.match?(
          CompiledRegex.get(fn ->
            ~r/\b(stamp(ed)?|pokemon center|prize pack|pps\s*\d+|pokemon day)\b/
          end),
          words
        )

  @doc ~S'Whether a title says its copy is of the first edition: "(1st Edition)", "1st. Edition".'
  @spec first_edition?(String.t()) :: boolean()
  def first_edition?(title),
    do:
      Regex.match?(
        CompiledRegex.get(fn -> ~r/\b(1st|first) ed(ition)?\b/ end),
        Matcher.normalize(title)
      )

  @doc """
  The words of a title that can tell two listings of one shop apart, whatever
  their order: "Karta Pokemon 146/193 Grafaiai [Paldea Evolved]" is "146/193
  Grafaiai | Paldea Evolved".
  """
  @spec listing_words(String.t()) :: MapSet.t(String.t())
  def listing_words(title),
    do:
      title
      |> Matcher.normalize()
      |> String.split()
      |> MapSet.new(&number/1)
      |> MapSet.difference(MapSet.new(~w(karta pokemon)))

  @doc """
  Whether a title calls the print a holo one ("holofoil", "holographic", "foil"),
  not a non-holo one. "Holon" is a place in the card's or the set's name.
  """
  @spec says_holo?(String.t()) :: boolean()
  def says_holo?(title),
    do:
      not says_non_holo?(title) and
        Regex.match?(
          CompiledRegex.get(fn -> ~r/\b(holo(?!ns?\b)\w*|foil)\b/ end),
          Matcher.normalize(title)
        )

  @doc ~S|Whether a title calls the print a non-holo one ("non-holo", "NonHolofoil", "no-holo").|
  @spec says_non_holo?(String.t()) :: boolean()
  def says_non_holo?(title),
    do:
      Regex.match?(
        CompiledRegex.get(fn -> ~r/\bnon? ?(holo(?!ns?\b)\w*|foil)\b/ end),
        Matcher.normalize(title)
      )

  @doc """
  What a title states of a print beyond the card it is of: its foil, a wrapper,
  a stamp or a pattern. Two listings with the same answer differ in a shop's
  own words alone.
  """
  @spec print_differences(String.t()) :: {boolean(), [String.t()]}
  def print_differences(title) do
    title = Matcher.normalize(title)

    words =
      Regex.scan(
        CompiledRegex.get(fn ->
          ~r/\b(non? ?holo\w*|holo\w*|foil|normal|rever\w*|promo|sealed|nm\d+)\b/
        end),
        title,
        capture: :first
      )

    {marked_print?(title), words |> List.flatten() |> Enum.uniq() |> Enum.sort()}
  end

  @doc """
  Whether a normalized title calls the copy sealed: a promo still in its
  wrapper, which sells at a price of its own beside the loose card's.
  """
  @spec sealed?(String.t()) :: boolean()
  def sealed?(title), do: Regex.match?(CompiledRegex.get(fn -> ~r/\bsealed\b/ end), title)

  @doc "Parsed offer attributes, independent of the catalogue."
  def parse(offer) do
    title = offer.title
    category = Map.get(offer, :category) || ""
    text = Matcher.normalize(title <> " " <> category)
    normalized_title = Matcher.normalize(title)
    # A slab grade is not a collector number, even when it happens to name
    # an existing card in the set (e.g. Alakazam PSA 1, Base Set).
    # Nor is a Pokémon's level ("Chimchar Lv.8 DP02", "Arceus LV.X").
    identity_title =
      grading_regex() |> Regex.replace(title, " ") |> without_level()

    # An alternate print has a letter behind its number, and is a card of its
    # own: "Trainers' Mail 92a/108" is not number 92.
    fraction =
      Regex.run(
        CompiledRegex.get(fn -> ~r/\b([a-z]{0,5}\d{1,4}[ab]?)\s*\/\s*([a-z]{0,5}\d{1,4})\b/i end),
        identity_title
      )

    fraction = if promo_number?(fraction), do: nil, else: fraction
    {code, code_number} = code_number(identity_title, fraction)
    fraction = if pikachu_place?(code, code_number, fraction), do: nil, else: fraction
    {num, total} = printed_number(fraction, code_number, identity_title)

    %{
      language: language(title, category),
      condition: condition(title),
      grading: grading(title),
      print_prefix: print_prefix?(title),
      variant: variant(title, category, text, print_prefix?(title)),
      code: code,
      number_evidence: %{code: code_number, fraction: fraction && Enum.at(fraction, 1)},
      number_conflict:
        not is_nil(code_number) and not is_nil(fraction) and
          number(code_number) != number(Enum.at(fraction, 1)),
      # Several promo numbers are several cards ("MEP023 & MEP024"), not one.
      number: if(num && not several_promos?(identity_title), do: number(num)),
      celebrations_classic: celebrations_classic?(identity_title),
      total: total,
      title: title,
      category: category,
      normalized_title: normalized_title,
      text: text,
      compact_text: String.replace(text, " ", ""),
      compact_title: String.replace(normalized_title, " ", ""),
      category_tokens: MapSet.new(String.split(Matcher.normalize(category))),
      category_segments:
        MapSet.new(Enum.map(String.split(category, ">"), &String.downcase(String.trim(&1)))),
      not_a_card:
        Regex.match?(not_card_regex(), title |> without_lot_code() |> Matcher.normalize())
    }
  end

  # "Fairy Charm (LOT 174)" is a card of Lost Thunder, found or not.
  defp without_lot_code(title),
    do: Regex.replace(CompiledRegex.get(fn -> ~r/[(\[]LOT\s+\d{1,3}[)\]]/ end), title, " ")

  defp without_level(title),
    do:
      Regex.replace(
        CompiledRegex.get(fn -> ~r/\bLv\.?\s*(?:\d{1,3}|X)\b/i end),
        title,
        " "
      )

  defp language(title, category) do
    # Short language codes are evidence only as labels or terminal markers.
    languages =
      Enum.flat_map([title, category], fn value ->
        explicit =
          Regex.scan(
            CompiledRegex.get(fn ->
              ~r/(?:\[|\(|(?:language|jezyk|wersja)\s*:?\s*)(PL|DE|FR|IT|ES|PT|NL|EN)(?:\]|\)|\b)|\b(PL|DE|FR|IT|ES|PT|EN)\s*$/i
            end),
            value
          )
          |> Enum.map(fn captures ->
            captures |> tl() |> Enum.find(&(&1 != "")) |> String.downcase()
          end)

        normalized = Matcher.normalize(value)

        marked =
          languages()
          |> Enum.filter(fn {_lang, regex} -> Regex.match?(regex, normalized) end)
          |> Enum.map(fn {lang, _regex} -> lang end)

        explicit ++ marked
      end)

    Enum.find(languages, &(&1 != "en")) || Enum.find(languages, &(&1 == "en"))
  end

  # A copy called poor or damaged anywhere in its title is one ("- Poor/Played").
  defp condition(title) do
    if Regex.match?(poor_regex(), Matcher.normalize(title)),
      do: :poor,
      else: labelled_condition(title)
  end

  defp poor_regex,
    do: CompiledRegex.get(fn -> ~r/\b(poor|damaged|poskozen\w*|uszkodzon\w*)\b/ end)

  defp labelled_condition(title) do
    title =
      title
      |> then(&Regex.replace(grading_regex(), &1, ""))
      |> then(
        &Regex.replace(
          CompiledRegex.get(fn ->
            ~r/[\[(](?:PL|JP|JAP|CN|KOR|DE|FR|IT|ES|PT|NL|EN)[\])]|\b(?:PL|JP|JAP|CN|KOR|DE|FR|IT|ES|PT|EN)\s*$/i
          end),
          &1,
          ""
        )
      )
      |> String.replace(CompiledRegex.get(fn -> ~r/[\s\x{2013}\x{2014}-]+$/u end), "")
      |> String.trim()

    # A condition must be explicitly labelled or form a separated suffix, after
    # a hyphen or a dash. "NM7" and "NM8-7" are near mint with its grade.
    case Regex.run(
           CompiledRegex.get(fn ->
             ~r/(?:\b(?:stan|stav|condition)\s*:?\s*|\s+[-\x{2013}\x{2014}]\s+|[\[(])((?:NM(?:\d(?:-\d)?)?|Near Mint|LP|Light(?:ly)? Played|EX|Excellent|Exc|GD|Good|HP|Heavily Played|Played|PO|Poor|Damaged|Mint)(?:\s*\/\s*(?:EX|NM|GD))?)(?:[\])]|\s*$)/iu
           end),
           title
         ) do
      [_, value] ->
        if value == "EX", do: :excellent, else: named_condition(Matcher.normalize(value))

      nil ->
        nil
    end
  end

  defp named_condition(normalized) do
    Enum.find_value(conditions(), fn {condition, regex} ->
      if Regex.match?(regex, normalized), do: condition
    end)
  end

  defp grading(title) do
    case Regex.run(grading_regex(), title) do
      [_, company, grade | _] when company != "" -> format_grade(company, grade)
      [_, "", "", company, grade | _] when company != "" -> format_grade(company, grade)
      _ -> nil
    end
  end

  defp format_grade(company, grade),
    do: String.upcase(company) <> " " <> String.replace(grade, ",", ".")

  defp variant_without_name(parsed, residual) do
    # Only the remaining print description may identify Energy/Rocket reverse;
    # "Luminous Energy Reverse Holo" must retain its ordinary reverse finish.
    # "[reverse: ball]" and "[reverse: energy]" name a pattern the same way,
    # and so does "Charmander energy rev holo".
    if Regex.match?(
         CompiledRegex.get(fn ->
           ~r/\b(energy rev(?:erse)?|reverse (?:ball|energy)|team rocket s reverse)\b/
         end),
         residual
       ),
       do: :special,
       else:
         variant(
           residual,
           parsed.category,
           Matcher.normalize(residual <> " " <> parsed.category),
           parsed.print_prefix
         )
  end

  # "xWHT 081": the shop's own marker of a pattern print, next to the plain
  # print of the same set and number, which may also stand first ("008
  # Whimsicott – xPRE"). It is a lower-case x directly before an upper-case set
  # code; "XYP 12" and "Xatu 25/75" are a code and a name.
  defp print_prefix?(title),
    do: Regex.match?(CompiledRegex.get(fn -> ~r/\bx[A-Z]{2,5}\b/ end), title)

  defp named_reverse?(title),
    do:
      Regex.match?(
        CompiledRegex.get(fn ->
          ~r/(?:\(|-\s*)energy reverse(?:\)|\s*-|$)|\[reverse:\s*(?:ball|energy)\]/i
        end),
        title
      )

  defp variant(title, category, text, print_prefix) do
    normalized = Matcher.normalize(title)

    cond do
      print_prefix or special_print?(title, text, normalized) ->
        :special

      reverse?(normalized) ->
        :reverse

      Regex.match?(CompiledRegex.get(fn -> ~r/\b(holo|normal|non holo|zwykla)\b/ end), normalized) ->
        :normal

      # A shelf of reverse holos and other prints names neither: "Holo /
      # Reverse", "C,U i Reverse Holo".
      Regex.match?(
        CompiledRegex.get(fn -> ~r/holo\s*\/\s*reverse|\bi\s+reverse/i end),
        category
      ) ->
        :normal

      reverse?(Matcher.normalize(category)) ->
        :reverse

      true ->
        :normal
    end
  end

  defp special_print?(title, text, normalized),
    do: named_reverse?(title) or marked_print?(text, normalized) or sealed?(normalized)

  # A shop, a region, an event or the metal a card is made of names a print in
  # the title; in a category it is a shelf.
  defp marked_print?(text, title),
    do:
      Regex.match?(special_regex(), text) or event_stamp?(title) or
        Regex.match?(
          CompiledRegex.get(fn ->
            ~r/\b(eb games|pokemon center|southeast asia|metal (card|promo)|metal$)\b/
          end),
          title
        )

  # The stamped reprints of Trick or Trade packs (shops also say "Halloween"),
  # of the holiday calendars and of the Pokémon League.
  defp event_stamp?(words),
    do:
      Regex.match?(
        CompiledRegex.get(fn ->
          ~r/\b(halloween|trick or trade|holiday calendar|pokemon league)\b/
        end),
        words
      )

  # A set's card sold as a "Holo Promo" or a "Promo" is a print in another foil
  # than the set's own, or a stamped one, from a collection, a blister or an
  # event; a Black Star Promo is just that.
  defp set_promo?(words, set),
    do:
      not promo_set?(set) and
        (Regex.match?(CompiledRegex.get(fn -> ~r/\bholo promo/ end), words) or
           (not given_away_set?(set) and
              Regex.match?(CompiledRegex.get(fn -> ~r/\bpromos?\b/ end), words)))

  # Shops call every card of these sets a promo: McDonald's collections, whose
  # ids start with their year, POP Series and the like, and 30th Celebration's
  # run of Pikachu.
  defp given_away_set?(set),
    do:
      Regex.match?(
        CompiledRegex.get(fn -> ~r/\A(?:20\d\d|pop\d|(?:30th|bog|fut2020|miscp|wp)\z)/ end),
        set
      )

  # A Black Star Promo comes in one foil, which some shops name and others do
  # not: "Yanma (SVP 185) - Promo - Cosmos Holo" is the promo "SVP 185 Yanma".
  defp without_promo_foil(words, set),
    do:
      if(promo_set?(set),
        do:
          Regex.replace(CompiledRegex.get(fn -> ~r/\b(cosmos?|cosmic|tinsel)\b/ end), words, " "),
        else: words
      )

  defp promo_set?(set),
    do: set in Map.values(@promo_sets) or is_map_key(@promo_abbreviations, set)

  defp reverse?(text),
    do:
      Regex.match?(
        # Also "Reverseholo", "Revers Holo" and "reverese holo".
        CompiledRegex.get(fn -> ~r/\b(reverse|rever[se]{1,3} ?holo|rev holo|rh)\b/ end),
        text
      )

  # A Classic Collection reprint is labelled "30C BS 4": the subset's code, the
  # original set's and the original number, which the reprint still prints.
  defp code_number(title, fraction) do
    case Regex.run(CompiledRegex.get(fn -> ~r/\b30C\s+[A-Z]{2,4}\s+(\d{1,3})\b/ end), title) do
      [_, number] -> {"30c", number}
      nil -> set_code_number(title, fraction)
    end
  end

  # Promo cards print no total, so next to a printed fraction a compact
  # "SWSH06" is the set's label ("SWSH06: Chilling Reign"), not a promo number.
  # A card's mechanic is not a set code ("Armarouge EX 125 SVP"). A subset's
  # full abbreviation reads as its parent's: "SHF:SV SV045" is "SHF SV045".
  defp set_code_number(title, fraction) do
    case Regex.run(
           CompiledRegex.get(fn ->
             ~r/\b(?!(?:EX|GX)\b)([Xx]?(?=[A-Z0-9]{0,4}[A-Z])[A-Z0-9]{2,5})(?::[A-Z]{2})?\s+((?:TG|GG|SV|SH)?\d{1,4}[ab]?)\b/
           end),
           title
         ) do
      [_, code, number] -> {code |> without_print_prefix() |> String.downcase(), number}
      nil when is_nil(fraction) -> dash_code_number(title) || compact_promo(title)
      nil -> {nil, nil}
    end
  end

  # A shop marks a pattern print of the same card by putting "x" in front of the
  # set code ("xWHT 081", "xPRE 009"): the set and the number stay the plain
  # card's, and the print itself is named in the title.
  defp without_print_prefix("x" <> <<first, _::binary>> = code) when first in ?A..?Z,
    do: binary_part(code, 1, byte_size(code) - 1)

  defp without_print_prefix(code), do: code

  # Some shops put the set code between dashes: "Absol - PFL - 063". Only a
  # three-character label is read this way, the modern set abbreviations; a
  # shorter token is usually a condition, a rarity or an old set code
  # ("- NM -", "- AR -"), and a longer one a grading label. A promo prefix
  # ("- SVP - 053") is left out on purpose: a bare promo code does not
  # identify a card, because Japanese promos share its numbering. The number
  # has to follow the code directly, and the set the code names still has to
  # be a synced one.
  defp dash_code_number(title) do
    case Regex.run(
           CompiledRegex.get(fn ->
             ~r/\b((?=[A-Z0-9]{0,2}[A-Z])[A-Z0-9]{3})\s+-\s+((?:TG|GG|SV)?\d{1,4}[ab]?)\b/
           end),
           title
         ) do
      [_, code, number] ->
        code = String.downcase(code)
        if Map.has_key?(@promo_sets, code), do: nil, else: {code, number}

      nil ->
        nil
    end
  end

  # Promo cards print no total, so one a shop adds ("BW86/101") says nothing.
  defp promo_number?([_, number, _total]),
    do:
      Regex.match?(
        CompiledRegex.get(fn -> ~r/^(?:#{@promo_prefixes})\d{1,3}a?$/i end),
        number
      )

  defp promo_number?(nil), do: false

  # "SVP-EN-144" is an English promo number too; "XY67a" an alternate print.
  # A following number makes it a set code instead ("sm9 013"), and so does a
  # single digit after DP, BW or HGSS, whose promos print two ("DP1", "DP01").
  defp compact_promo(title) do
    case Regex.run(
           CompiledRegex.get(fn ->
             ~r/\b(?!(?:DP|BW|HGSS)\d\b)(#{@promo_prefixes})(?:-EN-)?(\d{1,3}a?)\b(?!\s*\d)/i
           end),
           title
         ) do
      [_, code, num] -> {String.downcase(code), num}
      nil -> number_code(title)
    end
  end

  # Some shops write the number first: "Charizard ex 228 OBF". The code still
  # has to be a set's abbreviation and the name has to agree.
  defp number_code(title) do
    case Regex.run(
           CompiledRegex.get(fn ->
             ~r/\b((?:TG|GG|SV)?\d{1,4}[ab]?)\s+([A-Z][A-Z0-9]{1,4})\b(?!\s*\d)/
           end),
           title
         ) do
      [_, number, code] -> {String.downcase(code), number}
      nil -> {nil, nil}
    end
  end

  # 30th Celebration's Pikachu 023–052 are also counted 1/30–30/30 by their
  # place in that run: "Pikachu 30C 042 20/30" names one card twice.
  defp pikachu_place?("30c", code_number, [_, place, "30"]) do
    with {code_number, ""} <- Integer.parse(code_number),
         {place, ""} <- Integer.parse(place) do
      place in 1..30 and code_number == place + 22
    else
      _ -> false
    end
  end

  defp pikachu_place?(_code, _code_number, _fraction), do: false

  defp several_promos?(title) do
    # "DP 103/130" is a set's code and number, not a promo's.
    CompiledRegex.get(fn ->
      ~r/\b(?!(?:DP|BW|HGSS)\d\b)(?:#{@promo_prefixes})(?:(?:-EN-)?\d{1,3}a?\b|\s+\d{1,3}a?\b(?!\s*\/\s*\d))/i
    end)
    |> Regex.scan(title)
    |> Enum.uniq()
    |> length() > 1
  end

  defp printed_number([_, num, total], _code, _title), do: {num, number(total)}

  defp printed_number(nil, code_number, title) do
    num =
      code_number ||
        List.first(
          Regex.run(
            CompiledRegex.get(fn -> ~r/\b(?:TG|GG|SV|SH|SVP|SWSH|SM|XY)\d{1,3}\b/i end),
            title
          ) || []
        ) ||
        List.first(Regex.run(CompiledRegex.get(fn -> ~r/\b\d{1,3}[ab]?\b/ end), title) || [])

    case num && Regex.run(CompiledRegex.get(fn -> ~r/^(SVP|SWSH|SM|XY)(\d+)$/i end), num) do
      [_, _prefix, digits] -> {digits, nil}
      _ -> {num, nil}
    end
  end

  @doc "Ignore numeric zero padding while retaining gallery prefixes."
  def number(value) do
    value
    |> String.downcase()
    |> String.replace(CompiledRegex.get(fn -> ~r/\b0+(?=\d)/ end), "")
    |> String.replace(CompiledRegex.get(fn -> ~r/([a-z])0+(?=\d)/ end), "\\1")
  end

  defp candidates(parsed, sets, promo_labels, category) do
    promo = promo_code_sets(parsed, sets)
    coded = Enum.filter(sets, &code_matches?(&1, parsed))

    cond do
      # "XY 146" may still be the XY base set's card; the name decides.
      promo != [] or coded != [] ->
        Enum.map(promo, &{&1, :promo}) ++
          Enum.map(coded -- promo, &{&1, :abbreviation}) ++
          gallery_sets(parsed, coded, sets -- coded)

      is_nil(parsed.total) and Map.has_key?(@promo_sets, parsed.code) ->
        []

      true ->
        uncoded_candidates(parsed, sets, promo_labels, category)
    end
  end

  defp uncoded_candidates(parsed, sets, promo_labels, category) do
    named = title_named_sets(parsed, sets)
    gallery = gallery_sets(parsed, named, sets)

    cond do
      gallery != [] ->
        gallery

      named != [] ->
        named |> Enum.map(&{&1, :name}) |> most_specific_tagged()

      category != [] ->
        with_sv_number_sets(category_candidates(parsed, category, sets), parsed, sets)

      promo_labels != [] ->
        Enum.map(promo_labels, &{&1, :promo_label})

      true ->
        with_sv_number_sets(total_sets(parsed.total, sets), parsed, sets)
    end
  end

  # No two of these sets hold one name at one number, so the name decides, and
  # a card two of them held would stay ambiguous. Only three digits count:
  # "sv9 129" is a Japanese set's code and its card's number. Beside a total
  # ("SV112/SV122") the number is no promo's.
  defp with_sv_number_sets(tagged, parsed, sets) do
    if gallery_suffix(parsed.number) == "sv" and
         Regex.match?(CompiledRegex.get(fn -> ~r/\bSV\d{3}\b/ end), parsed.title) do
      ids = if parsed.total, do: @sv_number_sets -- ["svp"], else: @sv_number_sets
      numbered = for set <- sets, set.id in ids, do: {set, :sv_number}
      Enum.uniq_by(numbered ++ tagged, fn {set, _why} -> set.id end)
    else
      tagged
    end
  end

  # A gallery number belongs to the gallery of the category's set, which the
  # category names just as the title would; it stays category evidence.
  defp category_candidates(parsed, category, sets) do
    gallery = for {set, _why} <- gallery_sets(parsed, category, sets), do: {set, :category}
    Enum.map(category, &{&1, :category}) ++ gallery
  end

  defp total_sets(nil, _sets), do: []

  # Black Star Promos print no total.
  defp total_sets(total, sets) do
    sets
    |> Enum.filter(&total?(&1, total))
    |> Enum.reject(&(&1.id in Map.values(@promo_sets)))
    |> Enum.map(&{&1, :total})
  end

  defp total?(set, total), do: set.total != nil and number(to_string(set.total)) == total

  # When the category alone names a set and that set has no such card, the
  # printed total may still tell it with the number and the name: "Gengar ex
  # 104/162" filed under "EX". Two cards it fits leave the title as it was, and
  # so does a category with Classic Collection reprints, which print the number
  # and total of the original card: "Shining Magikarp 66/64" of Celebrations.
  defp card_by_total(sets, parsed, index) do
    cards = card_candidates(sets, parsed, index.name_extensions)

    by_category? =
      Enum.all?(sets, fn {set, why} ->
        why in [:category, :sv_number] and set.id not in @sets_with_reprints
      end)

    with true <- by_category? and not Enum.any?(cards, & &1.name_agrees),
         sized = total_sets(parsed.total, index.sets),
         found = card_candidates(sized, parsed, index.name_extensions),
         [_card] <- Enum.filter(found, & &1.name_agrees) do
      {sized, found}
    else
      _ -> {sets, cards}
    end
  end

  defp promo_code_sets(%{code: code, total: nil}, sets),
    do: Enum.filter(sets, &(&1.id == Map.get(@promo_sets, code)))

  defp promo_code_sets(_parsed, _sets), do: []

  # Shops also label set-numbered blister promos ("Iron Moth 028/182 - Scarlet &
  # Violet Promo"); only a lone number without a total is a Black Star Promo
  # number ("Eevee 101a/149" is not promo 149).
  defp promo_label_sets(%{total: nil} = parsed, sets) do
    ids = for {id, regex} <- promo_labels(), Regex.match?(regex, parsed.text), do: id

    if length(Regex.scan(CompiledRegex.get(fn -> ~r/\d+/ end), without_level(parsed.title))) == 1,
      do: Enum.filter(sets, &(&1.id in ids)),
      else: []
  end

  defp promo_label_sets(_parsed, _sets), do: []

  # "GG14 Comfey - Crown Zenith" counts inside the gallery of the set named in
  # the title, whose cards carry the same prefix, and not inside that set's own
  # numbering. Only a number that itself carries the gallery prefix can reach a
  # gallery set, so a plain number never does.
  defp gallery_sets(parsed, named, sets) do
    suffix = gallery_suffix(parsed.number)

    if suffix do
      for parent <- named,
          subset <- sets,
          subset.id == subset_id(parent.id, suffix),
          do: {subset, :gallery}
    else
      []
    end
  end

  defp gallery_suffix("gg" <> digits), do: if(digits_only?(digits), do: "gg")
  defp gallery_suffix("tg" <> digits), do: if(digits_only?(digits), do: "tg")
  defp gallery_suffix("sv" <> digits), do: if(digits_only?(digits), do: "sv")
  defp gallery_suffix(_number), do: nil

  # TCGdex names a subset after its parent, except Hidden Fates' Shiny Vault.
  defp subset_id("sm115", "sv"), do: "sma"
  defp subset_id(parent, suffix), do: parent <> suffix

  defp digits_only?(text), do: Regex.match?(CompiledRegex.get(fn -> ~r/^\d+$/ end), text)

  # A set the title names carries the title's authority; one taken from the
  # shop's category only describes where the shop filed the offer.
  defp title_set?(why),
    do: why in [:abbreviation, :promo, :promo_label, :sv_number, :name, :gallery, :total]

  defp title_named_sets(parsed, sets) do
    # Keep independent set evidence, even when a different set has a longer name.
    # A parent label inside a subset name is redundant, not a second identity.
    sets
    |> Enum.filter(&named_in_title?(&1, parsed))
    |> most_specific_sets()
  end

  # The category is evidence about where the shop filed the offer: a set name in
  # its path or a set code standing alone as a segment. It never supplies the
  # card's identity.
  defp category_evidence(parsed, sets) do
    named = category_sets(parsed.category, sets)

    coded =
      Enum.filter(sets, fn set ->
        set.base_abbreviation && MapSet.member?(parsed.category_segments, set.base_abbreviation)
      end)

    Enum.uniq_by(named ++ coded, & &1.id) |> most_specific_sets()
  end

  # A promo number names the card, and a set beside it ("SM213 - Black Star
  # Promo - Hidden Fates") is the release the promo came with, unless that set
  # could be the same card. That takes the word promo or a number of three
  # characters: "SM4 Crimson Invasion" is that set's code. An energy's own code
  # names it beside the set whose packs it came in just as well. Any other label
  # has to be the card's own set.
  defp title_labels_agree?(labels, card, parsed, index) do
    Enum.all?(labels, &related_set?(card.set, &1.id)) or
      (((card.why == :promo and promo_form?(parsed)) or pack_energy?(card)) and
         no_rival?(labels, card, parsed, index))
  end

  # An energy found by its own code, whatever pack it came in.
  defp pack_energy?(card), do: card.why == :abbreviation and card.set in @energy_sets

  # The energy sets list a plain and a reverse print only, so a title that says
  # just "holo" sells a foil from a pack we have no print or price for.
  defp unpriced_foil?(card, parsed),
    do:
      card.set in @energy_sets and parsed.variant == :normal and
        Regex.match?(CompiledRegex.get(fn -> ~r/(?<!non )\bholo\b/ end), parsed.normalized_title)

  defp promo_form?(parsed),
    do:
      String.length(parsed.number_evidence.code) >= 3 or
        Regex.match?(CompiledRegex.get(fn -> ~r/\bpromos?\b/ end), parsed.normalized_title)

  # A set that is the card's own agrees with the title. Another one vetoes
  # while it, or a subset filed under it, could be the same card: the same name
  # at the same number. Every set has to agree or be unable to be the card; one
  # agreeing set cannot overrule another.
  defp no_rival?(sets, card, parsed, index) do
    Enum.all?(sets, fn set ->
      related_set?(card.set, set.id) or not holds_card?(set, card, parsed, index.sets)
    end)
  end

  # The number is the key the card was found by: a Classic Collection card is
  # filed under the number printed on the original card. A set of another size
  # than the title prints ("025/088") does not hold the card, unless it reprints
  # cards with their own totals; a prefixed total ("TG30") tells no size.
  defp holds_card?(rival, card, parsed, sets) do
    name = identity_name(card.name)
    key = set_number(card.set, card.number)

    sets
    |> Enum.filter(
      &(related_set?(&1.id, rival.id) and
          (&1.id in @sets_with_reprints or not plain_number?(parsed.total) or
             total?(&1, parsed.total)))
    )
    |> Enum.any?(fn set ->
      set.cards
      |> Map.get(key, [])
      |> Enum.any?(&(identity_name(&1.name) == name))
    end)
  end

  defp plain_number?(total),
    do: is_binary(total) and Regex.match?(CompiledRegex.get(fn -> ~r/\A\d+\z/ end), total)

  # Google feeds separate a category path with ">", Shoper's Ceneo feed with " / ".
  defp category_sets(category, sets) do
    category
    |> String.split(CompiledRegex.get(fn -> ~r/>| \/ / end))
    |> Enum.reverse()
    |> Enum.find_value([], &category_segment(&1, sets))
    |> then(fn result -> if result == :no_set, do: [], else: result end)
  end

  defp most_specific_tagged(tagged) do
    keep =
      tagged
      |> Enum.map(&elem(&1, 0))
      |> most_specific_sets()
      |> MapSet.new(& &1.id)

    Enum.filter(tagged, fn {set, _why} -> MapSet.member?(keep, set.id) end)
  end

  defp most_specific_sets(sets) do
    Enum.reject(sets, fn set ->
      Enum.any?(sets, fn other ->
        other.id != set.id and String.contains?(other.normalized, set.normalized)
      end)
    end)
  end

  # Gallery and Classic Collection numbers live under their parent set label.
  defp related_set?(id, evidence) do
    id == evidence or
      Enum.any?(["tg", "gg", "sv", "-c"], &String.starts_with?(id, subset_id(evidence, &1)))
  end

  # This known combined category means either release, not two conflicting
  # identities. A specific leaf category and independent title labels still bind.
  defp category_agrees?(id, category) do
    if Enum.sort(Enum.map(category, & &1.id)) == ["sv10.5b", "sv10.5w"],
      do: Enum.any?(category, &related_set?(id, &1.id)),
      else: Enum.all?(category, &related_set?(id, &1.id))
  end

  defp category_segment(segment, sets) do
    # Era/promo labels do not identify a same-named base set or its parent.
    if Regex.match?(CompiledRegex.get(fn -> ~r/\bera\b|promos?/i end), segment) do
      :no_set
    else
      segment =
        segment
        |> Matcher.normalize()
        |> tcgdex_set_names()
        |> without_base_set_description()
        |> era_151_label()
        |> classic_collection_label()
        |> compact()

      sets |> Enum.filter(&named_in_category?(&1, segment)) |> category_candidates()
    end
  end

  defp category_candidates([]), do: nil

  defp category_candidates(found), do: most_specific_sets(found)

  # A numeric set name is evidence only as a set label, never as the card's
  # numerator. In particular [151] must beat the Scarlet & Violet era category.
  defp named_in_title?(%{normalized: "151"}, parsed),
    do:
      Regex.match?(
        CompiledRegex.get(fn ->
          ~r/\[151\]|pokemon\s+151(?!\d|\s*\/)|(?:scarlet\s*(?:(?:and|&)\s*)?violet|sv)\s*[:-]?\s*151(?!\d|\s*\/)/i
        end),
        parsed.title
      )

  defp named_in_title?(set, parsed),
    do:
      String.length(set.normalized) > 3 and
        String.contains?(parsed.compact_title, set.normalized) and
        Regex.match?(set.title_pattern, parsed.normalized_title)

  defp named_in_category?(%{normalized: "151"}, segment),
    do:
      segment == "151" or String.contains?(segment, "pokemon151") or
        String.starts_with?(segment, "single151")

  defp named_in_category?(%{id: "30th-c"}, "classiccollection"), do: true

  defp named_in_category?(set, segment),
    do: String.length(set.normalized) > 3 and String.contains?(segment, set.normalized)

  defp code_matches?(%{abbreviation: nil}, _parsed), do: false

  # Shops write "TR" for Team Rocket as well as for Team Rocket Returns, whose
  # code it is: "Dark Alakazam (TR 18) Team Rocket".
  defp code_matches?(%{id: "base5"}, %{code: "tr"} = parsed),
    do:
      Regex.match?(
        CompiledRegex.get(fn -> ~r/\bteam rocket\b(?! (?:s|returns)\b)/ end),
        parsed.normalized_title
      )

  defp code_matches?(set, parsed) do
    # Match complete tokens, so MEW never matches Mew as a card's name alone.
    # Only the title's code: a code in the category is category evidence.
    set.base_abbreviation == parsed.code
  end

  defp card_candidates(sets, parsed, extensions) do
    for {set, why} <- sets,
        card <- Map.get(set.cards, card_key(set, parsed.number), []),
        do: card_candidate(set, card, why, parsed, extensions)
  end

  # Scarlet & Violet promos are numbered by the digits alone.
  defp card_key(%{id: "svp"}, "sv" <> digits), do: digits
  defp card_key(_set, number), do: number

  defp card_candidate(set, card, why, parsed, extensions) do
    %{
      id: card.id,
      tcgdex_id: card.tcgdex_id,
      name: card.name,
      number: card.number,
      set: set.id,
      variants: Map.get(card, :variants) || [],
      why: why,
      name_agrees: name_agrees?(card.name, title_in_set(set, parsed), extensions),
      variant_agrees:
        parsed.variant != :reverse or Map.get(card, :variants, []) in [nil, []] or
          "reverse" in card.variants,
      card: card
    }
  end

  # TCGdex names the Diamond & Pearl promos without their "LV.X"; elsewhere it
  # tells two cards of one set apart.
  defp title_in_set(%{id: "dpp"}, parsed),
    do: String.replace(parsed.identity_title, CompiledRegex.get(fn -> ~r/\blv x\b/ end), " ")

  defp title_in_set(_set, parsed), do: parsed.identity_title

  defp name_agrees?(name, identity_title, name_extensions) do
    normalized = identity_name(name)
    title = normalize_identity(identity_title)
    extensions = Map.get(name_extensions, normalized, [])

    normalized != "" and contains_name?(title, normalized) and
      not Enum.any?(extensions, &contains_name?(title, &1)) and
      not Regex.match?(
        Regex.compile!(
          "(?:\\b\\w+ s " <>
            Regex.escape(normalized) <>
            "\\b|\\b" <>
            Regex.escape(normalized) <>
            " and \\w+\\b|\\b\\w+ and " <>
            Regex.escape(normalized) <> "\\b)"
        ),
        title
      )
  end

  defp contains_name?(title, name),
    do: String.contains?(" " <> title <> " ", " " <> name <> " ")

  # Shops write an energy's type as its letter or leave it out: "Bubbly [W]
  # Energy", "Growing Energy", "Basic Energy SVE 001". That alone names no card,
  # so the set and the number have to find that one energy, and the title may
  # not name another type.
  defp with_short_energy([%{name_agrees: false} = card], parsed) do
    case short_energy(card.name, parsed.identity_title) do
      nil -> [card]
      words -> [Map.merge(card, %{name_agrees: true, misspelt: words})]
    end
  end

  defp with_short_energy(cards, _parsed), do: cards

  defp short_energy(name, title) do
    with [_, first, type] <-
           Regex.run(
             CompiledRegex.get(fn -> ~r/^(?:(.+) )?(#{@energy_types}) energy$/ end),
             Matcher.normalize(name)
           ),
         false <- Regex.match?(CompiledRegex.get(fn -> ~r/\b(#{@energy_types})\b/ end), title) do
      first = if first == "", do: "basic", else: first

      Enum.find(
        ["#{first} energy", "#{first} #{@energy_letters[type]} energy"],
        &contains_name?(title, &1)
      )
    else
      _ -> nil
    end
  end

  # When no candidate's name is in the title, a misspelling of exactly one of
  # them still is that card: the set and the number name it, and the name only
  # has to corroborate them ("011 Datrix – Perfect Order" is Dartrix).
  defp with_misspelt(cards, parsed, index) do
    with false <- Enum.any?(cards, & &1.name_agrees),
         [{card, words}] <-
           for(card <- cards, words = misspelt_name(card, parsed, index), do: {card, words}) do
      Enum.map(cards, fn
        ^card -> Map.merge(card, %{name_agrees: true, misspelt: words})
        other -> other
      end)
    else
      _ -> cards
    end
  end

  # The title's words that misspell the card's name, or nil. Words that are a
  # card's name themselves are that card ("Weedle" is not a misspelt Kakuna,
  # "Latios" no Latias), and so are words as close to another card of the set.
  # With the name put right, the title has to agree as any other does.
  defp misspelt_name(candidate, parsed, index) do
    set = Enum.find(index.sets, &(&1.id == candidate.set))
    title = normalize_identity(title_in_set(set, parsed))
    name = identity_name(candidate.name)
    named = without_described_words(title, name, set, index)

    with {typos, words} when typos > 0 <- closest_words(named, name, allowed_typos(name)),
         false <- MapSet.member?(index.names, words),
         false <- Enum.any?(String.split(words) -- String.split(name), &(&1 in index.names)),
         false <- Enum.any?(set.cards, &as_close?(&1, title, name, typos)),
         corrected = String.replace(title, words, name, global: false),
         true <- name_agrees?(candidate.name, corrected, index.name_extensions) do
      words
    else
      _ -> nil
    end
  end

  # A word of a set's name or of a print is no misspelling: "Rivals" is not
  # Rival, "Normal" not Norman. The card's own words stay, and so do the short
  # ones that join them: "Friends of Galar" is Friends in Galar. A mark keeps
  # the words on both sides apart.
  defp without_described_words(title, name, set, index) do
    own = String.split(name)
    described = @print_words ++ String.split(Matcher.normalize(set.name))

    title
    |> String.split()
    |> Enum.map_join(" ", fn word ->
      if String.length(word) > 3 and word not in own and
           (word in described or word in index.set_words),
         do: "|",
         else: word
    end)
  end

  defp as_close?({_number, cards}, title, name, typos) do
    Enum.any?(cards, fn card ->
      other = identity_name(card.name)

      other not in ["", name] and
        closest_words(title, other, min(typos, allowed_typos(other))) != nil
    end)
  end

  # A short name is a letter away from too many others.
  defp allowed_typos(name) do
    case name |> String.replace(" ", "") |> String.length() do
      length when length >= 8 -> 2
      length when length >= 5 -> 1
      _ -> 0
    end
  end

  # As many of the title's words as the name has that are closest to it, with
  # their typos; nil when none is within the limit. Digits are never a typo.
  defp closest_words(title, name, limit) do
    title
    |> String.split()
    |> Enum.chunk_every(length(String.split(name)), 1, :discard)
    |> Enum.map(&Enum.join(&1, " "))
    |> Enum.filter(&(digits(&1) == digits(name)))
    |> Enum.map(&{typos(String.graphemes(&1), String.graphemes(name), limit), &1})
    |> Enum.filter(fn {typos, _words} -> typos <= limit end)
    |> Enum.min(fn -> nil end)
  end

  defp digits(text), do: String.replace(text, CompiledRegex.get(fn -> ~r/\D/ end), "")

  # Added, missing, changed and swapped letters; limit + 1 stands for any more.
  defp typos([letter | a], [letter | b], limit), do: typos(a, b, limit)
  defp typos([], [], _limit), do: 0
  defp typos(_a, _b, 0), do: 1

  defp typos(a, b, limit) do
    swapped =
      case {a, b} do
        {[x, y | a], [y, x | b]} -> [{a, b}]
        _ -> []
      end

    rest = [{Enum.drop(a, 1), b}, {a, Enum.drop(b, 1)}, {Enum.drop(a, 1), Enum.drop(b, 1)}]

    1 + (Enum.map(swapped ++ rest, fn {a, b} -> typos(a, b, limit - 1) end) |> Enum.min())
  end

  defp identity_name(name) do
    name
    |> String.replace(CompiledRegex.get(fn -> ~r/\s*\([^)]*\)/ end), "")
    |> normalize_identity()
  end

  defp normalize_identity(name) do
    name
    |> Matcher.normalize()
    |> String.replace(
      CompiledRegex.get(fn -> ~r/\b(basic|ex|gx|v|vmax|vstar|delta|species)\b/ end),
      " "
    )
    |> String.split()
    |> Enum.join(" ")
  end

  # Index catalogue names containing a shorter complete identity. This catches
  # owners, tag teams and distinguishing suffixes without scanning all cards
  # for each offer; mechanic spelling is normalized on both sides.
  defp name_extensions(names) do
    Enum.reduce(names, %{}, fn name, acc ->
      tokens = String.split(name)

      for start <- 0..(length(tokens) - 1),
          count <- 1..length(tokens),
          start + count <= length(tokens),
          count < length(tokens),
          shorter = tokens |> Enum.slice(start, count) |> Enum.join(" "),
          MapSet.member?(names, shorter),
          reduce: acc do
        result -> Map.update(result, shorter, [name], &[name | &1])
      end
    end)
  end

  defp result(%{language: lang}, _sets, _cards) when lang not in [nil, "en"],
    do: {:excluded, {:language, lang}}

  defp result(%{condition: :poor}, _sets, _cards), do: {:excluded, :damaged}

  defp result(%{number_conflict: true}, _sets, _cards), do: {:unmatched, :number_conflict}
  defp result(%{set_conflict: true}, _sets, _cards), do: {:unmatched, :set_conflict}
  defp result(%{not_a_card: true}, _sets, _cards), do: {:excluded, :not_a_card}
  defp result(%{number: nil}, _sets, _cards), do: {:unmatched, :no_number}
  defp result(_parsed, [], _cards), do: {:unmatched, :unknown_set}
  defp result(_parsed, _sets, []), do: {:unmatched, :no_card}

  defp result(parsed, _sets, cards) do
    case Enum.filter(cards, & &1.name_agrees) do
      [] -> {:unmatched, :name_mismatch}
      [card] -> {:matched, card.id, parsed.variant}
      cards -> {:ambiguous, cards |> Enum.map(& &1.id) |> Enum.uniq()}
    end
  end

  defp compact(value), do: value |> Matcher.normalize() |> String.replace(" ", "")
end
