# Third-party notices

## Fluent UI System Icons

Copyright (c) 2020 Microsoft Corporation

MIT License

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.

Source: https://github.com/microsoft/fluentui-system-icons

## GeoNames

`priv/geo/<country>.tsv`, one file per country with a region, is reduced from
the GeoNames gazetteer extract of that country (`<CC>.zip`, `admin1CodesASCII.txt`,
`admin2Codes.txt`, and for the countries other than Poland the country's
`alternatenames/<CC>.zip` for names in its language and `hierarchy.zip` for the
city of a district; Poland downloaded 2026-11-01, the others 2026-11-17):
populated places of at least 1,000 inhabitants, with name, region or county
(in the country's language, where GeoNames has one for every region), city of
a district and coordinates rounded to three decimals.

GeoNames (https://www.geonames.org), licensed under the Creative Commons
Attribution 4.0 License: https://creativecommons.org/licenses/by/4.0/

## OpenStreetMap

The `pickup_location` coordinates in `lib/tcg_cheap/sealed/shops.ex` were
geocoded with Nominatim from OpenStreetMap data.

© OpenStreetMap contributors, available under the Open Database License:
https://www.openstreetmap.org/copyright

## Barlow Condensed and Azeret Mono

`priv/social_fonts` holds the full TrueType fonts used to draw link-preview
images: Barlow Condensed Bold and a static Regular (400) instance of the Azeret
Mono variable font, from the Google Fonts repository
(https://github.com/google/fonts, `ofl/barlowcondensed`, `ofl/azeretmono`).
Both are licensed under the SIL Open Font License 1.1; the license texts are in
the same directory.

## Card scanner models and runtime

The card scanner (`/skaner` and its translations) runs the runtime, the
browser's encoder and the language classifier in the visitor's browser; the
server's encoder runs only on the server, to embed the cards' pictures:

- `priv/static/scanner/ort/` is onnxruntime-web 1.31.1 (`ort.wasm.min.mjs`,
  `ort-wasm-simd-threaded.mjs`, `ort-wasm-simd-threaded.wasm`), copyright
  (c) Microsoft Corporation, under the MIT License:
  https://github.com/microsoft/onnxruntime/blob/main/LICENSE
- `priv/scanner/model.onnx` is the pokeum image encoder `dinov2s-ft-v1.onnx`,
  a fine-tune of DINOv2 ViT-S/14 (Meta AI, Apache License 2.0), published by
  TBLgGamin under the Apache License 2.0
  (https://github.com/TBLgGamin/pokeum/releases), quantized to int8 for this
  site. `priv/scanner/seed.bin` holds this encoder's embeddings of the card
  pictures, not the pictures.
- `priv/scanner/browser.onnx` is a MobileNetV4-Conv-Small trained for this
  site from timm's ImageNet weights (`mobilenetv4_conv_small.e2400_r224_in1k`,
  Apache License 2.0, https://huggingface.co/timm/mobilenetv4_conv_small.e2400_r224_in1k)
  to embed camera crops into the space of `priv/scanner/model.onnx`, with that
  encoder's embeddings of card pictures as its targets.
- `priv/static/scanner/language.onnx` is the CardCorpus language classifier
  `models/language-classifier.onnx`, a fine-tune of timm's LCNet-050 ImageNet
  weights, copyright 2026 The CardCorpus Authors, under the Apache License 2.0
  (https://huggingface.co/cardcorpus/pokemon-card-scanner).
- `priv/static/scanner/zxing-3.1.9/` is zxing-wasm 3.1.9's reader
  (`reader/index.js`, `share.js`, `zxing_reader.wasm`), which reads the
  barcodes of boxes; copyright (c) 2023 Ze-Zheng Wu, under the MIT License
  (https://github.com/Sec-ant/zxing-wasm/blob/main/LICENSE). Its WebAssembly is
  built from zxing-cpp (https://github.com/zxing-cpp/zxing-cpp) and its
  bindings (`src/cpp/ZXingWasm.cpp`), both under the Apache License 2.0.

Apache License 2.0: https://www.apache.org/licenses/LICENSE-2.0

Pokémon and Pokémon character names are trademarks of Nintendo, Creatures and
GAME FREAK; card pictures are © The Pokémon Company, Nintendo, Creatures and
GAME FREAK. The models and embeddings above grant no rights in them.

## Brand marks

`priv/static/images/brands/` holds the marks of the marketplaces and grading
companies the buying and selling guides name in their text. Each is shown only
beside the company's own name, which stays in the page as text; the guides
name no company as an endorsement. The marks themselves are not redrawn or
recoloured; where noted, an opaque background around the mark was made
transparent and the empty margin trimmed. The marks remain the trademarks of
their owners.

| File | Company | Source | Licence or terms |
| --- | --- | --- | --- |
| `vinted.svg` | Vinted | https://commons.wikimedia.org/wiki/File:Vinted_Logo_2022.svg | Trademark of Vinted |
| `olx.svg` | OLX | https://commons.wikimedia.org/wiki/File:OLX_2019.svg | Trademark of OLX |
| `allegro.svg` | Allegro | https://commons.wikimedia.org/wiki/File:Allegro.pl_sklep.svg | Public domain (pd-text), trademarked |
| `allegro-lokalnie.png` | Allegro Lokalnie | https://allegrolokalnie.pl/ (site logo asset; white background made transparent) | No licence published; trademark of Allegro |
| `cardmarket.png` | Cardmarket | https://help.cardmarket.com/en/Downloads (horizontal trademark) | All rights reserved, Sammelkartenmarkt GmbH & Co. KG |
| `cgc.svg` | CGC | https://www.cgccards.com/ (site logo set, trimmed) | All rights reserved, Certified Guaranty Company, LLC |
| `pca.png` | PCA | https://pcagrade.com/ (navbar logo; white background made transparent) | All rights reserved, PCA |
| `psa.png` | PSA | https://commons.wikimedia.org/wiki/File:Professional_Sports_Authenticator_Logo.png (trimmed) | Trademark of Collectors Universe |
| `facebook.svg` | Facebook | https://commons.wikimedia.org/wiki/File:Facebook_logo_and_wordmark.svg | Trademark of Meta Platforms |

AOG has no mark in this repository: the grading guide names it in text only.
