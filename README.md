# WoW Housing Crafting Planner

A small local-only Rails app to plan crafting of **World of Warcraft: Midnight** profession
housing decor — so you don't over-farm. Browse decor by expansion, see a single aggregated
materials shopping list, and tick off items you bought at the Auction House to drop their
materials from the list.

Decor and recipe data is harvested directly from Blizzard's Game Data API (the "House Decor"
recipe categories), so reagents, quantities, lumber, and professions are authoritative.
(The project originally seeded from Shaylynn Hayes' [community list](https://www.shaylynnhayes.com/a-complete-list-of-profession-craftable-housing-decor-for-world-of-warcraft/),
kept at `db/seed_data.article.bak.json` for reference.)

## What it does

- **12 expansions** (Classic → Midnight), each with its signature lumber type.
- Per expansion: an aggregated **shopping list** of every reagent needed to craft all the
  decor you haven't bought yet.
- Click **✓ I already have it** on an item to remove its reagents from the list — persisted to
  the database, so it survives restarts. Toggle back any time.
- **Lumber floor:** each expansion has a 250-lumber gathering achievement. The list always
  shows you to farm at least 250 of that expansion's lumber, even if crafting needs less.
  Lumber is account-bound (never on the Auction House), so it's always farm-only.
- Filter items by profession.
- **Auction House pricing** (optional): pulls live prices from the Blizzard API so each
  reagent, item, and the shopping-list grand total show a gold cost (rounded to gold).
- **Buy vs. craft**: also fetches each finished decor item's lowest buyout on *your realm's*
  Auction House and shows it next to the craft cost — with a "💸 cheaper to buy" badge on the
  rare item that costs less to buy outright than to craft from reagents.

## Auction House prices (Blizzard API)

Pricing is optional and refreshed from the command line.

1. Create a client at https://develop.battle.net/access/clients and copy `.env.example`
   to `.env`, filling in `BLIZZARD_CLIENT_ID` / `BLIZZARD_CLIENT_SECRET`, your
   `BLIZZARD_REGION` (`us` / `eu` / `kr` / `tw`), and `BLIZZARD_REALM_SLUG` (your realm,
   for finished-item prices). The `.env` file is gitignored.
2. Refresh prices whenever you like:

   ```bash
   bin/rails blizzard:sync     # prices + decor ownership (the everything command)
   bin/rails blizzard:prices   # just refresh prices
   bin/rails blizzard:decor    # just sync decor ownership from your character
   ```

### Decor ownership (auto "already have it")

Set `BLIZZARD_CHARACTER_NAME` and `blizzard:sync` reads your character's in-game decor
collection and marks the matching craftable items as owned. It's **additive** — it only ever
marks items owned, never un-marks one, so your manual curation can't be lost to a name-match
miss. (Decor is matched by name; it agreed with every manually-set flag at build time.)

### Automatic 2-hour refresh (launchd)

A background job refreshes prices + decor every 2 hours. Manage it with:

```bash
launchctl bootout   gui/$(id -u)/com.wow-housing.sync   # disable
launchctl bootstrap gui/$(id -u) ~/Library/LaunchAgents/com.wow-housing.sync.plist  # enable
launchctl kickstart -k gui/$(id -u)/com.wow-housing.sync # run once now
```

It runs `bin/sync-cron` and logs to `log/cron-sync.log`.

### Backups

Your owned/achievement data lives only in `storage/development.sqlite3`. Snapshots are kept in
`backups/` (a full `*.sqlite3` copy + a readable `owned_snapshot.*.json`). Restore with:
`cp backups/wow-housing-db.<timestamp>.sqlite3 storage/development.sqlite3`.

How it works: reagent and item names are resolved to Blizzard item IDs once (cached), then
two requests price everything — the region-wide commodities dump (reagent costs) and your
realm's auctions (finished-item buyouts). So a full refresh is just a few API calls, well
within rate limits. Pages show "prices updated N ago". Brand-new Midnight items Blizzard
hasn't published yet (and account-bound lumber) simply show no price until they appear on
the live API.

## Quickstart (fresh clone)

```bash
bundle install
cp .env.example .env        # then fill in your Blizzard API creds, region, realm, character
bin/rails db:prepare        # create + migrate
bin/rails db:seed           # load the 305 decor items (no ownership — clean slate)
bin/dev                     # starts Rails + Tailwind; open http://localhost:3000
```

Ownership is per-machine and lives only in your local database — it's never in the repo, so
each person starts fresh and marks (or auto-syncs) their own collection. Auction House prices
and decor auto-sync are optional; without Blizzard credentials the app still works, just
without gold prices or automatic ownership.

## Re-importing / refreshing the decor data

The decor data lives in `db/seed_data.json`, harvested from the Blizzard recipe API:

```bash
bin/rails blizzard:harvest   # re-pull all House Decor recipes into db/seed_data.json
bin/rails db:seed            # rebuild items from it (authoritative)
```

Modern recipes (Dragonflight onward) only expose lumber as a fixed reagent in the API — the
rest live in choosable "modified crafting" slots the API doesn't enumerate. `blizzard:harvest`
backfills those from two sources, in priority order: the original community article, then
`db/manual_reagents.json` (exact reagents + quantities sourced from Wowhead's `createdby`
data, for brand-new items neither the API nor the article covers).

`db:seed` rebuilds the item list to match the API exactly (so corrections flow through) while
preserving your "already have it" flags by matching name/profession/expansion. Any flag that
can't be matched after a data change is printed at the end so you can re-flag it. Run
`blizzard:harvest` again whenever Blizzard publishes more Midnight decor — it'll appear on the
next seed.
