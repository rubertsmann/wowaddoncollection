# 117 Catch a dungeon boss after the win: spec

- Status: planned
- Created: 2026-12-11
- Target version: next GuildGames minor (with 114-117)
- Owner: claude
- Links: [log](log.md) | [verify](verify.md) | [doc](doc.md) | split from [114](../114-dungeon-duels-at-the-meeting-stone/spec.md)

## Goal
After a won dungeon boss duel (116) a catch window opens: the boss's model and a rope symbol to click; the throw plays an animation and a roll decides whether the boss joins my companions.

## Background (what is known before this feature)
- The rope icon and its ring colours (`Core/Game/Catcher.lua` `ColorRing`, `StyleIcon`), the throw/escape effects
  (`/ggd caught effect`), `AzeCaught.Chance` and `RARITY_MALUS` (087), trap catches (`AzeCaught.TrapCatch`).
- 3D models only through `UI/ModelView.lua`.

## Requirements
- R1 Window: opens after a won dungeon boss duel; shows the boss's model (ModelView preset) and a rope button like
  the catch icon; closing it without clicking gives up this attempt.
- R2 Throw: a click plays the rope throw animation on the model (`Animate`, particles per `docs/ui-rules.md`), then
  the boss shrinks into the rope with a burst (it always succeeds, R3).
- R3 Catch rule: the **first** win against a boss always catches it (the click only plays the catch); later wins
  open no catch window. The right to the catch is stored at the win, so a reload before the click keeps it.
- R4 Success: the boss joins my companions like a trap catch: npc id, name, look, creature type, `worldboss`
  classification, origin = the dungeon; caught list and Collection show it.
- R5 A boss already caught (or released later) gives no second catch.

## Non-goals
- Catching trash; catching in the open world (unchanged).

## Design
- `Core/Minigames/AzeCaught.lua` (changed): `DungeonCatch(boss, roll)` like `TrapCatch`, origin `dungeon`.
- `UI/DungeonCatch.lua` (new): the window, rope button, animations.
- Data shape: the companion entry gains origin `dungeon:<key>`; older builds: check `CatchOrigin` with an unknown origin.
- Pure logic in `Core/Minigames/`; WoW calls only in `Core/Game/Api.lua`.

## Tasks
- [ ] T1 (M): `DungeonCatch` pure + the pending catch stored at the win; tests (first win, later win, reload, released).
- [ ] T2 (M): the window, rope button, throw/success/escape animations; layout test.
- [ ] T3 (S): docs, DE; in game: win -> window -> catch -> the boss in the caught list with its model.

## Review Focus (failure modes a happy-path test would miss)
1. RF1: reload between win and click -> the catch is still pending and happens once; closing the window without a
   click keeps it pending (no lost boss). T1.
2. RF2: an older build loads a dungeon-caught companion -> kept, no error. T1.
3. RF3: the boss's model id is wrong -> a fallback look, not an empty model. T2.

## Cross-cutting checklist (answer every line; "n/a: reason" is fine)
- [ ] Protocol: unchanged (local only), to confirm in build.
- [ ] Stored data: see Design "Data shape"; older builds must drop unknown keys (check the `SanitizePersisted` in use).
- [x] Trust model: n/a: no peer data.
- [ ] Localization: only ids/keys stored; texts EN/DE through `Text[...]`; boss names from the shipped data per language.
- [ ] Load order: new files placed after the modules they use (named in Design).
- [ ] Packaging: no dev tool shipped; `features/` ignored; `tools/pipeline.json` `ship` unchanged.
- [ ] UI layout: `docs/ui-rules.md` (no overlap, icons first with tooltips, particles for actions), overlap test.
- [ ] 3D models: through `UI/ModelView.lua` / `PetView.Portrait`.
- [ ] Tests: listed in Tasks.
- [ ] Docs: README, CHANGELOG, docs/status.md, doc.md.

## Decisions (user answers and design choices, newest last)
- 2026-12-11: after a successful fight a new window where you click a rope-like symbol to catch, with an animation.
  (user)
- 2026-12-11: the first win always catches the boss; later wins nothing. (user) So no escape animation is needed;
  the throw always succeeds. (claude)

## Open questions
- none
