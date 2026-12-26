# 199 First steps tour with the helper arrow: spec

- Status: verifying
- Created: 2026-12-26
- Target version: next release
- Owner: claude
- Links: [log](log.md) | [verify](verify.md) | [doc](doc.md)

## Goal
The red helper arrow of the first steps leads a new player through every part of the addon, with a short explanation at
the arrow.

## Requirements
- R1: The tour has a step for every tab of AZEcaught and every game, and for the pet view, the window's AzeCoin display,
  leaderboard, change log, size grip and small-view button. A new tab or game without a step fails a test.
- R2: Each step shows the arrow at the thing itself and a note with a short text, "n/22", back, next and close.
- R3: Next and Back open the place of that step. If the player went elsewhere, the arrow shows the way back.
- R4: New players get the tour by themselves; who already played (a caught creature, a game record, the arena guide
  begun) does not. `/gg tour` and Options > AddOns > GuildGames AZEcaught > "Show the tour" start it for everyone,
  `/gg tour off` ends it.
- R5: Things that only show up later (rope items, dungeon bubble, duel buttons, inn, box, care rings, training, the
  arrows between companions) get a one-time tip after the tour, when they are first on the screen.
- R6: The two older arrows (first rope throw, first arena fight) say in a few words what to do.
- R7: The tour waits in combat, instances, running games, duels and while the question about other guilds is shown.
- R8: Texts are in English and German.

## Non-goals
- No forced steps, no rewards, no blocking of clicks. No reaction to a step being "done" in the game.

## Design
- `Core/View/Tour.lua` (new, pure): steps, tips, saved state, note layout, placement on the screen.
- `UI/HelperArrow.lua` (new): the arrow and its label, shared by the tour, the arena guide and the rope arrow.
- `UI/TourArrow.lua` (new): finds the target, draws arrow and note, `/gg tour`.
- `UI/AzeCaughtPanel.lua`, `Core/Game/Catcher.lua`: labels; the arena guide rests while the tour points at something.
- `UI/AzeCaughtOptions.lua` (button), `UI/DungeonBubble.lua` (exposes its widgets), TOC, `Locales/deDE.lua`.
- Data shape change: `db.ui.tour = { step = <step key>|"done", tips = { [tip key] = true } }`, account-wide, additive.
- Message shape change: none.

## Tasks
- [x] T1 (M): pure steps, state, layout, placement. Verify: `test_tour.lua`
- [x] T2 (M): arrow, note, `/gg tour`, options button. Verify: `test_load.lua` (tour), `test_options_layout.lua`
- [x] T3 (S): words at the two older arrows. Verify: `test_load.lua`
- [x] T4 (S): German, README, change log, docs. Verify: `test_tour.lua`, `test_comments.lua`
- [ ] T5 (S): in-game check. Verify: checklist in verify.md

## Review Focus (failure modes a happy-path test would miss)
1. RF1: target at a screen edge or corner -> note and arrow stay on the screen and never cover the target. Pinned by: T1
2. RF2: window closed or another game opened during the tour -> way back, not a lost arrow. Pinned by: T2
3. RF3: the shop and other tabs locked before the first catch -> the note says so, the tour goes on. Pinned by: T2
4. RF4: the client hides a frame's place or visibility -> nothing shown, no error. Pinned by: T2
5. RF5: broken saved values -> repaired. Pinned by: T1

## Cross-cutting checklist (answer every line; "n/a: reason" is fine)
- [x] Protocol: unchanged, nothing is sent
- [x] Stored data: schema unchanged; `ui.tour` is additive and repaired on read
- [x] Trust model: n/a, no peer data
- [x] Localization: all texts through `Text`, German added
- [x] Load order: `Tour.lua` after `DuelModel.lua`, `HelperArrow.lua` after `Helpers.lua`, `TourArrow.lua` after the
  views it points at
- [x] Packaging: only new files listed in the TOC
- [x] UI layout: pure note layout and placement with overlap tests
- [x] 3D models: n/a
- [x] Tests: `tests/test_tour.lua`, one load test
- [x] Docs: README, CHANGELOG, doc.md

## Decisions (user answers and design choices, newest last)
- 2026-12-26: the user asked to implement it directly ("make it that it shows all features of the application and with
  little explanations on the arrow", "till everything is implemented"), so no plan approval was asked for.
- 2026-12-26: who already played is not interrupted; the tour is one command or click away for them.
- 2026-12-26: things not on the screen during the tour become one-time tips instead of steps without a target.

## Open questions
- Does the arrow texture show up (needs: game)? It is the one the arena guide already used, with a plain fallback.
