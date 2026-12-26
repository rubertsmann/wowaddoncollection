# 200 Rename to AzeCaught, Companion Surfer and Companion Survivor: spec

- Status: verifying
- Created: 2026-12-26
- Target version: next minor after the open 195-199 work
- Owner: claude
- Links: [log](log.md) | [verify](verify.md) | [doc](doc.md)

## Goal
Players see one product, **AzeCaught**, with the games **Companion Surfer** and **Companion Survivor**, and lose no data.

| Today | New | German today | German new |
|---|---|---|---|
| GuildGames (addon) | AzeCaught | GuildGames | AzeCaught |
| AZEcaught (spelling) | AzeCaught | AZEcaught | AzeCaught |
| Survivor Dash | Companion Surfer | Überlebens-Sprint, Survivor-Dash-... | Companion Surfer |
| Survivor | Companion Survivor | Überleben, Survivor-... | Companion Survivor |
| Companion Dash | unchanged | - | - |

"AzeCatch" (any case, space, dash or underscore) has no hit left in the repo, file names included. It is still the public
name on CurseForge ("Guild Pet Fights - AzeCatch", and in the summary). In the addon only the spelling AZEcaught is left.

## Requirements
- R1: no text the player can see says AZEcaught; it says AzeCaught (EN and DE).
- R2: no text the player can see says GuildGames: addon list, minimap button, chat lines, guild chat announcements,
  key binding header, options page, version messages, dialogs, README. Exception: change log history (D3).
- R3: Survivor Dash is shown as Companion Surfer everywhere, EN and DE.
- R4: Survivor is shown as Companion Survivor wherever it names the game, EN and DE, and on the skills page.
- R5: an update keeps every companion, item, AzeCoin, board, setting, key binding and minimap position.
- R6: updated and not yet updated guild members keep syncing.
- R7: `/gg` (dev `/ggd`) works as before; `/azecaught` (dev `/azecaughtdev`) replaces `/guildgames`.
- R8: the options page is called "AzeCaught", not "AzeCaught AzeCaught".
- R9: an offline test fails when an old name returns to a displayed string.
- R10: the CurseForge project name, summary and description say AzeCaught, name the games by their new names and describe
  the addon as it is now ([curseforge-listing.md](curseforge-listing.md)).

## Non-goals
- No change to game rules, balance or payouts.
- No rename of internal names (D1): AddOns folder and TOC file `GuildGames`, `GuildGamesDB`, prefix `GGames`, frame names,
  binding ids, game and board keys (`survivor`, `dash`, `lanes`, `subway`), Lua modules, the repo folder `guildgames/`,
  tags `guildgames/v*`.
- No edits to old feature folders, bugs, CHANGELOG or RELEASE_NOTES sections.

## Design
- **Why the folder stays:** the game saves data in a file named after the AddOns folder. A folder `AzeCaught` would start
  with an empty file and cannot read `GuildGames.lua`, so every player would lose their companions.
- **Title apart from identity:** `Addon.Setup` derives everything from `options.name`. New optional `options.title`
  (default: `name`) feeds only `addon.TITLE` and the long slash command. `name` keeps feeding SavedVariables, frames
  and the slash key. ProfessionShare passes no title and does not change.
- **Dev TOC:** `wowpipe.py` `dev_toc` writes `## Title: <name> (dev)`; it takes the live TOC's title instead.

Files:
- `libguildsync/LibGuildSync/Addon.lua`, `libguildsync/tests/test_addon.lua`: `title` option. MINOR: 13 is not released
  yet, so it goes into 13 if 198 still is unreleased then, else 14 (pinned in every module file).
- `Core/Base/Init.lua`: `title = "AzeCaught"`. `GuildGames.toc`: `## Title: AzeCaught` and new Notes.
- `tools/pipeline/wowpipe.py`, its tests and README: dev title from the live TOC.
- Displayed AZEcaught: `Core/Minigames/AzeCaught.lua:183`, `UI/AzeCaughtOptions.lua:535` (both become `addon.TITLE`, no
  suffix), `Core/Game/Catcher.lua`, `ChallengeTracker.lua`, `UI/Window.lua`, `UI/GamesTab.lua` and other `Text[...]` keys.
- Displayed GuildGames: `Core/Game/ChallengeTracker.lua:45,47`, `Core/Game/Events.lua:86`, `Core/Net/Communication.lua:39-43`,
  `UI/ArenaView.lua:482`, `UI/DuelInvite.lua:85,296`, `UI/OutsideDuelsPrompt.lua:42`, `Catcher.lua:484` (fallback).
- Game names: `Core/Data/Boards.lua:45-46`, `Core/View/Model.lua` (90, 97, 116, 119, 462-463, 1251-1260), `Core/View/Tour.lua:48,52`,
  `UI/GamesTab.lua:892-893`, `UI/ShopView.lua:132`, `UI/Window.lua` minimap tooltip, `Core/Minigames/Items.lua:180-181` (text only).
- `Locales/deDE.lua`: the English text is the key, so key and code change in the same step.
- `docs/survivor-skills.html` and its template or generator: title and heading.
- `README.md`, root `README.md`, and the `description` text of the `guildgames-*` and `release` skills.
- Data shape change: none. Message shape change: none.

