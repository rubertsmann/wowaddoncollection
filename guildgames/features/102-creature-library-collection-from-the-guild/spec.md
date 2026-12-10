# 102 Creature library collection from the guild: spec

- Status: verifying (built, offline green; in-game check open; not committed)
- Created: 2026-12-10
- Target version: after 101
- Owner: claude
- Links: [log](log.md) | [verify](verify.md) | [doc](doc.md)

## Goal
A maintainer-only button (next to the member builds button) asks every online guild member's client for the
creatures it knows that the shipped library lacks or knows differently; the answers are kept in the maintainer's
saved data (the build that asked) and feed the next generated `Core/Data/CreatureData.lua`.

## Requirements
- R1: The button shows only for the maintainer (`Model.IsBuildViewer`, a name hash, no name in the repo), bottom left
  beside the member builds button; its tooltip shows the last collection (when, how many members answered, new
  creatures).
- R2: A request goes on GUILD (`CREQ {id, lib}`: its time and the shipped data version). Clients answer only a request
  from the maintainer (sender name checked, server-given), not older than 120 s, at most once per 10 minutes, after a
  random 0-20 s pause.
- R3: An answer (`CLIB {to, id, p, of, loc, e}`) carries only creatures (from the learned part and every character's
  seen list) that the shipped library lacks or knows less of, at most 60 per part, 3000 in all; a client with nothing
  new sends one empty part.
- R4: The maintainer's client validates every entry (allow-list, clamps, names with "|" or over 64 bytes dropped) and
  stores them in `db.creatures.collected` with how many members reported each one, plus the newest request's summary;
  only parts of its newest request, each once per member.
- R5: The generator (`tools/creature_library.lua`) merges the collected part too.
- R6: Players can see that their client answered (one chat line per request) and can turn answering off in the
  options.

## Non-goals
- No automatic update of NPC teams in a running version: new data only arrives with the next addon version.

## Design
- Protocol 2.4, additive: `CREQ`, `CLIB` (older peers drop unknown types).
- Files: `Core/Minigames/CreatureCollect.lua` (new, pure: request, answer, receive, summary, stored checks),
  `Core/Game/CreatureShare.lua` (new, client: send with a pause, chat line, setting `db.ui.creatures.share`),
  `Core/Net/Sync.lua` + `Core/Net/Communication.lua` (handlers), `Core/Base/Init.lua` (2.4),
  `Core/Minigames/CreatureLibrary.lua` (keeps `collected` and `last` on load), `UI/Window.lua` (button),
  `UI/AzeCaughtOptions.lua` (setting), `tools/creature_library.lua` (merges `collected`), `docs/protocol.md`.

## Tasks
- [x] T1 (M): messages, sanitize, diff, budget. Verify: test.
- [x] T2 (S): button and tooltip. Verify: test_load, in game.
- [x] T3 (S): generator merges collected entries. Verify: test.
- [x] T4 (S): option, chat line, docs. Verify: in game with a second member.

## Review Focus
1. RF1: a request from anyone else than the maintainer -> no answer. T1
2. RF2: a huge or garbage answer -> dropped field by field, capped per member. T1
3. RF3: many members answer at once -> each within its own budget; the guild's other messages still go. T1

## Cross-cutting checklist (answer every line; "n/a" with a reason is fine)
- [x] Protocol: 2.4 additive (two new message types).
- [x] Stored data: `db.creatures.collected` and `db.creatures.last` (the asking build), optional, checked on load.
- [x] Trust model: answers validated by allow-list; names stripped and truncated; only the maintainer asks.
- [x] Localization: the button tooltip and the chat line in deDE.
- [x] Load order: CreatureCollect after CreatureLibrary; CreatureShare after Duels (before Events).
- [x] Packaging: unchanged.
- [x] UI layout: the button beside the member builds button (no overlap).
- [x] 3D models: n/a.
- [x] Tests: tests/test_creature_collect.lua.
- [x] Docs: protocol.md, README (what is sent and to whom), CHANGELOG.

## Decisions (user answers and design choices, newest last)
- 2026-12-10: user: a maintainer button like the version button asks every client to dump its library; collected in
  the dev build; NPC teams may change between versions because of it.
- 2026-12-10: claude: clients send only what the shipped library lacks or has differently (traffic), and players can
  turn answering off.

- 2026-12-10: claude (DEVIATION): the dev build talks on its own prefix (`GGamesDev`), so live clients never hear a
  request from it. The button works in either build and the answers are kept in the build that asked; the generator
  reads both saved files. Collecting from the guild needs the live build, and the members need a version with 2.4.
- 2026-12-10: claude: answers come from every character's seen list as well (the guild's existing data), not only the
  learned part, which starts empty with 100.

## Open questions
- none
