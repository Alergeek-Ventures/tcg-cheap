TCG Cheap is a Phoenix/Ash application using standard Phoenix LiveView.

## Development

- Use Nix devenv with direnv (`devenv.nix`, `.envrc`) for local tooling.
- `mix dev.up` starts this worktree's services and Phoenix server; use
  `mix dev.down` to stop them and `mix dev.reset` only when intentionally
  removing the worktree database volume. Do not restart shared services
  blindly.
- `mix dev.up` also runs a local SeaweedFS S3 server on `S3_PORT` with the
  public bucket (anonymous reads, test keys), standing in for production
  object storage (`TcgCheap.Storage`, configured in `config :tcg_cheap,
  :storage`).
- Read `.server.port` for the current localhost port (default `4004`), and
  use `http://localhost:{PORT}`. Worktrunk assigns hashed localhost ports to
  parallel worktrees.
- In development, Tidewave is available at
  `http://localhost:{PORT}/tidewave/mcp` and the buying-guide MCP tools
  (offer matching, barcodes, fetch jobs) at `http://localhost:{PORT}/mcp`.
  Scripts use the REST API at `http://localhost:{PORT}/api/v1` instead
  (OpenAPI spec at `/api/v1/open_api`, Bearer `API_TOKEN`); AI agents use MCP.
