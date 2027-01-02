defmodule TcgCheap.Sealed.Matcher do
  @moduledoc """
  Decides which catalogue product a shop offer is, automatically.

  Titles and product names are reduced to word tokens: lower case, no
  diacritics, punctuation as spaces, "Pokémon TCG" and filler words removed,
  shop synonyms unified ("ETB", "japoński" → "jp", …) and a leading series
  ("Scarlet & Violet –", "Mega Evolution –") dropped when the title names a
  set after it. An offer matches a product when

    * every token of the product name appears in the title, and
    * every *qualifier* in the title (kind words such as "box", "case",
      "half", "center", "mini", and edition languages) appears in the
      product name — so "Half Booster Box" never matches "Booster Box" and a
      Japanese offer never matches an English product, nor an offer saying
      "English" (or "angielski", "engelsk", a bracketed "(EN)" or "(ANG)", an
      upper-case "EN") a product of another edition. A product's language
      edition answers for its language word ("JP" for a Japanese product whose
      name does not say it), a single booster for "pack" ("Booster Pack") and
      a product also sold in a Jumbo version (Chinese sets) for "slim"; such
      a word does not count against the few title words a name may lack. A
      "Checklane" title is a "1-Pack Blister" unless it says "Premium" or
      counts packs, and must then name the blister's Pokémon and no other
      word; a "Blister Bundle" is the blister.
      A leading Chinese set code ("CBB3C:", "CSV9.5C:") is not part of the
      name: shops rarely write it, and when they do its words count as
      explained. Nor is a "Simplified Chinese" marker ("S-Ch" in
      "CSV10.5C: Black Bolt S-Ch Booster Box"), which shops leave out too;
      such a product has a namesake in another edition, so the title must
      say it is Chinese or name the set code instead. Nor need a title
      name the "ex" ending a Japanese set's name ("Terastal Festival
      Booster Box" for "Terastal Festival ex Booster Box") when the
      product's name holds that set name and no other "ex"; such a
      product then counts one token less (`set_ex/2`).

  Shops name some products otherwise than Cardmarket does, and the matcher
  reads those forms: a Dutch "Booster Bundel" or a bare "<set> Bundle" is the
  Booster Bundle, a German "30er Display" the booster box (`counted_display/1`), a
  "Half"/"Halve Booster Box" the 18-booster box, "USA" the
  "(US Version)", "PC Elite Trainer Box" the Pokémon Center one, a Japanese set
  code ("sv11b") the Japanese edition, "30th Celebrations", "30th Anniversary
  Celebration", "30-lecie" and "30. rocznica" the 2026 set "30th Celebration" (its "30th" is a
  qualifier, so the 2021 "Celebrations" never answers for it and a plain
  "Celebrations" title never reaches it), "Collection Box" a collection or a box
  and "XY", "Diamond & Pearl" and "<series> Base Set" a series' own products.

  A title that sets "mega", "ex", "vmax", "vstar" or "gx" beside a Pokémon some
  product of its kind names so does not match a product that names the Pokémon
  without it (`form_fits?/2`). A title marked as an edition in a language the
  catalogue holds no product in ("[FR]", "Español") qualifies with it, so
  matches no product.

  Among matching products the most specific one (most tokens) wins; a tie is
  broken by the product leaving fewer title words unexplained
  (`fewest_unexplained/3`), then by the one that says "ex" as often as the title
  (`same_ex_count/2`), otherwise ambiguous and stays unmatched, because a wrong match would poison the price
  history. When nothing matches, a title may leave out what names a set's only
  product of its kind (a promo Pokémon, "Blister", "Collection"); a booster
  display is a booster box. A count of two or more pieces outside brackets ("Booster
  Bundle 10 ks", "set of 3", "18×") sells that many items: "×" reads as "x" (an
  excluded "multiple items" title), the other units add the qualifier "multiple",
  which only a booster box, case or display meets, so they never match one item.
  Titles for multi-item bundles, empty, damaged,
  opened or used boxes, singles and accessories are excluded outright; a title naming a
  pre-order matches like any other (`preorder_title?/1` marks the offer). A title naming an
  art set is vetoed outright (`title_veto/1`); a digital code, another edition's upper-case
  mark or a promo card added beside a single booster refuses the product it reached
  (`refusal/3`). Otherwise a known
  EAN (`TcgCheap.Sealed.known_eans/0`) wins over the title, unless the title matches another
  product and contradicts the EAN's one (`contradicts?/4`): shops sell single boosters under
  their display's EAN (a title saying "Booster" does not name the box, case, display or bundle
  of the EAN's product) and one Pokémon's tin under its sibling's.
  """

  alias TcgCheap.CompiledRegex
  alias TcgCheap.Sealed.Editions

  @stopwords ~w(pokemon tcg ptcg the and of s a z na i w edycja karty kart karta oryginal oryginalne
                oryginalny en wersja nowy nowa prerelease
                forboka forbokning forhandsboka forhandsbokning
                kiadas foliazott elorendeles elorendelheto em versao jazyk verze
                karte originalni originalna prednarocilo prednarocila
                paketek paketki paketov)

  # Words for "English" in the shops' languages. An explicit one is the "english"
  # qualifier, which only an English product meets (`@edition_words`): a title
  # saying so never reaches a Japanese, Chinese or other edition. A bare "en" is
  # no edition mark (Dutch and Swedish "and"/"a").
  @english_words ~w(english eng angielski angielska angielskie engelsk engelska engelskt engels engelse
                    angol anglicky anglicka anglicke anglictina angleski angleska ingles inglesa)

  @plurals %{
    "boosters" => "booster",
    "boxes" => "box",
    "tins" => "tin",
    "decks" => "deck",
    "blisters" => "blister",
    "collections" => "collection",
    "bundles" => "bundle"
  }

  # Unexplained title words allowed beyond the product name (a Pokémon, "Day", …).
  @max_unexplained 2

  @synonyms [
    {"eu version", ""},
    # Shops write "USA" for Cardmarket's "(US Version)" tins.
    {"usa", "us version"},
    # A shop's tag line; "produkt" alone may still mean something ("produkt opóźniony").
    {"produkt kolekcjonerski", ""},
    # Smyk's tag line ("…, gra karciana w puszce, dodatek"); "dodatek" (expansion)
    # names no product either.
    {"gra karciana w puszce", ""},
    {"gra karciana", ""},
    {"dodatek", ""},
    # Dutch shops write the kind as one word ("Boosterbox", "Boosterbundel",
    # "Halve Boosterbox"): the compound carries the kind where a lone "bundel"
    # or "box" does not. It expands before the display's synonyms, so
    # "Boosterbox Display" reaches "Booster Box Display" and then the box.
    {"boosterbundel", "booster bundle"},
    {"boosterbox", "booster box"},
    # A display of boosters is what Cardmarket calls a booster box; other
    # displays ("Mini Tin Display", "Build & Battle Box Display") keep the word.
    {"booster box display", "booster box"},
    {"booster display", "booster box"},
    # Dutch "Halve Booster Box": the half display.
    {"halve", "half"},
    # A blister "bundle" is the blister itself (REBEL's "3-Pack Blister Bundle"
    # carries the 3-Pack Blister's EAN), unlike a Booster Bundle.
    {"blister bundle", "blister"},
    {"checkline", "checklane"},
    # Cardmarket names a blister by its packs: "3-Pack Blister", "1-Pack Blister".
    {"3 booster pack blister", "3 pack blister"},
    {"3 booster blister", "3 pack blister"},
    {"2 booster pack blister", "2 pack blister"},
    {"2 booster blister", "2 pack blister"},
    {"one pack blister", "1 pack blister"},
    # A Booster Bundle always holds six boosters.
    {"6 pack booster bundle", "booster bundle"},
    {"booster premium checklane", "premium checklane"},
    {"boosterpack", "booster pack"},
    {"mega evolutions", "mega evolution"},
    # The product names are split the same way ("30th" is "30 th").
    {"30 obletnica", "30 th celebration"},
    # Shops write the 2026 set "30th Celebration" as "30th Celebrations", "30th
    # Anniversary Celebration(s)", "30-lecie" or "30. rocznica"; "30th" is then a qualifier
    # (`@qualifiers`), so the 2021 "Celebrations" never answers for it.
    {"30 lecie", "30 th"},
    {"30 lecia", "30 th"},
    {"30 rocznica", "30 th"},
    {"30 rocznicy", "30 th"},
    {"30 rocznice", "30 th"},
    # Portuguese "30.º Aniversário".
    {"30 aniversario", "30 th celebration"},
    {"30 th anniversary celebrations", "30 th celebration"},
    {"30 th anniversary celebration", "30 th celebration"},
    {"30 th celebrations", "30 th celebration"},
    # "[30thC]" is the Simplified Chinese set's code: it names that edition too.
    {"30 thc", "30th chinese"},
    {"30 th", "30th"},
    {"zbirka plakatov", "poster collection"},
    {"bojni krov", "battle deck"},
    {"slim pack", "slim"},
    {"world championships deck", "wcd"},
    {"v star", "vstar"},
    # Titles without the apostrophe of "Champion's Path", "Team Rocket's".
    {"champions path", "champion path"},
    {"team rockets", "team rocket"},
    # The Japanese names of sets Cardmarket translates: "Munikis Zero" (ムニキスゼロ)
    # is its Nihil Zero and "Hado Seeker" (波導シーカー) its Aura Seeker.
    {"munikis zero", "nihil zero"},
    {"hado seeker", "aura seeker"},
    # A shop pluralising the Japanese set name ("Shiny Treasures ex") and
    # Coolcard's translations of the Simplified Chinese set names: Blade
    # Awakening, Brilliant Fantasy, Dark Crystal Blaze and True Mystery, whose
    # "Bonus Round" the shop also calls "Reward Round".
    {"shiny treasures", "shiny treasure"},
    {"blade awakened", "blade awakening"},
    {"brilliant illusions", "brilliant fantasy"},
    {"dark crystal blazing", "dark crystal blaze"},
    {"true mystic", "true mystery"},
    # "Bonus Round / Reward Round" names one set once.
    {"bonus round reward round", "bonus round"},
    {"reward round", "bonus round"},
    # Swedish "paket" is a booster pack. It is read before "Blister Pack", so
    # that a "Blister paket" becomes a blister instead of a "blister pack".
    {"paket", "pack"},
    # A "1 Sleeved Booster" is one sleeved booster: the number is its count.
    {"1 sleeved", "sleeved"},
    # British shops sell one booster as a "Single Pack" or "Single Booster
    # Pack", and one blister as a "Single Pack Blister"; a bare "Single" still
    # names a single card (`@exclusions`).
    {"single booster pack", "booster pack"},
    {"single pack blister", "1 pack blister"},
    {"single pack", "booster pack"},
    # "Cardboard Packaging" is the cardboard sleeve of a Sleeved Booster.
    {"cardboard packaging", "sleeved"},
    # Magic Madhouse names a US printing "American Version".
    {"american version", "us version"},
    # Czech shops write the same printing "US Verze".
    {"us verze", "us version"},
    # The set is "Obsidian Flames"; a title writing it singular names it too.
    {"obsidian flame", "obsidian flames"},
    # "Blister Pack" is the blister itself, and the Pokémon are Annihilape and
    # Hydreigon.
    {"blister pack", "blister"},
    {"anninilape", "annihilape"},
    {"hydregion", "hydreigon"},
    # Cardmarket's "Build & Battle Stadium Box" and "Build & Battle Box Display".
    {"build and battle stadium", "build and battle stadium box"},
    {"build and battle display", "build and battle box display"},
    {"break through", "breakthrough"},
    {"v max", "vmax"},
    # "PC" is the Pokémon Center ("Surging Sparks PC Elite Trainer Box").
    {"pc elite trainer box", "pokemon center elite trainer box"},
    {"pc etb", "pokemon center elite trainer box"},
    {"etb", "elite trainer box"},
    # A common misspelling of the Enhanced Booster Box.
    {"enchanced", "enhanced"},
    {"min tin", "mini tin"},
    {"puszka", "tin"},
    {"plechovka", "tin"},
    {"plechovky", "tin"},
    {"seria", "series"},
    {"simplified chinese", "sch"},
    {"traditional chinese", "tch"},
    {"s ch", "sch"},
    {"t ch", "tch"},
    {"japanese", "jp"},
    {"japan", "jp"},
    {"jpn", "jp"},
    {"jap", "jp"},
    # Swedish shops name the edition in Swedish ("Booster Box (Japansk)").
    {"japansk", "jp"},
    {"japanskt", "jp"},
    # Swedish kind and count words: a "LITEN Booster Box" is the 18-booster half
    # display, and "Innehåller" ("contains") only states what a box holds. The
    # note on a sleeved booster ("[Random art på sleeven]", Polish "losowa
    # grafika") says which art its sleeve shows, naming no product.
    {"liten", "half"},
    {"innehaller", ""},
    # A shop's intact variant, beside one with a hole in the wrap ("Hål plast").
    {"hel forseglad plast", ""},
    {"random art pa sleeven", ""},
    {"losowa grafika", ""},
    # A Japanese booster box is labelled "Mega Expansion Pack" (拡張パック) as a
    # category; the set's own name follows it.
    {"mega expansion pack", ""},
    # The set is "Triplet Beat".
    {"triple beat", "triplet beat"},
    # A Chinese "Coin Collection Box" is what Cardmarket calls a Coin Set.
    {"coin collection box", "coin set"},
    {"kinesisk", "chinese"},
    {"kinesiska", "chinese"},
    {"kinesiskt", "chinese"},
    {"koreansk", "korean"},
    {"koreanskt", "korean"},
    {"tysk", "german"},
    {"tyska", "german"},
    {"tyskt", "german"},
    {"fransk", "french"},
    {"franska", "french"},
    {"franskt", "french"},
    {"spansk", "spanish"},
    {"spanskt", "spanish"},
    {"italiensk", "italian"},
    {"italienska", "italian"},
    {"italienskt", "italian"},
    # German and Dutch shops too ("Booster Koreanisch", "Gift Box S-Chinesisch",
    # "Japanse Booster Box").
    {"japanisch", "jp"},
    {"koreanisch", "korean"},
    {"s chinesisch", "chinese"},
    {"t chinesisch", "tch"},
    {"chinesisch", "chinese"},
    {"japanse", "jp"},
    {"koreaanse", "korean"},
    {"japans", "jp"},
    # Dutch "Booster Bundel" is the Booster Bundle; a lone "bundel" may
    # just label a Battle Deck ("Battle Deck bundel Mewtwo V vs. Melmetal V").
    {"booster bundel", "booster bundle"},
    {"collection bundel", "collection bundle"},
    {"chinees", "chinese"},
    {"koreaans", "korean"},
    {"duits", "german"},
    {"duitse", "german"},
    {"frans", "french"},
    {"franse", "french"},
    {"spaans", "spanish"},
    {"spaanse", "spanish"},
    {"italiaans", "italian"},
    {"italiaanse", "italian"},
    # Portuguese shops name edition languages in Portuguese and use "saqueta"
    # for an individual booster.
    {"saqueta de cartas", "booster"},
    {"saqueta", "booster"},
    {"japones", "jp"},
    {"japonesa", "jp"},
    {"coreano", "korean"},
    {"coreana", "korean"},
    {"chines", "chinese"},
    {"chinesa", "chinese"},
    {"espanhol", "spanish"},
    {"espanhola", "spanish"},
    {"frances", "french"},
    {"francesa", "french"},
    {"alemao", "german"},
    {"alema", "german"},
    # Hungarian shops do the same ("Booster Box - (Koreai)", "(Japán kiadás)");
    # "angol", "kiadás" (edition) and "Fóliázott" (shrink-wrapped) are noise.
    {"koreai", "korean"},
    # Not "sch": that marker needs a product named "S-Ch", and a set's only Chinese product rarely is.
    {"egyszerusitett kinai", "chinese"},
    {"kinai", "chinese"},
    {"nemet", "german"},
    {"spanyol", "spanish"},
    {"japonia", "jp"},
    {"japonstina", "jp"},
    {"kor", "korean"},
    {"korea", "korean"},
    # Shops mark a Korean edition with a bare "KR" too ("Booster Box sv9a KR");
    # as a word of its own it never names anything else in a sealed title.
    {"kr", "korean"},
    {"china", "chinese"},
    {"chiny", "chinese"},
    {"chn", "chinese"},
    # Bare "CHI" too, but not Chi-Yu.
    {"chi yu", "chiyu"},
    {"chi", "chinese"},
    # Like "KR": a bare "CN" marks a Chinese edition ("Booster (CN)").
    {"cn", "chinese"},
    {"indonezyjski", "indonesian"},
    {"tajski", "thai"},
    {"deutsch", "german"},
    # Editions in other languages the catalogue has no products for: a title
    # saying so names no English product (`@edition_codes` has the codes).
    {"francais", "french"},
    {"francaise", "french"},
    {"franzosisch", "french"},
    {"italiano", "italian"},
    {"italienisch", "italian"},
    {"espanol", "spanish"},
    {"espanola", "spanish"},
    {"spanisch", "spanish"},
    {"portugues", "portuguese"},
    {"portuguesa", "portuguese"},
    {"portugiesisch", "portuguese"},
    # The same names in Danish, Dutch, Portuguese and Hungarian.
    {"kinesiske", "chinese"},
    {"tyske", "german"},
    {"franske", "french"},
    {"italienske", "italian"},
    {"portugisisk", "portuguese"},
    {"portugisiska", "portuguese"},
    {"portugisiskt", "portuguese"},
    {"portugisiske", "portuguese"},
    {"portugees", "portuguese"},
    {"portugese", "portuguese"},
    {"italiana", "italian"},
    {"francia", "french"},
    {"olasz", "italian"},
    {"portugal", "portuguese"}
  ]

  # The languages' names in Polish, Czech, Slovak, Croatian and Slovenian (and Danish
  # and Swedish "japanska", "koreanske"), which change their ending with the noun.
  @edition_stems [
    {"japansk", "jp"},
    {"japonsk", "jp"},
    {"chinsk", "chinese"},
    {"cinsk", "chinese"},
    {"kinesk", "chinese"},
    {"kitajsk", "chinese"},
    {"koreansk", "korean"},
    {"korejsk", "korean"},
    {"niemieck", "german"},
    {"nemeck", "german"},
    {"njemack", "german"},
    {"nemsk", "german"},
    {"francusk", "french"},
    {"francosk", "french"},
    {"francouzsk", "french"},
    {"wlosk", "italian"},
    {"italsk", "italian"},
    {"italijansk", "italian"},
    {"talijansk", "italian"},
    {"hiszpansk", "spanish"},
    {"spansk", "spanish"},
    {"spanelsk", "spanish"},
    {"spanjolsk", "spanish"},
    {"portugalsk", "portuguese"}
  ]

  # Their German names, whose uninflected forms are above.
  @german_editions [
    {"japanisch", "jp"},
    {"chinesisch", "chinese"},
    {"koreanisch", "korean"},
    {"deutsch", "german"},
    {"franzosisch", "french"},
    {"italienisch", "italian"},
    {"spanisch", "spanish"},
    {"portugiesisch", "portuguese"}
  ]

  @synonyms @synonyms ++
              for(
                {stem, edition} <- @edition_stems,
                ending <- ~w(i y a o e ie ich ej im iej iego ego imi),
                do: {stem <> ending, edition}
              ) ++
              for(
                {name, edition} <- @german_editions,
                ending <- ~w(e er es en em),
                do: {name <> ending, edition}
              )

  # A negation only vetoes: a title that negates the unit it names ("geen
  # Boosterbox", "not a Booster Box Case") is no product of that family at all,
  # however the rest reads. A printing ("no cardboard packaging") is no unit and
  # keeps the reading it has on origin/main. The words are the shops' languages,
  # since a Dutch or Polish shop writes its own negation before the English
  # phrase ("geen Boosterbox", "bez Boosterbox").
  @negations ~w(no not without non geen zonder bez nie)

  # A title selling a code for the online game ("… Booster Pack Code", "TCG
  # Live") sells the code, which redeems online, not the sealed product it
  # names. "kod" and "code card" are already exclusions, so the words left here
  # are the ones a shop writes for codes alone.
  @code_words ~w(code codes kody)

  # An art set is a product's whole set of artworks sold together, several
  # boosters or tins at once, which the catalogue holds no product for
  # ("Prismatic Evolutions Booster Pack Art Set", "Sleeved Boosterpack Art-set").
  @art_phrase "art set"

  # Upper-case codes of other editions: a title marked so ("… Booster Pack - FR",
  # "Booster IT") sells that edition's print, unless the product's own name
  # carries the mark ("McDonald's Collection 2018 FR Booster") or the title names
  # the English print too ("Booster Pack DE/EN"). A bracketed or terminal code
  # already reads as its language's word, which no product meets (see the
  # edition codes of tokens/1).
  @foreign_marks ~w(FR DE IT ES PT)

  @series [
    "mega evolution",
    "scarlet violet",
    "sword shield",
    "sun moon",
    "black white",
    "diamond pearl",
    "xy",
    "me",
    "sv",
    "swsh",
    "mega"
  ]

  @qualifiers MapSet.new(
                ~w(booster box bundle display case half halved jpcode mini tin elite trainer center premium collection
                   checklane blister pack sleeved jumbo build battle prerelease deck league figure poster
                   binder pin sticker tech ultra super special illustration deluxe toolkit chest kit stadium
                   enhanced surprise pouch portfolio starter gift calendar slim jp korean chinese sch tch thai
                   indonesian german french italian spanish portuguese english 30th multiple multiples)
              )

  # Words that make a Pokémon another one: "Mega Dragonite ex Tin" is not the
  # "Dragonite Tin". A title that puts one beside a Pokémon some product name
  # puts it beside too must not match a product that names the Pokémon without
  # it (`form_fits?/2`). Not "v": "sv1V" is a set code.
  @forms MapSet.new(~w(mega ex vmax vstar gx))

  # Phrases naming a printing or a packaging of one product, which only a
  # product named so answers for (`only_stated_printing/3`): the catalogue
  # holds no such product, so the offer stays unmatched rather than matching an
  # ordinary or European one.
  @stated_printings [
    {"american version", ["us", "version"]},
    {"cardboard packaging", ["sleeved"]}
  ]

  # Unit phrases a negation or a source word reaches ("geen Boosterbox", "not a
  # Booster Box Case", "Booster uit Boosterbox", "Booster from a Booster Box"):
  # the word the container product's name carries.
  @unit_phrases [
    {"booster box case", ["case"]},
    {"booster box", ["box"]},
    {"boosterbox", ["box"]},
    {"booster bundle", ["bundle"]},
    {"boosterbundel", ["bundle"]},
    {"display case", ["case"]},
    {"display", ["display"]},
    {"displays", ["display"]},
    {"case", ["case"]},
    {"cases", ["case"]},
    {"box", ["box"]},
    {"boxen", ["box"]},
    {"bundle", ["bundle"]},
    {"bundel", ["bundle"]},
    {"bundels", ["bundle"]},
    {"karton", ["karton"]}
  ]

  # The unit phrases a negation or a source word reaches, longest first so
  # "booster bundle" is not read as a bare "booster".
  @unit_phrases_longest_first Enum.sort_by(
                                @unit_phrases,
                                fn {phrase, _tokens} -> -length(String.split(phrase, " ")) end
                              )

  # Title words that state an edition or the 2026 anniversary set, which a known
  # EAN's product must have (`marks_conflict?/2`). Not "sch" and "tch": a title
  # saying "Simplified Chinese" carries "sch", which a Chinese product does not
  # meet (`meets/4`), though it is the right one.
  # "multiple" and "multiples" are the piece counts of `multiple_items/2`: only a
  # product holding items of its own meets them, so a single item's barcode
  # never stands for a multiplied title.
  @marks MapSet.new(
           ~w(jp chinese korean thai indonesian german french italian spanish portuguese english 30th multiple multiples)
         )

  # Marks a product's name may carry without being of that edition ("WCD 2025:
  # … \"JP Raging Bolt\"", an English deck): they count as named only in a title
  # that names much of the product and says the word once (`marks_conflict?/2`).
  @name_marks MapSet.new(~w(jp chinese))

  # Kind words that tell a set's products of one family apart ("Booster", "Booster
  # Box", "Booster Box Case", "Booster Bundle"): `contradicts?/4`.
  @sizes MapSet.new(~w(box case display bundle))

  # Container words a title may use over a smaller sealed product ("a case of
  # booster boxes", "a Mini Tin Display", "a Booster Box over a bundle"), with
  # the kinds each one holds (`container_excess?/2`). A collection's "Box" or
  # "Display Set" is its own name, not a container over it, so those kinds are
  # no container's.
  @containers %{
    "case" => :any,
    "karton" => :any,
    "display" => [:booster, :blister, :booster_box, :booster_bundle, :tin, :elite_trainer_box],
    "box" => [:booster, :blister, :booster_bundle]
  }

  # The piece-count qualifiers of `multiple_items/2`.
  @counts MapSet.new(~w(multiple multiples))

  # Kind words a title may leave out of its set's only product of that kind.
  @omissible MapSet.new(~w(blister collection))

  # Title qualifiers a product meets without naming them: its language edition
  # (`TcgCheap.Sealed.Editions`), for a single booster, "pack", for a 1-Pack
  # Blister, "checklane" (`checklane/1`) and, for a product sold in a Jumbo
  # version too, "slim" (`meet_slim/1`).
  @edition_words %{
    en: "english",
    ja: "jp",
    zh: "chinese",
    ko: "korean",
    id: "indonesian",
    th: "thai"
  }
  @kind_words %{booster: "pack"}

  # A count of two or more packs, as in "Booster Pack (36 boosterów)", "(36)",
  # "Booster 3 boostery", "3-pack" or Swedish "3-paket": a display, a lot or a
  # blister, never a single booster or 1-Pack Blister. A count of cards ("(10
  # kart)") is not one.
  defp packs_regex,
    do:
      CompiledRegex.get(fn ->
        ~r/\(\s*(?:[2-9]|\d{2,3})\s*(?:st\s+boosters?|booster(?:ów|ow|y|s)?|paczek|paczki|packs?|paket|szt\.?|sztuk)?\s*\)|(?<![\w.,])(?:[2-9]|\d{2,3})[\s\p{Pd}]*(?:booster(?:ów|ow|y|s)|paczek|paczki|packs?|paket)(?!\w)/iu
      end)

  # Swedish "3-paket", "36 paket": the count names booster packs, the unit a
  # box's contents are counted in, like "3 boostery". A bare "paket" is one
  # pack (`@synonyms`).
  defp counted_paket_regex, do: CompiledRegex.get(fn -> ~r/\b(\d{1,3}) paket\b/ end)

  # Words naming a kind of sealed product, as in Cardmarket's sealed product
  # names. A title with none of them is a single card or an accessory.
  @sealed_words ~w(booster box bundle display case tin collection blister deck pack set starter
                   kit toolkit chest wcd academy showcase calendar classic stadium sticker
                   checklane portfolio album)

  # Words of a title that sells a pre-order ("Przedsprzedaż", "przedpremierowy",
  # Swedish "Förboka", "Förhandsbokning", "Förhandsbeställning", Hungarian
  # "Előrendelés", "Előrendelhető", Dutch "Voorbestellen", "Voorverkoop",
  # Czech "Předobjednávka", "Předprodej"…).
  defp preorder_regex,
    do:
      CompiledRegex.get(fn ->
        ~r/(?:\A| )(?:przedsprzedaz|przedpremier|preorder|pre order|pre venda|pre reserva|prevenda|prereserva|forbok|forhandsbok|forhandsbest|forbest|elorendel|voorbestel|voorverkoop|predobjednav|predprodej|prednarocil)/
      end)

  @exclusions [
    "zestaw",
    "wzorow",
    "komplet",
    "empty",
    "pusty",
    "pusta",
    "puste",
    "damaged",
    # A shop's shelf of dented boxes ("… Booster Box – OUTLET").
    "outlet",
    "opened",
    "used",
    "bez folii",
    "bez boosterow",
    # Swedish: "(Boosters ingår ej)", boosters not included.
    # Hungarian: "(Fólia nélkül)", without the shrink wrap, like "bez folii".
    "folia nelkul",
    # Portuguese: without boosters, without seal, opened, used, and a tin or
    # box of random design, which names no one product.
    "sem booster",
    "sem boosters",
    "sem selo",
    "aberto",
    "aberta",
    "usado",
    "usada",
    "design aleatorio",
    "ingar ej",
    "utan booster",
    "utan boosters",
    "z zestawu",
    "repack",
    "lot",
    "rip and ship",
    "rip ship",
    "live opening",
    "bez obalu",
    "bez folie",
    # Dutch "(Geen Seal)" and German "(Ohne Folie)", without the shrink wrap,
    # like "bez folii".
    "geen seal",
    "ohne folie",
    "2 jakost",
    "ii jakost",
    "druha jakost",
    "vada obalu",
    "vady obalu",
    "nedokonaly obal",
    "kosmeticke vady",
    "obaly",
    "kostky",
    "kostek",
    "odznak",
    "karta s kodem",
    # A pack opened live on stream for the buyer, not a sealed product.
    "booster break",
    "rip and ship",
    "rip n ship",
    "poke break",
    # A product opened during a YouTube live stream: the buyer receives the
    # pulled cards, not the sealed product.
    "live youtube",
    "youtube live",
    "single",
    "singles",
    "pojedyncza",
    "pojedyncze",
    "sleeves",
    "koszulki",
    "playmat",
    "mata",
    "album",
    # An empty box or an acrylic protector is an accessory, not the sealed
    # product: Dutch "Lege Boosterbox", "Acryl Case", "beschermhoes", Czech
    # "Akrylový box", English "Booster Box Protector", "Acrylic Case". "acryl"
    # and "acrylic" stand alone, since the accessory word is what excludes
    # ("Acryl Boosterbox"). "display case" is no exclusion: a wholesale
    # "Booster Display Case (6 Displays)" is a sealed product of its own.
    "leeg",
    "lege",
    "protector",
    "protectors",
    "beschermhoes",
    "beschermhoezen",
    "acryl",
    "acrylic",
    "akryl",
    "akrylovy",
    # Other makers' products: building sets, figures.
    "lego",
    "mega bloks",
    "megabloks",
    "mega construx",
    "funko",
    "mattel",
    "binder only",
    "toploader",
    "code card",
    "kod",
    # Card albums and deck boxes ("9-Pocket Portfolio", "Full-View Deck Box",
    # "Alcove Flip Box"); `metal_deck_box_regex/0` has the one sealed exception.
    "pocket portfolio",
    "mini portfolio",
    "deck box",
    "flip box",
    # Makers of figures sold in blind boxes.
    "re ment",
    "holly box",
    "pop mart",
    "funism",
    "palmsize",
    # Needlework kits ("Crochet Eevee Kit"), no product's Master Kit.
    "cross stitch",
    "crochet"
  ]

  # The "Illustration Rare Metal Deck Box Set" is a product of the catalogue, and
  # the Chinese Luxury Sets are sold as a "Metal Deck Box" too.
  defp metal_deck_box_regex,
    do: CompiledRegex.get(fn -> ~r/ metal deck box / end)

  # Polish, Swedish, Hungarian, Dutch, Portuguese and Czech word stems for damaged, opened or
  # used items ("uszkodzone", "otwarty", "używany", "Förpackningsskada", "kartongskadad",
  # "skadad", "öppnad", "begagnad", "Enyhén szakadt", "Kisebb esztétikai hiba",
  # "Apróbb szépséghibák", "sérült", Slovak "Malé Imperfekcie", Dutch "beschadigde box",
  # "gebruikt", "geopend", Portuguese "Embalagem danificada", Czech "poškozený",
  # "rozbalený", "použitý", Polish "naderwana folia", "wgnieciony róg", Czech
  # "natržená fólie", Dutch "scheur in seal", "kapotte seal", Swedish "trasig i plasten",
  # "hål i plasten", "reva i plasten", "kosmetiska märken", "Ej samlarskick" (not in a
  # collector's condition), "ej i perfekt skick" (but not "kan ej skickas",
  # cannot be shipped), and "Damage seal", which is no
  # "Damage Counter"…). "No damage", "zonder damage" and "utan hål i plasten" deny it.
  defp damaged_regex,
    do:
      CompiledRegex.get(fn ->
        ~r/(?:\A| )(?:uszkodz|naruszon|otwart|otwier|uzywan|naderwan|wgniec|forpackningsskad|kartongskad|skadad|skadat|oppnad|oppnat|begagnad|trasig|szakadt|esztetikai hib|szepseghib|serult|imperfekci|natrzen|(?<!\bno )(?<!\bzonder )(?<!\butan )(?:(?:hal|reva) (?:i )?plast|kosmetiska marken|damage(?! counter)(?: |\z))|(?:ej|inte) (?:i )?(?:samlar|perfekt) ?skick(?: |\z)|beschadigd|scheur|kapot|danificad|gebruikt|geopend|poskozen|rozbalen|otevren|pouziv|prazdn|nahodn|poskodovan|odprt|rabljen)/
      end)

  # Two or more pieces ("x3", "10x", "36 szt", "3 sztuki"); "1 szt" is still one item.
  # Swedish "st" counts pieces only where a title starts with it ("3st Pokemon
  # Lost Origin Boosters" is three boosters sold together): elsewhere shops
  # write it for a bundle's contents ("6 st boosters", "(36st)") and purchase
  # limits ("Max 2 st per kund").
  defp multiples_regex,
    do:
      CompiledRegex.get(fn ->
        ~r/(?:\A| )(?:x ?(?:[2-9]|[1-9]\d{1,2})|(?:[2-9]|[1-9]\d{1,2}) ?x|(?:[2-9]|[1-9]\d{1,2}) (?:sztuki|sztuk|szt|pcs))(?: |\z)|\A(?:[2-9]|[1-9]\d{1,2}) ?st /
      end)

  # Two or more pieces beside a unit that `multiples_regex/0` leaves to the product
  # (`multiple_items/2`): "10 ks", "5 db", "3 stuks", "10 buc", "4 kom", Czech
  # "sada 4" and "set of 3" / "set van 3". Not a bare "set 2": some products
  # are named so ("Base Set 2").
  defp piece_count_regex,
    do:
      CompiledRegex.get(fn ->
        ~r/(?:\A| )(?:([2-9]|[1-9]\d) ?(?:ks|db|stuks?|buc|kom)|(?:sada|set of|set van) ([2-9]|[1-9]\d))(?= |\z)(?! (?:na|per|pro) )/
      end)

  # A shop's purchase limit in a title ("MAX 2 PER KUND", "Max 2 st per kund", Dutch "(Max 1)",
  # Czech "1ks na zákazníka", Hungarian "[max. 1 db/fő]", Polish "LIMIT 2 szt. na osobę/firmę"
  # or "Limit 2/os", Portuguese "Máximo 1 Por Cliente") names no product, and its count is
  # no piece count. Read on the normalized title, where punctuation is already a space
  # ("1ks/2ks" is "1 ks 2 ks", "…/os" is " os"); a bare "1 ks na zákazníka" carries no
  # "limit" or "max", so the one without a marker needs the person word.
  defp purchase_limit_regex,
    do:
      CompiledRegex.get(fn ->
        ~r/ (?:limit(?:e)?|max(?:imo|imum)?|maximum|maks\w*|maximal\w*)(?: do)? \d+(?: (?:szt\w*|stuks?|stuk|pcs|buc|kom|db|ks|st))?(?: (?:na |per |por |po |pro )?(?:osob\w*|firm\w*|zakaznik\w*|kund\w*|vasarlo\w*|cliente|pessoa|customer|person|order|kupcu|klant|persoon|os|fo))?(?: firm\w*)?(?= |\z)| \d+(?: (?:szt\w*|stuks?|stuk|pcs|buc|kom|db|ks|st))? (?:na|per|por|po|pro) (?:osob\w*|firm\w*|zakaznik\w*|kund\w*|vasarlo\w*|cliente|pessoa|customer|person|order|kupcu|klant|persoon|os|fo)(?: firm\w*)?(?= |\z)/
      end)

  # A count of one ("1 szt.", "1 sztuka", "1 ks", "1 pcs", "1 stuk", "1 kom")
  # fills the same slot without saying how many pieces: one is what a shop sells
  # unless it says otherwise. "1st" is an edition, not a count, and stays.
  # A number of a product's own name is no count, even followed by a unit: the
  # catalogue numbers products after "version", "series", "vol."/"volume",
  # "set", "part", "sheet", "file" and "stage" ("Zarude 2-Pack Blister Version 1",
  # "Expansion Sheet Series 1: … - Sheet 1", "Golisopod Stage 1 Blister").
  defp single_item_regex,
    do:
      CompiledRegex.get(fn ->
        ~r/ (?<!\b(?:version|series|vol|volume|sheet|set|part|file|stage) )1 (?:szt\w*|ks|db|pcs|stuk\w*|kom) /
      end)

  # Pack counts such as "(36)" or "(10 boosterów)" say nothing about identity
  # (but for 18, see `half_display/1`).
  defp pack_count_regex,
    do: CompiledRegex.get(fn -> ~r/\(\s*\d{1,3}\s*(?:st\s+boosters?|[[:alpha:]]*)\s*\)/iu end)

  # Swedish "4 kort", "(4-kort)": the cards in a Gem Pack, not the 4 of "Vol. 4".
  # Other counts tell boosters apart ("Booster (6 Cards)").
  defp card_count_regex, do: CompiledRegex.get(fn -> ~r/ 4 kort / end)

  # A Japanese set is labelled "Scarlet & Violet Expansion Pack"; a bare
  # "Expansion Pack" is the 1996 set.
  defp expansion_label_regex,
    do: CompiledRegex.get(fn -> ~r/\b(scarlet\s*(?:&|and)\s*violet\W+)expansion pack\b/iu end)

  defp line_break_regex, do: CompiledRegex.get(fn -> ~r/<br\s*\/?>/i end)
  @collection_words MapSet.new(~w(box collection))
  defp usa_regex, do: CompiledRegex.get(fn -> ~r/\busa\b/i end)
  defp case_units_regex, do: CompiledRegex.get(fn -> ~r/\A\d{1,2}\z/ end)
  defp digit_letter_regex, do: CompiledRegex.get(fn -> ~r/(\d)([a-z])/ end)
  defp letter_digit_regex, do: CompiledRegex.get(fn -> ~r/([a-z])(\d)/ end)
  defp diacritic_regex, do: CompiledRegex.get(fn -> ~r/\p{Mn}/u end)
  defp non_word_regex, do: CompiledRegex.get(fn -> ~r/[^a-z0-9]+/ end)

  defstruct entries: [],
            by_rare_token: %{},
            by_rare_pair: %{},
            by_token: %{},
            known_tokens: MapSet.new(),
            sets: [],
            set_phrases: [],
            form_pairs: %{},
            eans: %{},
            by_id: %{}

  @type t :: %__MODULE__{}
  @type product :: %{
          required(:id) => term(),
          required(:name) => String.t(),
          optional(:set_name) => String.t() | nil,
          optional(:edition) => atom(),
          optional(:kind) => atom()
        }
  @type result :: {:matched, term()} | :unmatched | :ambiguous | {:excluded, String.t()}

  @doc """
  Builds a match index over products. `eans` maps a known EAN to its
  product id.

  With an `edition`, the index holds only products of that edition (and only
  the EANs of those): for a shop selling that edition alone
  (`TcgCheap.Sealed.Shop`), where an offer can be nothing else and the title
  needs no language word (the products' own "JP" may stay out of a title), so a
  set sold in two editions under one name no longer has a namesake to be
  ambiguous with.
  """
  @spec index([product()], %{String.t() => term()}, atom() | nil) :: t()
  def index(products, eans \\ %{}, edition \\ nil)

  def index(products, eans, edition) when is_atom(edition) and edition != nil do
    products = Enum.filter(products, &(Map.get(&1, :edition) == edition))
    ids = MapSet.new(products, & &1.id)
    eans = Map.filter(eans, fn {_ean, id} -> MapSet.member?(ids, id) end)
    build(products, eans, List.wrap(Map.get(@edition_words, edition)))
  end

  def index(products, eans, nil), do: build(products, eans, [])

  defp build(products, eans, shop_stated) do
    entries =
      for product <- products,
          {code, name} = Editions.chinese_code(product.name) || {"", product.name},
          {sch, name_tokens} = name |> product_tokens() |> Enum.split_with(&(&1 == "sch")),
          tokens = MapSet.new(name_tokens),
          MapSet.size(tokens) >= 2,
          do: %{
            id: product.id,
            tokens: tokens,
            size: MapSet.size(tokens),
            ex_count: ex_count(name_tokens),
            omissible:
              shop_stated
              |> Enum.reduce(set_ex(product, name_tokens), &MapSet.put(&2, &1))
              |> MapSet.union(wcd_player(name)),
            meets: meets(product, name_tokens, single_blister?(name_tokens), sch != []),
            sch?: sch != [],
            eu_version?:
              Regex.match?(CompiledRegex.get(fn -> ~r/\bEU Version\b/i end), product.name),
            code_tokens: MapSet.new(tokens(code)),
            set_tokens: MapSet.new(tokens(Map.get(product, :set_name) || "")),
            kind: Map.get(product, :kind),
            single?: Map.get(product, :kind) == :booster or single_blister?(name_tokens),
            marks: marks_in(product.name),
            form_pairs: form_pairs(name_tokens)
          }

    entries = meet_slim(entries)

    frequency = entries |> Enum.flat_map(&MapSet.to_list(&1.tokens)) |> Enum.frequencies()

    # A token a title may leave out (`set_ex/2`) cannot be what reaches a product.
    rarest = fn entry ->
      entry.tokens
      |> MapSet.difference(entry.omissible)
      |> Enum.sort_by(&{Map.fetch!(frequency, &1), &1})
    end

    by_rare_token = Enum.group_by(entries, &hd(rarest.(&1)))

    # A title may lack one name token (see `unique_variant/4`), possibly the
    # rarest, so the second rarest reaches those products too.
    by_rare_pair =
      for entry <- entries, token <- Enum.take(rarest.(entry), 2), reduce: %{} do
        acc -> Map.update(acc, token, [entry], &[entry | &1])
      end

    # A set code's words are still words some product name uses (`unique_variant/4`).
    known_tokens =
      entries
      |> Enum.flat_map(&MapSet.to_list(MapSet.union(&1.tokens, &1.code_tokens)))
      |> MapSet.new()

    set_phrases =
      products
      |> Enum.map(&Map.get(&1, :set_name))
      |> Enum.reject(&is_nil/1)
      |> Enum.map(&tokens/1)
      |> Enum.reject(&(&1 == [] or Enum.join(&1, " ") in @series))
      |> Enum.uniq()

    sets = Enum.map(set_phrases, &MapSet.new/1)

    %__MODULE__{
      entries: entries,
      form_pairs:
        for(entry <- entries, pair <- entry.form_pairs, do: {pair, entry})
        |> Enum.group_by(&elem(&1, 0), &elem(&1, 1)),
      by_rare_token: by_rare_token,
      by_rare_pair: by_rare_pair,
      by_token: by_token(entries),
      known_tokens: known_tokens,
      sets: sets,
      set_phrases: set_phrases,
      eans: eans,
      by_id: Map.new(entries, &{&1.id, &1})
    }
  end

  @doc """
  One index per edition of `editions` (nil for every product), over the same
  products and EANs, for callers matching offers of shops with different
  editions (`Shops.edition/1`).
  """
  @spec indexes([product()], %{String.t() => term()}, [atom() | nil]) :: %{atom() => t()}
  def indexes(products, eans, editions),
    do: Map.new(Enum.uniq(editions), &{&1, index(products, eans, &1)})

  # The edition tokens `tokens/1` makes of a title.
  @title_editions MapSet.new(~w(jp jpcode korean chinese sch tch thai indonesian german french
                       italian spanish portuguese english))

  # The editions a photo's file name may add: shops name a photo after what it
  # shows ("30th-celebration-chn-booster.png") even when the title forgets to
  # say it. Not European languages nor English: a photo of those is often
  # borrowed from the publisher's English page.
  @photo_editions MapSet.new(~w(jp korean chinese sch tch thai indonesian))

  @doc """
  The edition words a title gains from its offer's photo: the Asian editions
  its file name names, read as a title is (`tokens/1`: "chn", "japonski",
  "kinai"…), when the title states no edition itself; else none. Only the
  file name's words of letters count: one mixing digits and letters is an id
  ("71cN8wQkJpL"), whose pieces would read as a "cn".
  """
  @spec photo_editions(map()) :: [String.t()]
  def photo_editions(%{title: title} = offer) do
    with url when is_binary(url) <- Map.get(offer, :image_url),
         false <- Enum.any?(tokens(title), &MapSet.member?(@title_editions, &1)),
         name = (URI.parse(url).path || "") |> URI.decode() |> Path.basename() |> Path.rootname(),
         true <- String.valid?(name) do
      name
      |> String.split(CompiledRegex.get(fn -> ~r/[^\p{L}\p{N}]+/u end), trim: true)
      |> Enum.filter(&String.match?(&1, CompiledRegex.get(fn -> ~r/\A\p{L}+\z/u end)))
      |> Enum.join(" ")
      |> tokens()
      |> Enum.filter(&MapSet.member?(@photo_editions, &1))
      |> Enum.uniq()
    else
      _ -> []
    end
  end

  # A multiplication sign outside brackets beside a number is an "x" ("18× Booster",
  # "Booster×6"; not "Yu Nagaba × Pokémon Card Game"): the multiplier of
  # `multiples_regex/0`. In brackets ("(×10)", "(36×)") it states what a display
  # holds and stays a separator.
  defp read_multiplication_signs(title) do
    String.replace(
      title,
      CompiledRegex.get(fn -> ~r/[\[(][^\[\]()]*[\])]|(?<=\d)\s*×|×(?=\s*\d)/u end),
      fn
        "[" <> _ = bracket -> bracket
        "(" <> _ = bracket -> bracket
        _sign -> " x "
      end
    )
  end

  # The title as matching reads it: without a trailing shop condition label
  # ("– New"), with the photo's edition words.
  defp matched_title(offer) do
    title = condition_stripped_title(offer)

    case photo_editions(offer) do
      [] -> title
      words -> Enum.join([title | words], " ")
    end
  end

  # The offer's own title without a trailing condition label and without the
  # words a photo may add: what the extra-item check reads.
  defp condition_stripped_title(offer) do
    offer.title
    |> String.replace(line_break_regex(), " ")
    |> read_multiplication_signs()
    |> without_condition_label()
  end

  @doc "Matches an offer (`:title`, optional `:ean` and `:image_url`) against an index."
  @spec match(map(), t()) :: result()
  def match(%{title: title} = offer, %__MODULE__{} = index) when is_binary(title) do
    title = matched_title(offer)

    case exclusion(title, index.set_phrases) do
      nil ->
        case title_veto(title) do
          nil -> match_title(offer, title, index)
          _veto -> :unmatched
        end

      reason ->
        {:excluded, reason}
    end
  end

  defp match_title(offer, title, index) do
    packs? = Regex.match?(packs_regex(), title)
    offer_tokens = offer_tokens(title, index.sets, packs?)

    # The sets the title names are read before a leading series is dropped
    # (`strip_series/2`): "Scarlet & Violet 151" names that set, not only the
    # shorter "151". A known EAN of a set those longer sets hold is no EAN at
    # all, so it cannot bring back the product the title refused.
    shadow = shadow_sets(tokens(title), index.set_phrases)
    ean_id = Map.get(index.eans, Map.get(offer, :ean) || "")
    ean_id = if shadowed_ean?(ean_id, index, shadow), do: nil, else: ean_id

    by_title = best_by_title(title, offer_tokens, index, packs?, shadow)

    ean_id
    |> ean_or_title(by_title, offer_tokens, index, packs?)
    |> without_extra_item(condition_stripped_title(offer), index)
    |> only_stated_printing(title, index)
    |> without_refusal(title, offer_tokens, index)
  end

  # A title naming the printing ("American Version") or the packaging
  # ("Cardboard Packaging") sells only a product named so, whether the match
  # came from the title or from a known EAN; with no such product, the offer
  # stays unmatched, as on origin/main.
  defp only_stated_printing({:matched, id} = result, title, index) do
    stated = stated_printing(title)

    if MapSet.size(stated) == 0 do
      result
    else
      with {:ok, entry} <- Map.fetch(index.by_id, id),
           true <- printing_fits?(entry, stated) do
        result
      else
        _ -> :unmatched
      end
    end
  end

  defp only_stated_printing(result, _title, _index), do: result

  # The refusals a matched product carries, read against the product's own name
  # rather than the title's words alone: what `explain/3` reports on a candidate.
  #
  # A title adding a promo card to one booster ("… Booster Pack + Promo Card",
  # "… Booster with Promo") sells more than the sealed pack, which holds no
  # promo; a product named promo ("… Promo Pack", "… Promos: 2020 Event
  # Organizer Trainer's Pack") answers for the title's word, and a blister's
  # promo card is its own. A title selling a code sells the code, not the single
  # booster it names, while a box, bundle or tin that says it includes a code
  # card is still that product. A title marked with another edition's code ("-
  # FR", "Booster IT") sells that print, unless the product's name carries the
  # mark or the title names English too ("DE/EN"). A title naming a container
  # over a smaller product ("Boosterbox Case" for a box, "Mini Tin Display" over
  # one tin) sells the container, which the catalogue may hold no product for. A
  # blister sold as a random variant is not one variant's (`random_variant?/3`).
  defp without_refusal({:matched, id} = result, title, offer_tokens, index) do
    case Map.fetch(index.by_id, id) do
      {:ok, entry} -> if refusal(title, entry, offer_tokens), do: :unmatched, else: result
      :error -> result
    end
  end

  defp without_refusal(result, _title, _offer_tokens, _index), do: result

  defp refusal(title, entry, offer_tokens) do
    cond do
      added_promo?(title, entry) -> "added promo"
      digital_code?(title, entry) -> "digital code"
      other_edition?(title, entry) -> "other edition"
      container_excess?(offer_tokens, entry) -> "container"
      random_variant?(title, entry, offer_tokens) -> "random variant"
      true -> nil
    end
  end

  # "Checklane Blister MIX" and "3-Pack Blister – Psyduck/Golduck (wysyłka
  # losowa)" leave the variant open, though its variants may share a barcode. A
  # booster's or a display's "mix" is only of arts.
  defp random_variant?(title, %{kind: :blister} = entry, offer_tokens) do
    Regex.match?(CompiledRegex.get(fn -> ~r/\b(?:mix|random|losow\w*)\b/ end), normalize(title)) and
      (Regex.match?(CompiledRegex.get(fn -> ~r/\p{L}\s*\/\s*\p{L}/u end), title) or
         entry.tokens
         |> MapSet.difference(MapSet.new(offer_tokens))
         |> MapSet.difference(@omissible)
         |> Enum.any?(&variant_token?(&1, entry)))
  end

  defp random_variant?(_title, _entry, _offer_tokens), do: false

  defp added_promo?(title, entry) do
    Map.get(entry, :kind) == :booster and not promo_named?(entry) and promo_added?(title)
  end

  defp promo_named?(entry),
    do: MapSet.member?(entry.tokens, "promo") or MapSet.member?(entry.tokens, "promos")

  # An extra item joined to the unit ("+ Promo Card", "with Promo", "plus a
  # promo", "+ karta promo").
  defp promo_added?(title) do
    Regex.match?(promo_addition_regex(), String.downcase(title))
  end

  defp promo_addition_regex do
    CompiledRegex.get(fn ->
      ~r/(?:\+\s*|(?:^| )(?:with|plus|including|includes) )(?:\p{L}+\s+){0,2}(?:promos?|promocyjn\p{L}+)(?!\p{L})/iu
    end)
  end

  # Only a single booster is the whole product a code is sold for: a title
  # naming a code that reached a box, bundle or tin sells that product's code.
  defp digital_code?(title, entry),
    do: Map.get(entry, :kind) == :booster and digital_code(title) != nil

  # The product's own name carries the mark only as the same upper-case word
  # ("McDonald's Collection 2018 FR Booster"), never as an ordinary word a
  # lower-cased token hides ("It's Mimikyu Special Box" holds "it", not "IT").
  defp other_edition?(title, entry) do
    case foreign_edition(title) do
      nil -> false
      mark -> not english_choice?(title) and not MapSet.member?(entry.marks, mark)
    end
  end

  # A title naming the English print as one of two choices ("Booster Pack
  # DE/EN", "FR/EN"): the mark alone then names no single other print.
  defp english_choice?(title), do: Regex.match?(english_choice_regex(), title)

  defp english_choice_regex do
    CompiledRegex.get(fn ->
      marks = Enum.join(@foreign_marks, "|")

      Regex.compile!(
        "(?<![\\p{L}\\p{N}])(?:#{marks})\\s*\\/\\s*(?:EN|ANG)(?![\\p{L}\\p{N}])" <>
          "|(?<![\\p{L}\\p{N}])(?:EN|ANG)\\s*\\/\\s*(?:#{marks})(?![\\p{L}\\p{N}])",
        "u"
      )
    end)
  end

  # A product named as the printing or packaging the title states outright.
  defp printing_fits?(entry, stated), do: MapSet.subset?(stated, entry.tokens)

  defp stated_printing(title) do
    normalized = " " <> normalize(title) <> " "

    for {phrase, tokens} <- @stated_printings,
        String.contains?(normalized, " " <> phrase <> " "),
        token <- tokens,
        into: MapSet.new(),
        do: token
  end

  # A title whose product is followed by an extra item ("…: Herní deska") does
  # not sell the product, however its EAN or the rest of its words read. An EAN
  # may name a product the index leaves out (a name of fewer than two tokens),
  # which no title can name in full: it stays a match.
  defp without_extra_item({:matched, id} = result, title, index) do
    case Map.fetch(index.by_id, id) do
      {:ok, entry} ->
        if extra_item_after_name?(title, entry, index.known_tokens),
          do: :unmatched,
          else: result

      :error ->
        result
    end
  end

  defp without_extra_item(result, _title, _index), do: result

  # Shops reuse one product's EAN for another: a single booster under its
  # display's barcode ("Delta Reign – Booster pack" with the Booster Box's), a
  # tin, blister or box of one Pokémon under its sibling's ("Mega Charizard X ex
  # Tin" with the Mega Clefable ex Tin's). A known EAN wins over the title
  # unless the title matches another product and contradicts the EAN's one; a
  # title that matches nothing, or a product left out of the index, leaves the
  # EAN standing.
  defp ean_or_title(nil, by_title, _offer_tokens, _index, _packs?), do: by_title

  defp ean_or_title(ean_id, {:matched, title_id} = by_title, offer_tokens, index, packs?)
       when title_id != ean_id do
    case Map.fetch(index.by_id, ean_id) do
      {:ok, ean_entry} ->
        title_entry = Map.fetch!(index.by_id, title_id)

        if contradicts?(MapSet.new(offer_tokens), ean_entry, title_entry, packs?),
          do: by_title,
          else: {:matched, ean_id}

      :error ->
        {:matched, ean_id}
    end
  end

  defp ean_or_title(ean_id, {:matched, ean_id} = by_title, _offer_tokens, _index, _packs?),
    do: by_title

  # Nothing else fits the title, so the EAN stands, unless the title states an
  # edition or the anniversary set the EAN's product is not (`marks_conflict?/2`),
  # counts pieces without naming the EAN's product in full: "Booster 10 ks"
  # sold under its Booster Box's barcode is the booster, which the count made
  # miss, not the box (`counted_unnamed?/2`), or names another unit count than
  # the EAN's: "3-Pack Blister" under its Booster Box's barcode is the blister
  # and a plain booster under it is the booster (`names_unstated_size?/2`), a
  # whole display ("Cały Box") under one blister's barcode is the display, not
  # one blister (`packs_up?/2`). The same size check decides a known EAN
  # against a title that matched another product (`contradicts?/4`); applied to
  # a title that matched no product, an EAN learned from a manual assignment
  # cannot overrule the unit the title states.
  defp ean_or_title(ean_id, by_title, offer_tokens, index, _packs?) do
    offer_set = MapSet.new(offer_tokens)

    with {:ok, ean_entry} <- Map.fetch(index.by_id, ean_id),
         true <-
           marks_conflict?(offer_tokens, ean_entry) or
             counted_unnamed?(offer_tokens, ean_entry) or
             names_unstated_size?(ean_entry, offer_set) or
             packs_up?(ean_entry, offer_set) do
      by_title
    else
      _ -> {:matched, ean_id}
    end
  end

  # A title naming a box, case, display or bundle where the EAN's product is a
  # single booster or blister sells a display of them, not one: "Mega
  # Evolution – 3-Pack Blister – Cały Box" is the whole box.
  defp packs_up?(ean_entry, offer_set) do
    ean_entry.kind in [:booster, :blister] and
      not MapSet.disjoint?(
        MapSet.difference(offer_set, MapSet.union(ean_entry.tokens, ean_entry.meets)),
        @sizes
      )
  end

  # A title that names a product in full and then adds, after a colon, an item
  # of its own line sells something else: "Pokémon Trading Card Game Classic:
  # Herní deska" is the line's game board, not the set. Two words the catalogue
  # does not know name an item; a single one may be anything, and a shop's note
  # after the product ("…: Preorder", "…: anglická verzia", "…: cena za 1
  # szt.", "…: (36 boosterów)", "…: losowa grafika") only says how it is sold.
  # So the words left after the product's name and the catalogue's vocabulary
  # must number at least two and carry no count, and the text must not be a
  # pre-order or count note the matcher already reads as noise. A title that
  # names another catalogue product after the colon ("…: Blastoise & Suicune ex
  # Deck") keeps its match, and one that is not valid UTF-8 is left alone.
  defp extra_item_after_name?(title, entry, known_tokens) do
    if String.valid?(title) do
      parts = String.split(title, ":")

      length(parts) > 1 and
        Enum.any?(1..(length(parts) - 1), fn split ->
          {before, extra} = Enum.split(parts, split)
          before = before |> Enum.join(" ") |> tokens() |> MapSet.new()
          suffix = Enum.join(extra, " ")

          names_product? = MapSet.subset?(entry.tokens, before)

          unknown =
            suffix
            |> tokens()
            |> MapSet.new()
            |> MapSet.difference(entry.tokens)
            |> MapSet.difference(entry.meets)
            |> MapSet.difference(entry.code_tokens)
            |> MapSet.difference(known_tokens)

          names_product? and MapSet.size(unknown) > 1 and not note?(suffix, unknown)
        end)
    else
      false
    end
  end

  # A suffix that says how the product is sold names no item: a pre-order, a
  # piece count or a purchase limit ("1 szt.", "(36 boosterów)", "Limit 1/os"),
  # or an unknown word that is a number (a date, a price, a count).
  defp note?(suffix, unknown) do
    normalized = " " <> normalize(suffix) <> " "

    Regex.match?(preorder_regex(), normalized) or
      Enum.any?(unknown, &Regex.match?(~r/\A\d+\z/, &1)) or
      Regex.match?(packs_regex(), suffix) or
      Enum.any?(
        [single_item_regex(), multiples_regex(), piece_count_regex(), purchase_limit_regex()],
        &Regex.match?(&1, normalized)
      )
  end

  # A title with a piece count (`multiple_items/2`) that does not name every word of
  # the barcode's product (but those a title may leave out).
  defp counted_unnamed?(offer_tokens, entry) do
    offer_set = MapSet.new(offer_tokens)

    not MapSet.disjoint?(offer_set, @counts) and
      not (entry.tokens |> MapSet.difference(entry.omissible) |> MapSet.subset?(offer_set))
  end

  # An explicit edition word or "30th" of the title that the product neither
  # names, meets nor has in its set's name: "Booster Korean" is no English booster, "Celebrations 30th
  # …" no 2021 product. Missing words are no conflict.
  defp marks_conflict?(offer_tokens, entry) do
    offer_set = MapSet.new(offer_tokens)

    offer_set
    |> MapSet.intersection(@marks)
    |> MapSet.difference(
      MapSet.union(MapSet.union(named_tokens(entry, offer_tokens), entry.meets), entry.set_tokens)
    )
    |> MapSet.size() > 0
  end

  # The name tokens that answer for a title's words. A mark of `@name_marks` in
  # a name answers only when the title names at least half of the product's other
  # name words and says the mark once: "Japanese Gift Box" or the name plus
  # "(Japanese)" is a foreign edition's word, not the deck's.
  defp named_tokens(entry, offer_tokens) do
    marks = MapSet.intersection(entry.tokens, @name_marks)
    rest = MapSet.difference(entry.tokens, marks)

    shared = rest |> MapSet.intersection(MapSet.new(offer_tokens)) |> MapSet.size()
    named? = shared * 2 >= MapSet.size(rest)

    once? = Enum.all?(marks, &(Enum.count(offer_tokens, fn token -> token == &1 end) == 1))

    if named? and once?, do: entry.tokens, else: rest
  end

  @doc "The matched product id, or nil."
  @spec product_id(map(), t()) :: term() | nil
  def product_id(offer, index) do
    case match(offer, index) do
      {:matched, id} -> id
      _ -> nil
    end
  end

  @doc ~s{Whether a title sells a pre-order ("Przedsprzedaż", "Preorder"…).}
  @spec preorder_title?(String.t()) :: boolean()
  def preorder_title?(title), do: Regex.match?(preorder_regex(), normalize(title))

  @doc "Whether a title is excluded outright (bundle of many, accessory…)."
  @spec excluded?(String.t()) :: boolean()
  def excluded?(title), do: exclusion(title) != nil

  @doc """
  Whether a title names a kind of sealed product (booster, box, tin, ETB,
  collection, …). Feeds without curated sealed categories use it to keep
  singles and accessories out; matching still decides what the offer is.
  """
  @spec sealed_title?(String.t()) :: boolean()
  def sealed_title?(title), do: title |> tokens() |> Enum.any?(&(&1 in @sealed_words))

  @doc """
  Why `match/2` decides what it does for an offer (`:title`, optional `:ean`),
  without changing it. Returns

    * `:result` – exactly what `match/2` returns;
    * `:photo_editions` – the edition words the title gains from the offer's
      photo (`photo_editions/1`), read with the title below;
    * `:normalized` – the normalized title;
    * `:exclusion` – the exclusion phrase or rule that rejects the title, or nil;
    * `:ean_product_id` – the product identified by the known EAN, or nil
      (it wins over the title when not excluded, unless the title matches
      another product and contradicts this one);
    * `:tokens` – the title tokens compared with product names, after pack
      counts and a leading series are removed and "1 Pack Blister" follows
      "Checklane" in a title that neither says "Premium" nor counts packs;
    * `:qualifiers` – the title tokens a matching product name must contain;
    * `:max_unexplained` – how many title tokens may be absent from a name; each
      candidate's own limit is `:max_unexplained` too (0 for a product that
      answers for the title's "box" or "collection", see `max_unexplained/2`);
    * `:candidates` – up to `limit` indexed products sharing the most tokens
      with the title, qualifying ones first (most specific first), each with
      `:id`, its name `:tokens`, `:missing` (name tokens absent from the
      title, but for its set's "ex" a title may leave out),
      `:missing_qualifiers` (title qualifiers absent from the name),
      `:unexplained` (title tokens absent from the name), `:code_tokens` (the
      words of its leading Chinese set code, which a title may name but need
      not), `:meets` (qualifiers it meets without naming them: its language,
      "pack" for a single booster, "checklane" for a 1-Pack Blister, "slim"
      for a product sold in a Jumbo version too, "sch" for one named
      "S-Ch", "half" for the 18-booster box, "box" or "collection" for a
      collection product), `:edition_named?` (false when such a product's title says
      neither "Chinese" nor its set code), `:missing_printing` (the US-version or
      sleeved words an explicit "American Version" or "Cardboard Packaging" title
      states and the name lacks), `:shadowed?` (the title names a set whose name
      holds the product's, "Prismatic Evolutions" over "Evolutions"),
      `:shadowed_by` (that longer set's words, or nil), `:refusal` (why the
      product itself refuses the title: "added promo", "digital code", "other
      edition" or "container", or nil), `:vetoed?` (a refusal is there) and
      `:qualifies?`.

  Products whose names reduce to fewer than two tokens are not indexed and
  never match.
  """
  @spec explain(map(), t(), pos_integer()) :: map()
  def explain(%{title: title} = offer, %__MODULE__{} = index, limit \\ 5) when is_binary(title) do
    title = matched_title(offer)
    packs? = Regex.match?(packs_regex(), title)
    offer_tokens = offer_tokens(title, index.sets, packs?)
    offer_set = MapSet.new(offer_tokens)
    qualifiers = MapSet.intersection(offer_set, @qualifiers)
    forms = offer_forms(offer_tokens, qualifiers, packs?, index)
    shadow = shadow_sets(tokens(title), index.set_phrases)
    stated = stated_printing(title)
    veto = title_veto(title)

    context = %{
      title: title,
      offer_tokens: offer_tokens,
      offer_set: offer_set,
      qualifiers: qualifiers,
      packs?: packs?,
      forms: forms,
      stated: stated,
      shadow: shadow
    }

    candidates =
      for entry <- index.entries,
          shared = MapSet.size(MapSet.intersection(entry.tokens, offer_set)),
          shared > 0 do
        {qualifies?(veto, entry, context), shared, entry}
      end
      |> Enum.sort_by(fn {fits?, shared, entry} ->
        {not fits?, -shared, entry.size - shared}
      end)
      |> Enum.take(limit)
      |> Enum.map(&candidate_explanation(&1, context))

    normalized = normalize(title)

    %{
      result: match(offer, index),
      veto: veto,
      photo_editions: photo_editions(offer),
      normalized: normalized,
      exclusion: exclusion(title, index.set_phrases),
      ean_product_id: Map.get(index.eans, Map.get(offer, :ean) || ""),
      tokens: Enum.uniq(offer_tokens),
      qualifiers: Enum.sort(qualifiers),
      max_unexplained: @max_unexplained,
      candidates: candidates
    }
  end

  # Whether a candidate answers the title: it names what the title names and
  # nothing more, its form and printing fit, and no refusal reaches it. A title
  # vetoed once qualifies nothing.
  defp qualifies?(nil, entry, context) do
    candidate?(entry, context.offer_set, context.qualifiers, context.packs?) and
      form_fits?(entry, context.forms) and
      printing_fits?(entry, context.stated) and
      not shadowed?(entry, context.shadow) and
      refusal(context.title, entry, context.offer_tokens) == nil
  end

  defp qualifies?(_veto, _entry, _context), do: false

  # One candidate of `explain/3`, its refusals read against its own name.
  defp candidate_explanation({fits?, _shared, entry}, context) do
    refusal_reason = refusal(context.title, entry, context.offer_tokens)

    %{
      id: entry.id,
      tokens: Enum.sort(entry.tokens),
      missing:
        entry.tokens
        |> MapSet.difference(context.offer_set)
        |> MapSet.difference(entry.omissible)
        |> Enum.sort(),
      missing_qualifiers:
        context.qualifiers
        |> MapSet.difference(MapSet.union(entry.tokens, entry.meets))
        |> Enum.sort(),
      unexplained: context.offer_set |> unexplained(entry) |> Enum.sort(),
      code_tokens: Enum.sort(entry.code_tokens),
      max_unexplained: max_unexplained(entry, context.qualifiers),
      meets: Enum.sort(entry.meets),
      edition_named?: edition_named?(entry, context.offer_set),
      missing_forms:
        for(
          {form, word} <- context.forms,
          word in entry.tokens,
          form not in entry.tokens,
          do: form
        )
        |> Enum.sort(),
      missing_printing: context.stated |> MapSet.difference(entry.tokens) |> Enum.sort(),
      shadowed?: shadowed?(entry, context.shadow),
      shadowed_by: shadowing_set(entry, context.shadow),
      refusal: refusal_reason,
      vetoed?: refusal_reason != nil,
      qualifies?: fits?
    }
  end

  # A leading series that is part of the product's name ("Sword & Shield
  # Ultra-Premium Collection: Zacian & Zamazenta") is read once more with the
  # series kept when the title matched nothing without it. Only a product the
  # title names in full takes it: "Scarlet & Violet Shrouded Fable Booster
  # Bundle" is not the series' own Booster Bundle.
  defp best_by_title(title, offer_tokens, index, packs?, shadow) do
    case best_or_without_usa(title, offer_tokens, index, packs?, shadow) do
      :unmatched ->
        with kept when kept != offer_tokens <- offer_tokens(title, [], packs?),
             {:matched, id} = result <- best_or_without_usa(title, kept, index, packs?, shadow),
             true <- named_in_full?(Map.fetch!(index.by_id, id), kept) do
          result
        else
          _ -> :unmatched
        end

      result ->
        result
    end
  end

  defp named_in_full?(entry, offer_tokens) do
    offer_set = MapSet.new(offer_tokens)

    entry.tokens |> MapSet.difference(entry.omissible) |> MapSet.subset?(offer_set) and
      MapSet.size(unexplained(offer_set, entry)) == 0
  end

  # A "USA" title is the "(US Version)" product (`tokens/1`). Where the
  # catalogue has none ("Zacian USA Tin"), the title is the product without it.
  defp best_or_without_usa(title, offer_tokens, index, packs?, shadow) do
    case best(offer_tokens, index, packs?, shadow) do
      :unmatched ->
        if Regex.match?(usa_regex(), title),
          do:
            without_eu_version(
              best(offer_tokens -- ["us", "version"], index, packs?, shadow),
              index
            ),
          else: :unmatched

      result ->
        result
    end
  end

  defp without_eu_version({:matched, id} = result, index) do
    if Enum.any?(index.entries, &(&1.id == id and &1.eu_version?)), do: :unmatched, else: result
  end

  defp without_eu_version(result, _index), do: result

  defp best(offer_tokens, index, packs?, shadow) do
    offer_set = MapSet.new(offer_tokens)
    qualifiers = MapSet.intersection(offer_set, @qualifiers)
    forms = offer_forms(offer_tokens, qualifiers, packs?, index)

    candidates =
      offer_set
      |> Enum.flat_map(&Map.get(index.by_rare_token, &1, []))
      |> Enum.uniq()
      |> Enum.filter(
        &(candidate?(&1, offer_set, qualifiers, packs?) and form_fits?(&1, forms) and
            not shadowed?(&1, shadow))
      )

    # A product counts the name tokens the title names, so one whose set's "ex"
    # the title leaves out (`set_ex/2`) yields to a product named in full.
    named = &MapSet.size(MapSet.intersection(&1.tokens, offer_set))

    case Enum.group_by(candidates, named) |> Enum.max_by(&elem(&1, 0), fn -> nil end) do
      nil -> unique_variant(offer_set, forms, qualifiers, index, packs?, shadow)
      {_size, [entry]} -> {:matched, entry.id}
      {_size, tie} -> fewest_unexplained(tie, offer_tokens, offer_set)
    end
  end

  # Of equally named products, the one that leaves fewer title words
  # unexplained: "Boltund V Showcase Box" is "Boltund V Showcase" (box words
  # answered for) rather than "Boltund V Box", which lacks "showcase".
  defp fewest_unexplained(tie, offer_tokens, offer_set) do
    case Enum.group_by(tie, &MapSet.size(unexplained(offer_set, &1)))
         |> Enum.min_by(&elem(&1, 0)) do
      {_count, [entry]} -> {:matched, entry.id}
      {_count, tie} -> same_ex_count(tie, offer_tokens)
    end
  end

  # Products still tied may differ only in how often they say "ex", which a set
  # of words hides: "Scarlet ex & Violet ex Special Set" and "Scarlet & Violet ex
  # Special Set". The title is the one that says it as often.
  defp same_ex_count(tie, offer_tokens) do
    count = ex_count(offer_tokens)

    case Enum.filter(tie, &(&1.ex_count == count)) do
      [entry] -> {:matched, entry.id}
      _ -> :ambiguous
    end
  end

  defp ex_count(tokens), do: Enum.count(tokens, &(&1 == "ex"))

  # Shops often leave out what tells a set's only product of its kind from
  # others: "Delta Reign 3-Pack Blister" for "Delta Reign: Seel 3-Pack Blister",
  # "30th Celebration 2-Pack" for "30th Celebration: Eevee 2-Pack Blister",
  # "Tech Sticker Lucario" for the "Lucario Tech Sticker Collection". A title
  # matches a product whose name has at most one token more, besides "blister"
  # and "collection", that is neither a kind word (so "Mini Tin" never becomes
  # "Mini Tin Display"), a word of the product's set ("Booster Bundle" never
  # becomes the 151 one), a number (a year) nor "version", when every other title word the
  # name lacks is one no product name uses (so "Blister Spritzee" never becomes
  # the Seel blister) and no other product fits the same way. A title naming
  # none of the variant ("Obsidian Flames Checklane Blister") fits as well a
  # product whose variant takes several words or a number ("Paldean Wooper",
  # "Porygon2"), which leaves it ambiguous.
  defp unique_variant(offer_set, forms, qualifiers, index, packs?, shadow) do
    offer_set
    |> Enum.flat_map(&Map.get(index.by_rare_pair, &1, []))
    |> Enum.uniq()
    |> Enum.filter(
      &(fits?(&1, offer_set, qualifiers, index.known_tokens, packs?, :variant) and
          form_fits?(&1, forms) and not shadowed?(&1, shadow))
    )
    |> case do
      [entry] ->
        if lookalike?(entry, offer_set, forms, qualifiers, index, packs?),
          do: :ambiguous,
          else: {:matched, entry.id}

      [] ->
        :unmatched

      _several ->
        :ambiguous
    end
  end

  defp lookalike?(entry, offer_set, forms, qualifiers, index, packs?) do
    names_variant? =
      entry.tokens |> MapSet.intersection(offer_set) |> Enum.any?(&variant_token?(&1, entry))

    not names_variant? and
      offer_set
      |> lookalike_candidates(index)
      |> Enum.any?(
        &(&1.id != entry.id and
            fits?(&1, offer_set, qualifiers, index.known_tokens, packs?, :any) and
            form_fits?(&1, forms))
      )
  end

  # A product that fits a title names each of its words some product name
  # uses, but for the qualifiers it meets, so the rarest such word reaches it.
  defp lookalike_candidates(offer_set, index) do
    offer_set
    |> Enum.filter(
      &(MapSet.member?(index.known_tokens, &1) and not MapSet.member?(@qualifiers, &1))
    )
    |> Enum.map(&Map.fetch!(index.by_token, &1))
    |> Enum.min_by(&length/1, fn -> index.entries end)
  end

  defp fits?(entry, offer_set, qualifiers, known_tokens, packs?, omits) do
    unexplained = unexplained(offer_set, entry)

    omits?(omits, entry, MapSet.difference(entry.tokens, offer_set)) and
      not (packs? and entry.single?) and
      MapSet.subset?(qualifiers, MapSet.union(entry.tokens, entry.meets)) and
      MapSet.size(unexplained) <= max_unexplained(entry, qualifiers) and
      MapSet.disjoint?(unexplained, known_tokens) and
      checklane_fits?(entry, offer_set, unexplained) and
      edition_named?(entry, offer_set) and not us_for_eu?(entry, offer_set)
  end

  # The name tokens a title lacks: omissible kind words and, for `:variant`,
  # at most one other token that is neither a kind word, a set word, a number
  # nor "version"; for `:any`, any others but kind and set words.
  defp omits?(:variant, entry, missing) do
    case missing |> MapSet.difference(@omissible) |> MapSet.to_list() do
      [] -> MapSet.size(missing) > 0
      [token] -> variant_token?(token, entry)
      _more -> false
    end
  end

  defp omits?(:any, entry, missing) do
    MapSet.size(missing) > 0 and
      missing
      |> MapSet.difference(@omissible)
      |> Enum.all?(
        &(not MapSet.member?(@qualifiers, &1) and not MapSet.member?(entry.set_tokens, &1))
      )
  end

  # "Version" tells printings of one product apart ("Zarude 2-Pack Blister
  # Version 1" and "Version 2"), so a title must name it.
  defp variant_token?(token, entry) do
    token != "version" and not MapSet.member?(@qualifiers, token) and
      not MapSet.member?(entry.set_tokens, token) and
      not String.match?(token, CompiledRegex.get(fn -> ~r/\A\d+\z/ end))
  end

  # A "USA" title never is a product named "(EU Version)", whose marker the
  # synonyms erase from its tokens.
  defp us_for_eu?(entry, offer_set),
    do: entry.eu_version? and "us" in offer_set and "version" in offer_set

  defp candidate?(entry, offer_set, qualifiers, packs?) do
    kind_fits?(entry, qualifiers, packs?) and not us_for_eu?(entry, offer_set) and
      entry.tokens |> MapSet.difference(entry.omissible) |> MapSet.subset?(offer_set) and
      MapSet.size(unexplained(offer_set, entry)) <= max_unexplained(entry, qualifiers) and
      checklane_fits?(entry, offer_set, unexplained(offer_set, entry)) and
      edition_named?(entry, offer_set) and not us_for_eu?(entry, offer_set)
  end

  # A set whose name holds another's with words added ("Prismatic Evolutions"
  # over "Evolutions", "Base Set 2" over "Base Set", "Team Rocket Returns" over
  # "Team Rocket"), named in the title in that order, is the set the offer is
  # from: the shorter set's product no longer qualifies, however it spells the
  # shared words. The phrase must appear whole and in order, so "Evolutions
  # Booster Box – Prismatic art sleeve" stays the Evolutions one, and a title
  # naming both sets as items is excluded before matching.
  defp shadow_sets(offer_tokens, set_phrases) do
    for phrase <- set_phrases,
        phrase_in?(offer_tokens, phrase),
        do: phrase
  end

  defp phrase_in?([_ | rest] = tokens, phrase),
    do: List.starts_with?(tokens, phrase) or phrase_in?(rest, phrase)

  defp phrase_in?([], _phrase), do: false

  # The longer set whose name holds the product's ("Prismatic Evolutions" over
  # "Evolutions"), or nil: the product is of that set, not the one the title
  # names. `explain/3` reports it for the candidate.
  defp shadowing_set(entry, shadow) do
    if MapSet.size(entry.set_tokens) == 0 do
      nil
    else
      Enum.find(shadow, fn set ->
        set = MapSet.new(set)

        MapSet.size(set) > MapSet.size(entry.set_tokens) and
          MapSet.subset?(entry.set_tokens, set)
      end)
    end
  end

  defp shadowed?(entry, shadow), do: shadowing_set(entry, shadow) != nil

  # A known EAN of a product the title's longer set shadows is no EAN: the
  # title names another set, and the EAN must not bring the shorter one back.
  defp shadowed_ean?(nil, _index, _shadow), do: false

  defp shadowed_ean?(ean_id, index, shadow) do
    case Map.fetch(index.by_id, ean_id) do
      {:ok, entry} -> shadowed?(entry, shadow)
      :error -> false
    end
  end

  # The title names a container word over the product's kind that the product's
  # own name does not answer for ("Mini Tin Display" over one tin, "Display -
  # Full Case" over the display alone): the container is what it sells. The
  # product's `meets` count as named, so a collection's "Box" answers for the
  # title's "Box", and a synonym that repeats a word ("Booster Display Box" ->
  # "Booster Box Box") stays one container.
  defp container_excess?(offer_tokens, entry) do
    extra =
      offer_tokens
      |> MapSet.new()
      |> MapSet.difference(MapSet.union(entry.tokens, entry.meets))

    Enum.any?(@containers, fn {word, kinds} ->
      MapSet.member?(extra, word) and (kinds == :any or entry.kind in kinds)
    end)
  end

  # A product that answers for the title's "box" or "collection" without
  # naming it (`collection_word?/3`) accounts for every title word: "Reshiram &
  # Charizard GX Premium Collection Box" is not the Charizard GX one.
  defp max_unexplained(entry, qualifiers) do
    if qualifiers |> MapSet.intersection(@collection_words) |> MapSet.subset?(entry.tokens),
      do: @max_unexplained,
      else: 0
  end

  # The title contradicts the EAN's product when that product does not fit the
  # title's kind or language words or its pack count, or when the product the
  # title matches has a word the title names and the EAN's product lacks
  # (another Pokémon, set or edition), or when the EAN's product names a size
  # the title leaves out (`names_unstated_size?/2`). A title that otherwise only
  # leaves words out, such as "30th Celebration Booster (CHI)" for the
  # Simplified Chinese booster, does not contradict it.
  defp contradicts?(offer_set, ean_entry, title_entry, packs?) do
    qualifiers = MapSet.intersection(offer_set, @qualifiers)

    ean_words =
      ean_entry.tokens |> MapSet.union(ean_entry.meets) |> MapSet.union(ean_entry.code_tokens)

    not kind_fits?(ean_entry, qualifiers, packs?) or
      names_unstated_size?(ean_entry, offer_set) or
      title_entry.tokens
      |> MapSet.intersection(offer_set)
      |> MapSet.difference(ean_words)
      |> Enum.any?()
  end

  # The EAN's product names a size ("box", "case", "display", "bundle") the title
  # does not: a single booster sold under its Booster Box's barcode says
  # "Booster", and a Booster Box is no case or bundle of the same set.
  defp names_unstated_size?(ean_entry, offer_set),
    do: not MapSet.disjoint?(MapSet.difference(ean_entry.tokens, offer_set), @sizes)

  # The title's kind and language words fit the product: it names or meets
  # every qualifier, and a title counting packs is not a single one.
  defp kind_fits?(entry, qualifiers, packs?) do
    not (packs? and entry.single?) and
      MapSet.subset?(qualifiers, MapSet.union(entry.tokens, entry.meets))
  end

  # The (form, Pokémon) pairs of a token list: "mega" comes before its Pokémon,
  # the other forms after it ({"mega", "dragonite"}, {"ex", "dragonite"}).
  defp form_pairs(tokens) do
    for [a, b] <- Enum.chunk_every(tokens, 2, 1, :discard),
        pair <- [if(a == "mega", do: {a, b}), if(b in @forms and b != "mega", do: {b, a})],
        pair != nil,
        into: MapSet.new(),
        do: pair
  end

  # The form pairs a title names that a product of its kind names too: the
  # Evolutions Elite Trainer Box "(Blastoise)" is the "Mega Blastoise" one,
  # whatever "Mega Blastoise Pin" blisters exist.
  defp offer_forms(offer_tokens, qualifiers, packs?, index) do
    for pair <- form_pairs(offer_tokens),
        Enum.any?(Map.get(index.form_pairs, pair, []), &kind_fits?(&1, qualifiers, packs?)),
        do: pair
  end

  # A product that names the word of a pair without its form is another product.
  defp form_fits?(entry, offer_forms),
    do:
      Enum.all?(offer_forms, fn {form, word} ->
        form in entry.tokens or word not in entry.tokens
      end)

  # A name's "S-Ch" (or "Simplified Chinese") is not a name token, but such a
  # product has a namesake in another edition ("CSV10.5C: Black Bolt S-Ch
  # Booster" and "Black Bolt Booster"), so the title must say it is Chinese
  # ("chiński", "S-Ch") or name the product's set code ("Black Bolt CSV10.5C").
  defp edition_named?(%{sch?: false}, _offer_set), do: true

  defp edition_named?(entry, offer_set) do
    MapSet.member?(offer_set, "sch") or MapSet.member?(offer_set, "chinese") or
      (MapSet.size(entry.code_tokens) > 0 and MapSet.subset?(entry.code_tokens, offer_set))
  end

  # A "Checklane" title (`checklane/1`) must name the blister's Pokémon and no
  # other word: shops also write "Checklane" for the Premium Checklane
  # Blisters' Pokémon ("Checklane Scorbunny") and for one of two blisters
  # ("Checklane Blister Eevee/Zarude", "Mix"), and the set's only 1-Pack
  # Blister must not take those.
  defp checklane_fits?(entry, offer_set, unexplained) do
    not MapSet.member?(offer_set, "checklane") or MapSet.member?(offer_set, "premium") or
      (entry.tokens |> MapSet.intersection(offer_set) |> Enum.any?(&variant_token?(&1, entry)) and
         not Enum.any?(unexplained, &String.match?(&1, CompiledRegex.get(fn -> ~r/[a-z]/ end))))
  end

  # Title tokens the product name does not account for. A qualifier the product
  # meets without naming it ("JP" for a Japanese product, "pack" for a booster)
  # is accounted for, so "Battle Partners Japoński Booster [sv9]" spends its
  # allowance on "sv 9" only; so is its set code ("[CSV9.5C]").
  defp unexplained(offer_set, entry) do
    offer_set
    |> MapSet.difference(entry.tokens)
    |> MapSet.difference(entry.meets)
    |> MapSet.difference(entry.code_tokens)
  end

  # Every word of a name or its set code, for `lookalike?/5`.
  defp by_token(entries) do
    for entry <- entries,
        token <- MapSet.union(entry.tokens, entry.code_tokens),
        reduce: %{} do
      acc -> Map.update(acc, token, [entry], &[entry | &1])
    end
  end

  # Chinese sets come as a regular product (5-card packs, 15 to a box) and a
  # Jumbo one (20-card packs, 6 to a box); shops call the regular one "slim".
  defp meet_slim(entries) do
    names = MapSet.new(entries, &{&1.tokens, &1.code_tokens})

    for entry <- entries do
      jumbo = {MapSet.put(entry.tokens, "jumbo"), entry.code_tokens}

      if not MapSet.member?(entry.tokens, "jumbo") and MapSet.member?(names, jumbo),
        do: %{entry | meets: MapSet.put(entry.meets, "slim")},
        else: entry
    end
  end

  # "1-Pack Blister" in a row: "Zarude 2-Pack Blister Version 1" is not one.
  defp single_blister?(name_tokens),
    do: String.contains?(" #{Enum.join(name_tokens, " ")} ", " 1 pack blister ")

  # Japanese sets end their names in "ex" ("Terastal Festival ex"), which shops
  # leave out ("Terastal Festival Booster Box Japoński"). A Japanese product's
  # name may lose that "ex" when it holds the whole set name and no other "ex"
  # (a Pokémon's, as in "Scarlet ex & Violet ex Special Set"); `best/3` then
  # counts it one token less, so a product the title names in full wins.
  defp set_ex(product, name_tokens) do
    set = tokens(Map.get(product, :set_name) || "")

    if Map.get(product, :edition) == :ja and match?([_, _ | _], set) and List.last(set) == "ex" and
         ex_count(name_tokens) == 1 and
         String.contains?(" #{Enum.join(name_tokens, " ")} ", " #{Enum.join(set, " ")} "),
       do: MapSet.new(["ex"]),
       else: MapSet.new()
  end

  # Cardmarket names a World Championships deck by its player too ("WCD 2025:
  # Riley McKay \"Flutter Devo Gardevoir\""), shops often by the deck alone.
  defp wcd_player(name) do
    case Regex.run(CompiledRegex.get(fn -> ~r/\AWCD \d{4}: ([^"]+) "/ end), name) do
      [_, player] -> player |> tokens() |> MapSet.new()
      nil -> MapSet.new()
    end
  end

  # Cardmarket's "Booster Box (18 Boosters)" is the half display shops call a
  # "Half Booster Box" (`half_display/1`).
  defp half_box?(product, name_tokens),
    do: Map.get(product, :kind) == :booster_box and "18" in name_tokens

  # Cardmarket names a collection product "X Collection", "X Box" or "X
  # Showcase", shops "X Collection Box": each answers for the other word.
  defp collection_word?(product, name_tokens, "box"),
    do:
      Map.get(product, :kind) == :collection and "box" not in name_tokens and
        Enum.any?(["collection", "showcase"], &(&1 in name_tokens))

  # Not an older "EX"/"GX" box ("Charizard EX Box"): a title's "Charizard Ex
  # Collection Box" is likelier a newer collection than that box.
  defp collection_word?(product, name_tokens, "collection"),
    do:
      Map.get(product, :kind) == :collection and "box" in name_tokens and
        "collection" not in name_tokens and
        not Regex.match?(CompiledRegex.get(fn -> ~r/\b(?:EX|GX)\b/ end), product.name)

  # A product that holds several items of its own: a booster box, a display, a
  # case. Not an Elite Trainer Box or a collection "box".
  defp holds_items?(name_tokens),
    do: Enum.any?(~w(display case), &(&1 in name_tokens)) or ~w(booster box) -- name_tokens == []

  defp meets(product, name_tokens, single_blister?, sch?) do
    [
      Map.get(@edition_words, Map.get(product, :edition)),
      Map.get(@kind_words, Map.get(product, :kind)),
      if(half_box?(product, name_tokens), do: "half"),
      if(holds_items?(name_tokens), do: "multiple"),
      if(collection_word?(product, name_tokens, "box"), do: "box"),
      if(collection_word?(product, name_tokens, "collection"), do: "collection"),
      if(single_blister?, do: "checklane"),
      if(sch?, do: "sch")
    ]
    |> Enum.reject(&is_nil/1)
    |> MapSet.new()
  end

  defp offer_tokens(title, sets, packs?) do
    tokens =
      title
      |> String.replace(pack_count_regex(), &half_display/1)
      |> String.replace(expansion_label_regex(), "\\1")
      |> tokens()
      |> drop_series_base()
      |> strip_series(sets)
      |> guard_half()
      |> name_half_count(packs?)
      |> counted_display()
      |> collection_box()
      |> german_pokemon()
      |> booster_bundle(title)
      |> multiple_items(title)

    if packs? or "premium" in tokens, do: tokens, else: checklane(tokens)
  end

  # A display counted by its boosters is the booster box: German "30er Display",
  # "Display 30 Boosters" and a Chinese "Jumbo Display", when the title names no
  # other kind of product ("Mini Tin 10er Display", "Coin Set 30er Display").
  # Nor when the pack is taken out of it ("Booster aus 36er Display"). A count
  # below ten is no booster box's, but for the Jumbo one's six. An 18 stays, as in
  # `half_display/1`.
  @display_companions MapSet.new(
                        ~w(booster box display jumbo pack super jp korean chinese sch tch thai indonesian german french italian spanish portuguese english 30th)
                      )
  @no_display ~w(set badge coin aus vom)

  defp counted_display(tokens) do
    kinds = MapSet.intersection(MapSet.new(tokens), @qualifiers)

    if "display" in tokens and MapSet.subset?(kinds, @display_companions) and
         not Enum.any?(@no_display, &(&1 in tokens)),
       do: name_booster_box(tokens),
       else: tokens
  end

  defp name_booster_box(tokens) do
    tokens
    |> Enum.join(" ")
    |> String.replace(counted_display_regex(), "\\1\\2 booster box")
    |> String.replace("jumbo display", "jumbo booster box")
    |> String.split(" ", trim: true)
  end

  defp counted_display_regex,
    do:
      CompiledRegex.get(fn ->
        ~r/\b(?:(18)|\d{2}) er display\b|\bdisplay (?:(18)|\d{2}) booster\b/
      end)

  # "Collection Houndstone ex" alone is the "Houndstone ex Box".
  defp collection_box(["collection", _pokemon, "ex"] = tokens), do: tokens ++ ["box"]
  defp collection_box(tokens), do: tokens

  # German shops name the Pokémon of Japanese and Chinese products in German. A
  # title that states no such edition may sell the German print, so it keeps
  # the German name, which no product has.
  @german_pokemon %{
    "azugladis" => ["ceruledge"],
    "bisaflor" => ["venusaur"],
    "bisasam" => ["bulbasaur"],
    "eisenhand" => ["iron", "hands"],
    "feelinara" => ["sylveon"],
    "glumanda" => ["charmander"],
    "glurak" => ["charizard"],
    "quajutsu" => ["greninja"],
    "schiggy" => ["squirtle"],
    "turtok" => ["blastoise"],
    "uhafnir" => ["noivern"]
  }

  defp german_pokemon(tokens) do
    if Enum.any?(~w(jp chinese sch tch), &(&1 in tokens)),
      do: Enum.flat_map(tokens, &Map.get(@german_pokemon, &1, [&1])),
      else: tokens
  end

  # A count of two or more pieces outside brackets ("Booster Bundle 10 ks",
  # "Mini Tin set 5 stuks", "Booster 3 db") sells that many of the item: the
  # "multiple" qualifier, which only a product holding several items of its own
  # (a booster box, case or display, `meets/4`) meets. Counted in brackets, "(10 stuks)"
  # or "[10PC]" is what a display holds. A purchase limit ("2ks na zákazníka")
  # counts nothing.
  defp multiple_items(tokens, title) do
    normalized =
      title
      |> String.replace(bracket_regex(), " ")
      |> normalize()
      |> then(&String.replace(" " <> &1 <> " ", purchase_limit_regex(), " "))
      |> String.trim()

    case Regex.scan(piece_count_regex(), normalized) do
      [] -> tokens
      counts -> tokens ++ [multiple_token(normalized, counts)]
    end
  end

  # A trailing count of six or more can be what a box, case or display holds
  # (30 boosters, 10 mini tins, 6 boxes): "multiple". Any other, a count before
  # the name ("3 ks Booster Box") or a small one ("Booster Box 2 ks"), counts
  # boxes: "multiples", which no product meets.
  defp multiple_token(normalized, counts) do
    contents? =
      Enum.all?(counts, fn [full | numbers] ->
        count = numbers |> Enum.find(&(&1 != "")) |> String.to_integer()
        count >= 6 and not String.starts_with?(normalized, String.trim_leading(full))
      end)

    if contents?, do: "multiple", else: "multiples"
  end

  # "Journey Together Bundle" is the Booster Bundle, when no other kind of
  # product ("Mini Tin Bundle", "Premium Collection Bundle") is named and
  # nothing is added to it ("Prismatic Evolutions + Terapagos UPC Bundle").
  @bundle_companions MapSet.new(
                       ~w(bundle display jp korean chinese sch tch thai indonesian german french italian spanish portuguese english 30th)
                     )

  # "Prismatic Evolutions & Terapagos UPC Bundle", "Prismatic Evolutions 12
  # Bundle": a connector (not the one of a series, "Scarlet & Violet") or a
  # count beside "Bundle" names something else than the Booster Bundle.
  defp series_connector_regex,
    do:
      CompiledRegex.get(fn ->
        ~r/\b(?:scarlet|sword|sun|diamond|black) and (?:violet|shield|moon|pearl|white)\b/
      end)

  defp other_product_or_count?(tokens, title) do
    words = title |> normalize() |> String.replace(series_connector_regex(), " ")

    String.contains?(title, "+") or Regex.match?(CompiledRegex.get(fn -> ~r/\band\b/ end), words) or
      tokens
      |> Enum.chunk_every(2, 1, :discard)
      |> Enum.any?(fn [count, next] ->
        next == "bundle" and String.match?(count, CompiledRegex.get(fn -> ~r/\A\d{1,2}\z/ end))
      end)
  end

  defp booster_bundle(tokens, title) do
    kinds = MapSet.intersection(MapSet.new(tokens), @qualifiers)

    if "bundle" in tokens and MapSet.subset?(kinds, @bundle_companions) and
         not other_product_or_count?(tokens, title),
       do: Enum.flat_map(tokens, &if(&1 == "bundle", do: ["booster", "bundle"], else: [&1])),
       else: tokens
  end

  # "Half" names the 18-booster box only in the shops' phrases ("Half Booster
  # Box/Display", "Halve …", the reversed "Booster Box Half (18 Packs)"); any
  # other ("Booster Box Half Price") becomes "halved", a qualifier no product
  # meets, so the title stays unmatched.
  defp guard_half(tokens), do: guard_half(tokens, nil, [])

  defp guard_half([], _previous, acc), do: Enum.reverse(acc)

  defp guard_half([token | rest], previous, acc) do
    token_out = if token == "half" and not half_phrase?(previous, rest), do: "halved", else: token
    guard_half(rest, token, [token_out | acc])
  end

  defp half_phrase?(_previous, [next | _]) when next in ["booster", "display"], do: true
  defp half_phrase?("box", []), do: true

  defp half_phrase?("box", [count | _]),
    do: String.match?(count, CompiledRegex.get(fn -> ~r/\A\d+\z/ end))

  defp half_phrase?(_previous, _rest), do: false

  # A "Half Booster Box" without a pack count is Cardmarket's "Booster Box (18
  # Boosters)"; one counting other packs ("Half Booster Box (36 Packs)")
  # contradicts itself and names no product.
  defp name_half_count(tokens, packs?) do
    if "half" in tokens and "18" not in tokens and not packs?,
      do: ["18" | tokens],
      else: tokens
  end

  # A pack count says nothing about identity, but for 18: Cardmarket names a
  # half display "Booster Box (18 Boosters)", and a title counting 18 is one.
  defp half_display(count),
    do:
      if(Regex.match?(CompiledRegex.get(fn -> ~r/\A\(\s*18\D/ end), count), do: " 18 ", else: " ")

  # Shops call a single pack in a blister a "Checklane (Blister/Booster)",
  # Cardmarket a "1-Pack Blister", which meets "checklane" (`meets/2`). A
  # "Premium Checklane Blister" is another product, which Cardmarket names so,
  # and a title counting packs is not a single one, so both keep the word.
  defp checklane(["checklane", "booster" | rest]),
    do: ~w(checklane 1 pack blister) ++ checklane(rest)

  defp checklane(["checklane" | rest]), do: ~w(checklane 1 pack blister) ++ checklane(rest)
  defp checklane([token | rest]), do: [token | checklane(rest)]
  defp checklane([]), do: []

  # "Sun & Moon – Base Set Booster Pack" is the series' own booster, not the
  # Base Set one ("Mega Evolution – Base Booster Bundel" likewise).
  defp drop_series_base(tokens) do
    text =
      Enum.reduce(@series, " " <> Enum.join(tokens, " ") <> " ", fn series, acc ->
        acc
        |> String.replace(" #{series} base set ", " #{series} ")
        |> String.replace(" #{series} base ", " #{series} ")
      end)

    String.split(text, " ", trim: true)
  end

  # Drops a series name when a set name follows it. The set's words may come in
  # any order and with words in between, as a Chinese set is named "CSV7C Blade
  # Awakening" while a title writes "Scarlet & Violet - Blade Awakened (CSV7C)".
  #
  # "Mega" is the exception: it stays a product's own word ("Mega Venusaur ex
  # Premium Collection") and is dropped only as the title's leading series, when
  # the set name itself follows ("Mega: Abyss Eye").
  defp strip_series(["mega" | rest] = tokens, sets) do
    tokens_set = MapSet.new(tokens)

    # A set name that contains "mega" and fits the title whole ("MEGA Dream
    # ex") is the product's own name: its "Mega" is no leading series.
    if Enum.any?(sets, fn set ->
         MapSet.member?(set, "mega") and MapSet.subset?(set, tokens_set)
       end) do
      tokens
    else
      rest_set = MapSet.new(rest)

      anchored? =
        rest != [] and
          Enum.any?(sets, fn set ->
            Enum.member?(set, hd(rest)) and MapSet.subset?(set, rest_set)
          end)

      if anchored?, do: rest, else: drop_series_name(tokens, sets)
    end
  end

  defp strip_series(tokens, sets), do: drop_series_name(tokens, sets)

  # A set named only by series words is the series' own base set ("Sword &
  # Shield", "Scarlet & Violet"): a title that names just the series does not
  # name that set as well.
  @series_words MapSet.new(Enum.flat_map(@series, &String.split(&1, " ")))

  defp drop_series_name(tokens, sets) do
    Enum.find_value(@series, tokens, fn
      "mega" ->
        nil

      series ->
        with {before, after_words} <- remove_sequence(tokens, String.split(series, " ")),
             true <- names_set?(MapSet.new(before ++ after_words), sets) do
          series
          |> stripped_series(before, after_words)
          |> drop_series_codes()
        else
          _ -> nil
        end
    end)
  end

  # A series removed as a code ("SV3") leaves its number behind; any other
  # series ("Scarlet & Violet") does not.
  defp stripped_series(series, before, after_words) when series in ~w(sv swsh me),
    do: before ++ drop_code_numbers(after_words)

  defp stripped_series(_series, before, after_words), do: before ++ after_words

  defp names_set?(rest_set, sets) do
    Enum.any?(sets, fn set ->
      MapSet.subset?(set, rest_set) and not MapSet.subset?(set, @series_words)
    end)
  end

  # A series code written into a title ("SV3", "SWSH12", "ME04") is the code of
  # the set the title also names; its number is no word of the title. A code with
  # no set named ("Scarlet & Violet SV06") stays, since the number is the only
  # thing naming the set.
  defp drop_series_codes([code | rest]) when code in ~w(sv swsh me) do
    case drop_code_numbers(rest) do
      ^rest -> [code | drop_series_codes(rest)]
      rest -> drop_series_codes(rest)
    end
  end

  defp drop_series_codes([token | rest]), do: [token | drop_series_codes(rest)]
  defp drop_series_codes([]), do: []

  # A decimal code is two numbers ("SV10.5" is "sv 10 5"). A number before
  # "pack" is the title's own: "(SV04) 3-Pack Blister".
  defp drop_code_numbers([number | rest] = tokens) do
    if Regex.match?(CompiledRegex.get(fn -> ~r/\A\d{1,2}\z/ end), number),
      do: drop_more_numbers(rest),
      else: tokens
  end

  defp drop_code_numbers([]), do: []

  defp drop_more_numbers([_count, "pack" | _] = tokens), do: tokens
  defp drop_more_numbers(tokens), do: drop_code_numbers(tokens)

  # Splits the tokens around the first whole occurrence of the words; the
  # tokens after the series are returned without it.
  defp remove_sequence(tokens, [word | words]) do
    with index when is_integer(index) <- Enum.find_index(tokens, &(&1 == word)),
         {before, [^word | tail]} = Enum.split(tokens, index),
         {matched, after_words} = Enum.split(tail, length(words)),
         true <- matched == words do
      {before, after_words}
    else
      _ -> nil
    end
  end

  # Cardmarket names cases by unit count ("6 Booster Box Case"); shops rarely do.
  defp product_tokens(name) do
    tokens = tokens(name)

    if "case" in tokens,
      do: Enum.reject(tokens, &String.match?(&1, case_units_regex())),
      else: tokens
  end

  # German shops end a title with an edition label ("Stacking Tin - DE",
  # "Booster (DE)"). Only that upper-case ending counts: a lower-case "de" is a
  # Dutch or Portuguese word.
  defp terminal_german_regex, do: CompiledRegex.get(fn -> ~r/(?:\s[-–]\s*|\s\()DE\)?\s*\z/u end)

  # A bracketed capital language code ("[FR]", "(IT)") marks an edition in
  # that language; bare or lower-case "it", "es", "pt" are ordinary words, so
  # only capitals in brackets make the code mean one. "DE" is German, as at a
  # title's end above. Not "NL": no Dutch edition exists, and a Dutch shop's
  # "(NL)" speaks of its description.
  #
  # The code may also stand as its own item of a bracketed list separated by
  # "/", "," or "-" ("(Sortido / ES)", "(ES, Sortido)"); a code inside a word or
  # a longer item ("(Sortido ES)") is not an item.
  defp bracket_regex, do: CompiledRegex.get(fn -> ~r/[\[(][^\[\]()]*[\])]/u end)
  defp bracket_item_separator_regex, do: CompiledRegex.get(fn -> ~r/(\s*[\/,–-]\s*)/u end)

  @edition_codes %{
    "FR" => "french",
    "IT" => "italian",
    "ES" => "spanish",
    "DE" => "deutsch",
    "PT" => "portuguese",
    "EN" => "english",
    "ANG" => "english"
  }

  # An upper-case "EN" or "ANG" standing alone ("Booster EN", "Blister Spritzee
  # EN") is English as well, but only in a title that also has lower-case
  # letters: in an all-capitals title it may be the Dutch or Swedish "en" ("and").
  # The lower-case word stays filler.
  defp english_mark_regex,
    do: CompiledRegex.get(fn -> ~r/(?<![\p{L}\p{N}])(?:EN|ANG)(?![\p{L}\p{N}])/u end)

  defp lower_case_regex, do: CompiledRegex.get(fn -> ~r/\p{Ll}/u end)

  defp name_english_mark(text) do
    if Regex.match?(lower_case_regex(), text),
      do: String.replace(text, english_mark_regex(), " english "),
      else: text
  end

  # Slovenian titles repeat the series and set number ("ME - Mega Evolution 6:
  # Delta Reign"), others write "ME2.5 – Ascended Heroes"; the leading ME and
  # number name no product variant.
  defp series_number_regex,
    do: CompiledRegex.get(fn -> ~r/(?:\A| )me (?:mega evolution )?\d+ / end)

  defp half_series_number_regex, do: CompiledRegex.get(fn -> ~r/\bME ?\d+\.\d+\b/i end)

  # Replaces each capital language code standing as an item of one bracket by
  # the language's name; a bracket without such an item is returned unchanged.
  defp name_bracketed_editions(<<open, inner::binary>> = bracket) do
    {body, close} = String.split_at(inner, -1)
    parts = Regex.split(bracket_item_separator_regex(), body, include_captures: true)
    named = Enum.map(parts, &name_edition_code/1)

    if named == parts, do: bracket, else: <<open>> <> Enum.join(named) <> close
  end

  defp name_edition_code(item) do
    case Map.fetch(@edition_codes, String.trim(item)) do
      {:ok, name} -> " #{name} "
      :error -> item
    end
  end

  @doc "The significant word tokens of a title or product name."
  @spec tokens(String.t()) :: [String.t()]
  def tokens(text) do
    normalized =
      text
      |> String.replace(terminal_german_regex(), " deutsch")
      |> String.replace(bracket_regex(), &name_bracketed_editions/1)
      |> name_english_mark()
      |> String.replace(half_series_number_regex(), " ")
      |> normalize()
      |> String.replace(digit_letter_regex(), "\\1 \\2")
      |> String.replace(letter_digit_regex(), "\\1 \\2")
      |> String.replace(series_number_regex(), " ")

    padded =
      (" " <> normalized <> " ")
      |> String.replace(purchase_limit_regex(), " ")
      |> String.replace(single_item_regex(), " ")
      |> String.replace(card_count_regex(), " ")
      |> String.replace(counted_paket_regex(), "\\1 booster")

    padded
    |> name_synonyms()
    |> japanese_code()
    |> String.split(" ", trim: true)
    |> Enum.map(&Map.get(@plurals, &1, &1))
    |> Enum.map(&if(&1 in @english_words, do: "english", else: &1))
    |> Enum.reject(&(&1 in @stopwords))
  end

  # Each synonym's first word, its phrase and what replaces it, in order.
  @synonym_rules for {from, to} <- @synonyms,
                     do: {from |> String.split(" ") |> hd(), " #{from} ", " #{to} "}

  # Applies the synonyms in order, each to what those before it made. A title
  # holds few of their hundreds of phrases and searching it for every one was most
  # of a rematch, so only a synonym whose first word the text has is searched for.
  defp name_synonyms(text) do
    {text, _words} =
      Enum.reduce(@synonym_rules, {text, words(text)}, fn {first, from, to}, {text, words} ->
        if is_map_key(words, first) do
          replaced = String.replace(text, from, to)
          {replaced, if(replaced == text, do: words, else: words(replaced))}
        else
          {text, words}
        end
      end)

    text
  end

  defp words(text), do: text |> String.split(" ") |> Map.from_keys([])

  # The veto a title carries on its own, before any product is known: a negation
  # or a source word that reaches a unit phrase says the offer is not that
  # product (or any product) at all, and an art set is a product's whole set of
  # artworks. Neither is a sealed product, so no word is removed and nothing
  # smaller is matched.
  defp title_veto(title) do
    cond do
      phrase = negated_unit(title) -> %{reason: "negated unit", detail: phrase}
      phrase = source_container(title) -> %{reason: "source container", detail: phrase}
      phrase = art_set(title) -> %{reason: "art set", detail: phrase}
      true -> nil
    end
  end

  # The word naming a digital code ("… Booster Pack Code", "TCG Live", "kody do
  # gry"): the offer sells the code, which redeems online, not the sealed pack.
  defp digital_code(title) do
    normalized = " " <> normalize(title) <> " "

    Enum.find(@code_words, &String.contains?(normalized, " " <> &1 <> " ")) ||
      if(String.contains?(normalized, " tcg live "), do: "tcg live")
  end

  # The art wording of a title that sells a product's whole set of artworks.
  defp art_set(title) do
    if String.contains?(" " <> normalize(title) <> " ", " " <> @art_phrase <> " "),
      do: @art_phrase
  end

  # The code of another edition standing as a word of its own ("… - FR", "Booster
  # IT"). Read only in a title with lower-case words: an all-capitals title may
  # spell "IT" or "ES" as ordinary words, and a mark followed by an apostrophe
  # and an "S" is "it's". Whether the mark refuses the match is the matched
  # product's own name's call (`other_edition?/2`).
  defp foreign_edition(title) do
    if Regex.match?(lower_case_regex(), title) do
      case Regex.run(foreign_mark_regex(), title) do
        [_, mark] -> mark
        _ -> nil
      end
    end
  end

  # The upper-case edition marks a product's own name writes as separate words.
  defp marks_in(name),
    do: name |> then(&Regex.scan(foreign_mark_regex(), &1)) |> MapSet.new(&hd/1)

  defp foreign_mark_regex do
    CompiledRegex.get(fn ->
      marks = Enum.join(@foreign_marks, "|")

      Regex.compile!(
        "(?<![\\p{L}\\p{N}'\u2019\u00B4`\u02BC])(#{marks})(?![\\p{L}\\p{N}'\u2019\u00B4`\u02BC])",
        "u"
      )
    end)
  end

  # A negation reaches a unit phrase in its own clause ("geen Boosterbox",
  # "not a Booster Box Case"), at most two words away: "No damage - Booster
  # Display" negates the damage, not the display.
  defp negated_unit(title) do
    title
    |> title_clauses()
    |> Enum.find_value(fn words ->
      Enum.find_value(Enum.with_index(words), fn {word, at} ->
        word in @negations && phrase_after(words, at + 1, 2)
      end)
    end)
  end

  # A title saying where the pack comes from ("Booster uit Boosterbox",
  # "Booster from a Booster Box") names the container it left: it is no
  # product, however far the phrase stands.
  defp source_container(title) do
    words = title |> title_clauses() |> List.flatten()

    Enum.find_value(Enum.with_index(words), fn {word, at} ->
      word in ["from", "uit"] && phrase_after(words, at + 1, length(words))
    end)
  end

  # The first unit phrase in `words` at or after `from`, with at most
  # `max_between` words before it: "from a Booster Box" (one word) reaches,
  # "no damage - Booster Display" does not (a clause break).
  defp phrase_after(words, from, max_between) do
    rest = Enum.drop(words, from)

    Enum.find_value(@unit_phrases_longest_first, fn {phrase, _tokens} ->
      if phrase_at?(rest, String.split(phrase, " "), max_between), do: phrase
    end)
  end

  defp phrase_at?(words, phrase_words, max_between) do
    Enum.any?(0..max_between, fn between ->
      Enum.take(Enum.drop(words, between), length(phrase_words)) == phrase_words
    end)
  end

  # The title's clauses as normalized words: a dash, bracket, comma or colon
  # ends a negation's reach.
  defp title_clauses(title) do
    title
    |> String.downcase()
    |> String.replace("ł", "l")
    |> :unicode.characters_to_nfd_binary()
    |> String.replace(diacritic_regex(), "")
    |> String.replace("&", " and ")
    |> String.split(clause_break_regex(), trim: true)
    |> Enum.map(&(&1 |> normalize() |> String.split(" ", trim: true)))
  end

  defp clause_break_regex,
    do: CompiledRegex.get(fn -> ~r/[-–—,;:()\[\]{}\/|!?.…]+/u end)

  # A Japanese set code ("sv11b", "sv2a": an English set's has no letter) names
  # a Japanese edition as well as "Japanese" does, but for the Korean and
  # Chinese editions that reuse the code ("Booster Box sv9a KR").
  defp japanese_code_regex, do: CompiledRegex.get(fn -> ~r/ sv \d{1,2} [a-z](?= )/ end)

  # A Mega-series code ("M1L", "M2", "M6a"), read like the ones above but with
  # the set's number split from its letter ("m 1 l").
  defp mega_code_regex, do: CompiledRegex.get(fn -> ~r/ m \d{1,2}(?: [a-z])?(?= )/ end)

  defp other_editions_regex,
    do:
      CompiledRegex.get(fn ->
        ~r/ (?:korean|chinese|sch|tch|thai|indonesian|german|deutsch|french|italian|spanish|portuguese) /
      end)

  defp english_regex,
    do:
      CompiledRegex.get(fn ->
        ~r/ (?:english|en|eng|angielski|angielska|angielskie|engelsk|engelska|engelskt|engels|engelse|angol|anglicky) /
      end)

  # The sets of the Japanese codes the catalogue holds products for: a code
  # stands for "jp" beside its own set's name, or where the title already says
  # "jp" and names no other of these sets ("Black Bolt … SV2A", the code of 151,
  # names no Japanese product, with "jp" or without). Any other code becomes
  # "jpcode", a qualifier no product meets, so the title stays unmatched; so does
  # the code of a title that says "English".
  @japanese_code_sets %{
    "sv1s" => " scarlet ",
    "sv1v" => " violet ",
    "sv1a" => " triplet beat ",
    "sv2a" => " 151 ",
    "sv2d" => " clay burst ",
    "sv2p" => " snow hazard ",
    "sv3a" => " raging surf ",
    "sv4a" => " shiny treasure ",
    "sv4k" => " ancient roar ",
    "sv4m" => " future flash ",
    "sv5a" => " crimson haze ",
    "sv5k" => " wild force ",
    "sv5m" => " cyber judge ",
    "sv6a" => " night wanderer ",
    "sv7a" => " paradise dragona ",
    "sv8a" => " terastal ",
    "sv9a" => " arena ",
    "sv9b" => " team rocket ",
    "sv11b" => " black bolt ",
    "sv11w" => " white flare ",
    # The Mega-series sets, whose codes the shop writes with the set's number
    # ("Mega Brave (M1L)", "Mega: Inferno X (M2)", "30th Celebration (M6a)").
    "m1l" => " mega brave ",
    "m1s" => " mega symphonia ",
    "m2" => " inferno x ",
    "m2a" => " mega dream ",
    "m3" => " nihil zero ",
    "m4" => " ninja spinner ",
    "m5" => " abyss eye ",
    "m6" => " storm emeralda ",
    "m6a" => " 30th celebration ",
    "m7" => " aura seeker "
  }

  # "Scarlet" and "Violet" also name the series.
  @contradicting_sets Map.values(@japanese_code_sets) -- [" scarlet ", " violet "]

  defp japanese_code(text) do
    text = String.replace(text, mega_code_regex(), &mega_code(&1, text))

    cond do
      Regex.match?(english_regex(), text) ->
        String.replace(text, japanese_code_regex(), " jpcode")

      Regex.match?(other_editions_regex(), text) ->
        text

      true ->
        String.replace(text, japanese_code_regex(), &japanese_code(&1, text))
    end
  end

  # A Mega-series code names a set only when the map above holds it: a code the
  # catalogue has no set for ("M8") stays as written.
  defp mega_code(match, text) do
    cond do
      not Map.has_key?(@japanese_code_sets, String.replace(match, " ", "")) -> match
      Regex.match?(english_regex(), text) -> " jpcode"
      Regex.match?(other_editions_regex(), text) -> match
      true -> japanese_code(match, text)
    end
  end

  defp japanese_code(match, text) do
    set = Map.get(@japanese_code_sets, String.replace(match, " ", ""))

    cond do
      set && String.contains?(text, set) -> " jp"
      set && String.contains?(text, @contradicting_sets) -> " jpcode"
      String.contains?(text, " jp ") -> " jp"
      true -> " jpcode"
    end
  end

  @doc "Normalizes text for word-wise comparison: lower case ASCII words separated by spaces."
  @spec normalize(String.t()) :: String.t()
  def normalize(text) when is_binary(text) do
    text
    |> String.downcase()
    |> String.replace("ł", "l")
    |> :unicode.characters_to_nfd_binary()
    |> String.replace(diacritic_regex(), "")
    |> String.replace("&", " and ")
    |> String.replace(non_word_regex(), " ")
    |> String.trim()
  end

  defp exclusion(title, set_phrases \\ []) do
    normalized = normalize(title)

    cleaned =
      title
      |> without_single_packs(set_phrases)
      |> normalize()
      |> then(&(" " <> &1 <> " "))
      |> String.replace(purchase_limit_regex(), " ")
      |> String.replace(metal_deck_box_regex(), " ")

    without_limit = String.trim(cleaned)

    cond do
      phrase = Enum.find(@exclusions, &String.contains?(cleaned, " " <> &1 <> " ")) -> phrase
      Regex.match?(damaged_regex(), normalized) -> "damaged or used"
      Regex.match?(multiples_regex(), without_limit) -> "multiple items"
      true -> nil
    end
  end

  # "Single Pack" sells one booster, not the card singles `@exclusions` refuses.
  # Only the contiguous phrase as the shop writes it is removed, so a later
  # "single" ("Single - Pack Fresh") still excludes, a counted title keeps all
  # its words and stays excluded, and so does a card's condition ("Single Pack
  # Fresh").
  defp without_single_packs(title, set_phrases) do
    if Regex.match?(single_pack_phrase_regex(), title) and
         not Regex.match?(single_card_condition_regex(), title) and
         not counted_packs?(title, set_phrases),
       do: Regex.replace(single_pack_phrase_regex(), title, "booster pack"),
       else: title
  end

  defp single_pack_phrase_regex,
    do: CompiledRegex.get(fn -> ~r/\bsingle\s+(?:booster\s+)?pack\b/iu end)

  # "Pack Fresh" is the condition of a card, not a booster.
  defp single_card_condition_regex,
    do:
      CompiledRegex.get(fn ->
        ~r/\bsingle\s+(?:booster\s+)?pack\s*[–—:-]?\s*(?:pack\s+)?fresh\b/iu
      end)

  # A count of packs beside a single-pack phrase: "Pack of 4", "x4", "4 x",
  # "(4)", "4 Single Packs" and a number before a singular phrase ("3 Single
  # Booster Pack"). A number a set is named by ("151 Single Pack", "Base Set 2
  # Single Booster Pack") is no count, but only where it stands inside the set's
  # name written out in order.
  defp counted_packs?(title, set_phrases) do
    normalized = " " <> normalize(title) <> " "

    Regex.match?(packs_regex(), title) or
      Regex.match?(counted_packs_regex(), without_set_numbers(normalized, set_phrases))
  end

  # The title without the numbers of the set names it writes out ("Base Set 2",
  # "Pokémon 151"): each set name's own numbers are masked where the name
  # stands, so a number beside it ("Pack of 2") stays a count.
  defp without_set_numbers(normalized, set_phrases) do
    Enum.reduce(set_phrases, normalized, &mask_set_numbers(&2, &1))
  end

  defp mask_set_numbers(normalized, set) do
    numbers = Enum.filter(set, &number?/1)

    if numbers == [] do
      normalized
    else
      String.replace(
        normalized,
        " " <> Enum.join(set, " ") <> " ",
        " " <> Enum.join(set -- numbers, " ") <> " "
      )
    end
  end

  defp number?(token), do: String.match?(token, CompiledRegex.get(fn -> ~r/\A\d+\z/ end))

  defp counted_packs_regex,
    do:
      CompiledRegex.get(fn ->
        ~r/(?<![\w])(?:[2-9]|\d{2,3})\s*(?:x\s*)?(?:single\s+)?(?:booster\s+)?packs?\b|\bpack\s+of\s+(?:[2-9]|\d{2,3})\b|\b(?:single\s+)?(?:booster\s+)?packs?\s*(?:x|×)\s*(?:[2-9]|\d{2,3})\b|\bpack\s*\(\s*(?:[2-9]|\d{2,3})\s*(?:boosters?|packs?|paket)\b/iu
      end)

  # A trailing condition label a shop puts after the item (" – New") names no
  # product. It stands after a separator of its own and is the whole trailing
  # segment: "Like-New" is the condition of the item, not such a label.
  defp without_condition_label(title) do
    String.replace(title, condition_label_regex(), "")
  end

  defp condition_label_regex,
    do: CompiledRegex.get(fn -> ~r/\s+[–—|-]\s+new\s*[!.]?\s*\z/iu end)
end