## Tasks
- [x] T1 (S): baseline: guildgames, libguildsync, pipeline and `survivor` (npm) suites, run side by side. Verify: verify.md.
- [x] T2 (S): `title` option in LibGuildSync. Verify: `test_addon.lua`: with a title only TITLE, Print and the long slash
      change; without one nothing changes; professionshare suite green.
- [x] T3 (S): dev TOC title from the live TOC. Verify: pipeline tests.
- [x] T4 (S): `tests/test_names.lua` (R9), written first and failing: scans `Text[...]` keys, locale values, board and item
      names and the TOC for the old names; allows `ChangeLog.lua` history and an explicit list of internal ids.
- [x] T5 (M): AzeCaught: Init, TOC, options page, all AZEcaught and GuildGames texts, EN and DE. Verify: test_names, `test_load`
      (identity values unchanged), `test_options_layout`.
- [x] T6 (S): Companion Surfer, EN and DE. Verify: test_names, `test_lanerunner`, `test_games_ui`.
- [x] T7 (M): Companion Survivor, EN and DE, read line by line (Survivor is also a module name, so no search and replace).
      Verify: test_names, `test_daily_cap`, `test_items`, `test_tour`.
- [x] T8 (S): longest new labels fit (pool tooltip, boards, history, shop card, German). Verify: layout tests, in-game look.
- [x] T9 (S): skills page rebuilt under the new name with the `guildgames-survivor-skills-page` skill.
- [x] T10 (S): READMEs, skill descriptions, CHANGELOG "Unreleased", doc.md, player note: "GuildGames is now AzeCaught, your
      progress stays, `/gg` still works".
- [x] T11 (S): all suites again, then dev deploy. A TOC change needs a game restart. In-game checklist to the user.
- [x] T12 (S): the uploaded file's display name on CurseForge says "AzeCaught X.Y.Z" (now "GuildGames X.Y.Z", see
      `tools/pipeline/upload-curseforge.ps1`); the zip name stays. Verify: `-DryRun` output.
- [x] T13 (S): CurseForge pages, right after the release upload: `#/projects/1815339/general` (project name, summary) and
      `#/projects/1815339/description` (text from [curseforge-listing.md](curseforge-listing.md)). Check the text against the released version
      first, show the user the final text, press Save only after their yes. Verify: the public project page.

## Review Focus (failure modes a happy-path test would miss)
1. RF1: old `GuildGamesDB` loaded by the renamed build -> all data there. Pinned by: T5 (`test_load`).
2. RF2: a Text key changed in code but not in deDE -> German falls back to English unseen. Pinned by: T4 (every changed key
   has a German entry).
3. RF3: a rename hits an id (`survivor`, `dash`, `subway`, a binding name) -> lost records or key bindings. Pinned by: T4, T5.
4. RF4: ProfessionShare embeds the same library -> its title and `/professionshare` must not change. Pinned by: T2.
5. RF5: the dev build still says GuildGames, because the pipeline builds its title. Pinned by: T3.
6. RF6: the listing is renamed before the addon -> players install "AzeCaught" and find GuildGames. Pinned by: T13 order.

## Cross-cutting checklist (answer every line; "n/a: reason" is fine)
- [x] Protocol: unchanged; prefix and message shapes stay.
- [x] Stored data: `Store.SCHEMA` unchanged, no migration; same folder and SavedVariables.
- [x] Trust model: n/a, no new peer data. The guild chat line is plain text; no code of ours reads the "[GuildGames]" tag.
- [x] Localization: ids stored and sent stay; EN keys and DE entries change together.
- [x] Load order: unchanged; no new shipped file.
- [x] Packaging: `ship`, `savedVariables` and `dev.replace` unchanged; dev title rule changes (T3). Zip stays `GuildGames-<version>.zip`.
- [x] UI layout: longer names in tooltips, boards and history; game buttons are icons (T8).
- [x] 3D models: n/a, none touched.
- [x] Tests: new `tests/test_names.lua`; adversarial: old names in DE values, ids that must stay.
- [x] Docs: README, CHANGELOG, doc.md, skills page.

## Decisions (user answers and design choices, newest last)
- 2026-12-26: names AzeCaught, Companion Surfer, Companion Survivor (user).
- 2026-12-26: D1 displayed names only, internal ids stay (proposed: a folder rename would lose every player's data).
- 2026-12-26: D2 the new names are the same in German (proposed: they are product names).
- 2026-12-26: D3 change log history keeps the old names; new entries use the new ones (proposed, as in the ProfessionShare rename).
- 2026-12-26: D4 the companion tab keeps the name AzeCaught, so "AzeCaught > Arena" in texts stays right (proposed).
- 2026-12-26: the CurseForge name and description are part of this feature (user).
- 2026-12-26: D5 the slug stays `guild-pet-fights`, so existing links keep working (proposed).
- 2026-12-26: D1 to D5 accepted (user: "go ahead implement").
- 2026-12-26: D6 the item keeps its name Survivor Bomb (German now Survivor-Bombe); only its effect text names the game.
- 2026-12-26: D7 the minimap tooltip line is now "Companions, duels and minigames for your guild": it no longer lists games.
- 2026-12-26: D8 a wallet history line shows its full text on hover: cut off, the three "Companion ..." boards look alike.

## Open questions
- none