- A development server does not run the nightly catalogue import and shop
  fetches by itself, nor copy photos from the shops (the photo mirror, and
  the image mirror beyond the card databases' scans), so a new worktree's
  database has no products. Copy another local database's data with
  `mix dev.seed` (it refuses a database that already has products or another
  migration version), or run single jobs with the `enqueue_*` MCP tools.
  `SCHEDULED_FETCHES=1` in `.env.local` turns the nightly schedule and the
  shops' photos on for one checkout.
- Every coding agent gets the same MCP servers. Each harness reads its own
  file: `.mcp.json` (Claude Code), `.codex/config.toml` (Codex) and
  `opencode.json` (OpenCode); add, change or remove a server in all three.
  Local servers run through the pinned `mcp-remote` bridge, which reads
  `.server.port`, so they reach the current worktree. The remote servers in
  `opencode.json` (PostHog, Sentry) are still OpenCode-only; do not expect
  them in Claude Code or Codex.
- OpenSEO (hosted SEO research, project `tcg.cheap`) reaches every harness as
  the global `gw-openseo` gateway server; we do not use its plugin or skills.
  Free reads (account, projects, project context, Search Console data) are
  fine; ask the owner before any call that spends credits. Its data is input,
  not direction: check every recommendation against [PRODUCT.md](PRODUCT.md)
  (honest prices, no MSRP verdicts, missing data shown as missing) and never
  add thin mass pages, keyword stuffing or invented ratings. Keep SEO notes
  out of the repo.

## Scripts

`scripts/` holds Python checks that agents run against the live site (Python 3 and curl, no packages; usage at the top
of each file). They read public pages and files saved from MCP tools, and never write to production. Their input and
results live outside the repository.

- `catalogue_gaps.py`: which products lack pictures, contents, card numbers or pull rates.
- `verify_barcodes.py`: whether the pages named as proof of a barcode really print it.
- `contact_sheet.py`: many pictures on one page, to judge them by eye.
- `search_watch.py`: Search Console numbers by page type and the watch on shipped changes.
- `stamped_ids.py`: builds `priv/cardmarket/stamped_ids.tsv`, the cards' stamped versions with their Cardmarket products;
  run it again when a new set is out.

## Project conventions

- Conventions for Elixir, Ash and Phoenix are not repeated here: load the
  `elixir` skill, and read the installed packages' own rules for the topic you
  change in `deps/<package>/usage-rules.md` and `deps/<package>/usage-rules/`
  (for example `deps/ash/usage-rules/actions.md`).
- Use the existing `Req` dependency for HTTP; do not add another HTTP client.
- Keep frontend work in the standard Phoenix LiveView/assets structure.
- Use Ash-generated migrations and snapshots for Ash resource changes; do not
  hand-edit generated output unless generated SQL is demonstrably incorrect.
- `mix check` is the canonical quality gate (formatting, Ash codegen, Sobelow,
  compile warnings, unused deps, Credo, Dialyzer); `mix check --verbose` shows
  command output. The project has no automated test suite by owner decision:
  verify changes in the running app (and through the MCP tools) instead.
- Fix real Sobelow findings; use narrow, explained skips only for intentional
  findings.
- A country is its own files, found by directory (`TcgCheap.ModuleDir`); no
  shared list names it. A new region adds `lib/tcg_cheap/countries/<country>.ex`
  (its region definition, words and `TcgCheapWeb.RegionText` sentences),
  `lib/tcg_cheap/sealed/shops/<country>.ex` (its shops and the deliveries to it
  of shops abroad), its towns for the location control (`priv/geo/<country>.tsv`, GeoNames, see
  `TcgCheap.Geo.Towns`), its Gettext domain (`priv/gettext/<country>.pot` and
  `priv/gettext/*/LC_MESSAGES/<country>.po`) and
  `priv/static/images/flags/<code>.svg`. A new language adds
  `lib/tcg_cheap_web/languages/<language>.ex` and `priv/gettext/<code>/`.
- Wording recorded with the data (a contents item's `name`, a retail deal's
  `note`) is shown in the page language through the hand-kept `catalogue`
  Gettext domain. When you record a new wording, add it to
  `priv/gettext/catalogue.pot`, run `mix gettext.merge priv/gettext` and
  translate it in every language; a proper name (a set, a card) needs no entry.
- When you test production (https://tcg.cheap) in a browser, type a search
  phrase starting with `zzz` in the search bar once, so PostHog can find your
  browser and exclude it from analytics as internal traffic.

## Dependencies

- Take no release younger than 7 days: direct or transitive package, image,
  GitHub Action or tool. Most hijacked releases are found within that time.
  Hex enforces it through `cooldown` in `mix.exs`, but lets a release through
  at once when the locked version has an advisory. Check the dates of what
  changed in `mix.lock` on hex.pm.
- A younger release is allowed only as the fix of an advisory that affects this
  application, and only after reading what changed in the published package
  since the locked version. Take exactly that release and nothing else.
- For an advisory, first find which of our code reaches the flaw and with whose
  input. When it affects us and there is no fix we can take, mitigate it now:
  configuration, an input limit, or the feature switched off. Remove the
  mitigation once the fix is deployed.
- Group updates that belong together into one pull request and keep at most one
  dependency pull request open. Read the changelog of every new minor or major
  version of a direct dependency.
- Pin images by digest and GitHub Actions by commit, with the version in a
  comment. Do not add git dependencies.
- After an update run `mix check`, then open the affected views in the running
  application.
- Pull requests and commits name the advisory and the fixed version, never how a
  flaw could be used here or that production is exposed.

## Product north star

The current product north star is the Buying and Trading Guide described in
[PRODUCT.md](PRODUCT.md). Work must advance it, including its principles and
constraints, unless the product owner explicitly supersedes it.

## Repository boundaries and hygiene

- Keep credentials, uploads, generated runtime data, and dependency caches out
  of git. Keep scratch files outside the repository.
- Before committing, inspect status, diff, and recent history; stage only
  intended files. Use Conventional Commit messages. Never auto-commit unless
  explicitly requested.
- A full send ends at the merge with green checks: do not follow the
  production rollout or check production afterwards unless asked, and say in
  the report that the rollout was not followed.
- This repository is public: anyone can read its commits, pull requests,
  issues, review comments and their edit history. Write them about the code
  only: what changed, why in technical terms, and how it was verified in
  general terms. Never put in them business plans or roadmaps, market or
  competitor research, the owner's decisions or quotes, analytics or Search
  Console figures, production data volumes or prices pulled from the
  database, local paths or host names, or personal details. Keep such notes
  outside the repository.
