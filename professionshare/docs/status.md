# Implementation status (updated 2026-11-28, after release 1.8.0 and the status review)

Per-feature state lives in `features/INDEX.md`; what is proven and what is open lives in each feature's `verify.md`.
This page is the short overview, not a second copy.

**Released:** up to 1.8.0. Every feature up to 050 is `done` (001, 004, 005 as obsolete) or `abandoned` (003).
Most closed at the user's status review on 2026-11-28 from live use, not from the step-by-step checklists.
014 moved to GuildGames with 015.

**Planned:** 054 party/raid portrait key icon.

**Verifying:** 055 click path gaps (built, offline suite green; in-game checklist in its verify.md); 061 mailbox order
panel (built, offline suite green, emulator screenshot; in-game and two-member checks open, see its verify.md). 062 reagent tree in mail compose (built, offline suite green, emulator screenshot; in-game check open). 063 mail
panel inline compose and scroll lists (built, emulator screenshots; in-game check open). 064 Auctionator prices in
mail compose (built, offline suite green, emulator with a stand-in Auctionator; in-game check open).

**Released in 2.0.0 (2026-12-03), not yet checked in game:** 065 guild-only sync (protocol 3.0, hard cut) and the sync status button: offline suite green,
traffic simulation 216 chunks sent vs 601 on 2.11; in-game and two-member checks open (its verify.md). The
announcement release before the cut was skipped (the user chose the full cut). 068 reagent cost tree in the Recipes tab (UI only): offline suite
green; in-game check open (its verify.md).

**2.1.0:** 069 recipe discovery (protocol 3.1, schema unchanged): recipe index from the client, passive
trainer / vendor / bag / learned readers, found records synced, "Show" menu (Mine only, Not learned), "Found recipes"
mode, dataset tool, dev view `/psd discovery`: offline suite green; index, bag reader and Not learned click checked in
game; the rest accepted by the user (its verify.md).

**2.2.0:** 070 recipe sources in the detail panel and drop sources (protocol 3.2, schema unchanged): "Learn it from" for
every selected recipe, loot reader (creature, object, fishing), drops in `found.d`, dataset tool merges drops: offline
suite green; in-game and two-member checks open, released on the user's request (its verify.md).

**2.3.0:** 072 guild profession levels table (UI only): Misc Items "Professions" mode, sortable, player and
profession checkbox filters: offline suite green; checked in game by the user (its verify.md).
073 trainers table (UI only): Misc Items "Trainers" mode from the found trainer facts, profession filter: offline suite
green; checked in game by the user, B012 fixed on the way (its verify.md).

**2.4.0:** 074 opt-in sharing and Privacy settings (protocol and schema unchanged): first-open question, "only
read" mode, per-kind switches: offline suite green (523); in-game and two-member checks open (its verify.md).

**2.5.0:** 075 craft cost and flip columns (UI only): offline suite green (543); in-game check open (its verify.md).

**2.6.0:** 084 lockbox sending to rogues (protocol 3.3, schema 10): built, offline suite green
(607); the in-game and two-member checklist (box ids and skills, Pick Lock on a bag slot, loot reading, auto-take) is
open in its verify.md.

**2.7.0:** 089 lockboxes: unlock and send back (protocol and schema unchanged): the rogue unlocks the boxes and
mails them back, no opening or loot logging; offline suite green (614), emulator scenes clean; in-game checks open
(its verify.md).

**2.8.0:** 099 lockbox options all off by default in their own Options section Lockbox mail, order mails a separate option (Options > Mailbox; protocol and schema unchanged):
offline suite green (615); options page and mailbox confirmed in game by the user; the inbox check with real lockbox mail is open.

**2.9.0:** 125 Players filter in the Recipes tab (UI only; protocol and schema unchanged): offline suite
green (628), simulator screenshot at the minimum width; in-game check open (its verify.md).

**2.10.0:** 131 modifier clicks on recipes, items and player names (UI only) and 132 buy list from the recipe overview
(UI + local setting `db.ui.buyListRecipes`; protocol and schema unchanged): offline suite green (647); in-game checks
open (their verify.md).

**2.11.0:** 133 side flaps with icons and the hammer minimap icon, 134 change log window, 135 footer (sync light and
profession buttons below the table), 136 filter row (search first, profession multiselect), 137 request icon (all UI
only; protocol and schema unchanged): offline suite green (661); the user looked at them in game and signed off
(2026-12-16).

**Bugs:** `bugs/INDEX.md` (B003: the cooldowns grid is sometimes confusing; what exactly is open).

Never run: two real members syncing over a full evening (the original soak test).

## Publishing

* CurseForge project (slug `guild-talentshare`), files uploaded **manually** from `dist/ProfessionShare-<version>.zip`
  (`TalentShare-*.zip` up to 0.7.3), built by `tools/package.ps1`: https://legacy.curseforge.com/wow/addons/guild-talentshare
* GitHub: https://github.com/rubertsmann/wowaddoncollection
* The automated release (`.github/workflows/release.yml`) is NOT active: it needs `## X-Curse-Project-ID` in the TOC and
  the repo secret `CF_API_TOKEN`, and it does not fetch LibGuildSync.

## Design differences from the original plan (`eval/plan.md`, historical)

* No AceComm / LibSerialize / ChatThrottleLib. Messages are chunked at 225 bytes with header `id|idx|total|`; sends are
  paced (now through LibGuildSync).
* Sync is pull-based: HELLO carries my record revision; peers `WANT` my snapshot when theirs is older.

**2.12.0 (2026-12-17, beta):** 173 pre-BiS quest lines (Quests flap, quest line popup, item right-click menu, quest
item sharing off by default; protocol 3.4 additive, schema 11): offline suite green, the Quests tab and popup checked
in game by the user; bag/bank scan with real items, the right-click menu and two-member sync still open (its verify.md).

**Unreleased (2.13.0):** 175 item sources built (observed blue+ drops, `lootp` sync protocol 3.5 additive, schema 12,
Misc Items "Drops" mode, tooltip line, `/ps lootp`, shared right-click item menu, "More info" panel with D/F badges
and mismatch flags, `tools/item-sources.lua`, `scrape.py items`): offline suite green (716) and scraper tests OK
(46); the T1 probe, the in-game and two-member checks and the first real scrape are open (its verify.md).

**Unreleased:** 194 loot and quest tracking behind one option, off by default (no protocol or schema change): offline
suite green (770); the in-game check is open (its verify.md).
