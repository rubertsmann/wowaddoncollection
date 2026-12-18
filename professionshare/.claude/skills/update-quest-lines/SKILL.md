---
name: update-quest-lines
description: Run the ProfessionShare quest line scraper (tools/questlines/scrape.py) that turns Wowhead guides into the shipped data of the "Quests" tab (pre-BiS quest chains such as Dungeon Set 2 / Tier 0.5). Use when asked to add a quest line or guide, refresh or re-scrape the quest line data, check a quest/step/item of a quest line, refresh the item sources dataset (where items drop, who sells them, who teaches the recipe: Core/Data/ItemSourceDataset.lua, the "More info" panel), fold the guild's looted places into it, or when the scraper fails or reports problems.
---

# Updating the quest lines

The "Quests" tab (side flap) of the main window shows quest lines read from Wowhead guides. A Python scraper builds the data. It
is a dev tool: run it by hand, it is never shipped (`tools/` is in `.pkgmeta` ignore) and never runs at build time.
Feature spec: `features/173-special-quests-pre-bis-quest-lines/spec.md`.

All commands run from `professionshare/tools/questlines` (Python 3.10+, stdlib only). Only `quests --browser` needs an
install: `pip install playwright` (it drives the installed Chrome; no browser download).

## Files
| File | What |
|---|---|
| `sources.json` | one entry per quest line: `key` (snake_case, stable: it is a saved/sent id), `url` (Wowhead guide), `section` (text of the guide's `[h2]` heading holding the parts), `sets` (optional: text of the `[h3]` with the per-class reward set lists) |
| `wowhead.py` | fetch with a file cache (`.cache/`, gitignored) and 6 s pacing (`QUESTLINES_PACE` env to change); raises `Blocked` on a bot challenge (HTTP 202 / `x-amzn-waf-action`) and never caches it; pulls markup out of `WH.markup.printHtml("...")` |
| `guide.py` | the one generic parser: line -> parts (`[h3]` with an `[h4]Quests:` list) -> steps (`[ N ]` markers) -> quests with optional `side` (A/H) and `class` |
| `quest.py` | quest page -> `{giver, ender, zone, need, money, reward, choice, requires}` (ids, coords); item page -> source kind (`c`rafted, `v`endor, `d`rop, `o`bject, `q`uest) |
| `browser.py` | `--browser` mode: a visible Chrome window (profile in `.cache/browser-profile`) that loads each page; when Wowhead shows its bot check, the person at the screen solves it and the run goes on (waits up to 5 min per page) |
| `dataset.py` | the checks (chain order against the pages' "requires", places, prerequisites outside the line) and the Lua writer |
| `scrape.py` | the CLI |
| `out/` | `<key>.guide.json`, `<key>.report.md`, `<key>.quests.json` per run (gitignored) |
| `tests/` | offline tests on hand-written fixtures (`tests/fixtures/`); never commit copied Wowhead pages or text |

## Procedure
1. **Baseline:** `python -m unittest discover -s tests`. All must pass before and after any change.
2. **Add a line (if asked):** append to `sources.json`. Open the guide once and read its `[h2]`/`[h3]` headings (the
   error of a wrong `section` lists them). No parser change is needed for a guide that follows the Wowhead step
   conventions in `guide.py`'s docstring. If one does not, extend the parser generically (a new step form), add that
   form to the fixture plus a test, and never branch on a line key.
3. **Parse:** `python scrape.py guide [--key KEY] [--refresh]`. Use `--refresh` only when the guide changed. The
   cache keeps Wowhead load low.
4. **Read the report** (`out/<key>.report.md` and the `!` lines). Each problem is either:
   - a guide mistake (e.g. one quest linked for two classes): note it, and the quest pages (next step) decide, or
   - a parser gap (a class/side with no quest for a step, 0 parts): fix the parser as in step 2.
   Paladin/Horde and Shaman/Alliance are skipped on purpose (they do not exist in Classic).
5. **Quest and item pages:** `python scrape.py quests [--key KEY]` fetches every quest of the parsed guide and every
   needed item, and writes `out/<key>.quests.json`. It prints guide/page side mismatches as `!` lines.
   - Exit 2 = Wowhead sent a bot challenge. The run stopped after that one request; all pages before it are cached.
     **Do not work around it** (no other user agent, no automated solving, no retry loop). Tell the user, then either
     run again later or, with the user at the screen, run `python -u scrape.py quests --browser` (best in the
     background with its output in a log file): the user solves the check in the Chrome window. The cache makes every
     run resume where the last one stopped.
   - Exit 1 = a page could not be parsed (layout change): fix `quest.py` generically with a new fixture + test.
6. **Lua data:** `python scrape.py lua` reads `out/` only (never fetches), writes `Core/Data/QuestLineDataset.lua`
   with every line of `sources.json` (all of them need their `quests.json`) and rewrites each `out/<key>.report.md`
   with all checks. A "guide order is wrong" problem means a quest's page requires a quest the guide puts in the same
   or a later step: check the guide and the pages, never hand-edit the Lua file. "Notes" list prerequisites outside
   the line (breadcrumb quests); they are fine unless a player cannot start the line without them.
7. **Check by hand:** `python scrape.py show --key KEY --class SHAMAN --side H` prints one character's steps and
   needed items; compare it with the guide page.
8. **After a data change:** from `professionshare/`: `luajit tests/run.lua`, then deploy
   (`python tools/pipeline/deploy.py professionshare` from the repo root) for an in-game look.

## Item sources (Core/Data/ItemSourceDataset.lua)
The same scraper and cache also fill the item sources dataset behind "More info" and the tooltip line. Three steps:
1. **List** (from `professionshare/`): `luajit tools/item-sources.lua --list [<WTF>/SavedVariables/ProfessionShare.lua ...]`
   writes `tools/questlines/out/items.list.txt`: quest line items, recipe items, products and reagents of the recipes
   proven on Forever, every item the guild looted, and the recipe spells. The saved files add the recipe index,
   catalog, found facts and loot records; without them only the shipped data counts.
2. **Scrape** (from `tools/questlines/`): `python scrape.py items --browser` reads each item page (dropped-by, sold-by,
   reward-from-q, created-by-spell) and each spell page (taught-by-npc, taught-by-item) into `out/items.sources.lua`.
   `--no-spells` skips the spell pages. Exit 2 is a bot check: solve it in the window or run again later (the cache
   resumes). More than 25 creatures make a world drop.
3. **Write** (from `professionshare/`): `luajit tools/item-sources.lua --classic tools/questlines/out/items.sources.lua`
   replaces the Classic part of the dataset (folded places stay); `luajit tools/item-sources.lua <SavedVariables ...>`
   folds the guild's looted places (`lootp`) in as `f` place keys, never a name. Then `luajit tests/run.lua` and deploy.
Item pages carry no coordinates: the dataset holds npc and zone ids (and drop chances) only.

## Rules
- The dataset holds ids and numbers only (quest, item, NPC, zone ids, coords, quantities). Names come from the game
  client, so every locale works. Guide titles and part titles from `out/*.json` are for the report only.
- Do not commit `.cache/` or `out/`. Commit `sources.json`, the scraper, its tests and the generated Lua file.
- Be polite to Wowhead: no parallel fetching, keep the pacing, prefer the cache.
- Report faithfully: paste the scraper's summary line and its problems into the feature log.
