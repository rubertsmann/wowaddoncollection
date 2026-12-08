# 087 Catch chance by kill speed: spec

- Status: verifying
- Created: 2026-12-08
- Target version: next GuildGames minor (after 1.3.0)
- Owner: claude
- Links: [log](log.md) | [verify](verify.md) | [doc](doc.md) | bugs [B016](../../bugs/B016-catch-line-names-the-creature/bug.md), [B017](../../bugs/B017-catch-chance-always-20-percent-and-charms-do-not-change-it/bug.md)

## Goal
The AZEcaught catch chance comes from how fast the enemy dies after the rope is thrown, not from its health (which this
client hides everywhere), so the roll is no longer a flat 20% and Steady Hand has an effect.

## Requirements
- R1: The roll's chance is 90% (CHANCE_AT_BEST) for a death up to 1.0 s (BEST_TIME) after the throw, falling linearly to
  20% (CHANCE_AT_WINDOW_END) at 3 s (CATCH_WINDOW); minus the rarity malus (elite 5, rare 10, rare elite 15, boss 25
  points), never below 5%. An unknown time counts as the window's end, a negative one as 0.
- R2: The health never changes the chance; a hidden health no longer means 20%. A readable health above 35% still
  refuses the throw.
- R3: Steady Hand equipped: the best time is 1.5 s.
- R4: The rope ring is plain (dark) before the throw and takes the colour of the live, falling chance while the rope is
  out (green -> red). No best-moment pulse or ping. The tooltip names the best chance before the throw and the chance
  now while armed.
- R5: A slipped catch line names the chance and the seconds from throw to death; the roll journal line carries
  `elapsed`, `chance`, `timeChance`, `bestTime`.
- R6: The catch / slip / too-slow lines name the creature: the unit's name, else the name kept at the throw, else the
  collection's (B016).
- R7: Traps pay the reward of a 0 s catch (unchanged in value: the best-moment reward). Dev `/gg caught chance` shows the
  time breakdown.

## Non-goals
- No change to the throw window (3 s), the cooldown, the rarity malus, the reward formula or the other charms.
- No attempt to read the hidden health (feature 039 found none readable).

## Design
- Files touched: `Core/Minigames/AzeCaught.lua` (changed: Chance/BestTime/ThrowQuality by time, Throw keeps a known
  name, OnDeath rolls by elapsed), `Core/Game/Catcher.lua` (changed: CheckDeath, OnDeath name fallback + KnownName,
  ColorRing, StyleIcon plain ring, tooltip, escape line, dev chance; ping leftovers removed), `Core/Minigames/Items.lua`
  (Steady Hand value 1.5 + text), `Locales/deDE.lua`, `README.md`, `CHANGELOG.md`.
- Data shape change: none stored (throw records are session-only; the charm id stays).
- Message shape change: none (the chance is local).
- Pure logic lives in: AzeCaught.lua; WoW calls only in `Core/Game/Api.lua`.

## Tasks
- [x] T1 (M): Chance by elapsed seconds, rarity and floor unchanged. Verify: test_azecaught curve + rarity tests.
- [x] T2 (S): OnDeath rolls with the elapsed time and returns it. Verify: "the roll uses the time to the death, not the health".
- [x] T3 (S): Steady Hand = 1.5 s best time. Verify: test_item_batch charm effects.
- [x] T4 (M): ring: plain before the throw, live colour while armed (Catcher.ColorRing in OnUpdate). Verify: test_load icon style block.
- [x] T5 (S): escape line with seconds, tooltip texts, deDE. Verify: test_store_and_locale (locale keys).
- [x] T6 (S): name fallback (B016). Verify: test_load catch-line block.
- [x] T7 (S): README, CHANGELOG, dev chance command. Verify: test_load runs `/gg caught chance`.
- [ ] T8 (S): in-game check (verify.md checklist). Verify: user.

## Review Focus (failure modes a happy-path test would miss)
1. RF1: clock went back / death seen before the throw clock -> counts as 0 s, never above 90%. Pinned by: T1 (Chance(-1)).
2. RF2: death seen late by the 0.2 s poll -> elapsed slightly high, chance slightly low; after the window -> "late", no roll. Pinned by: T2 + existing "too late" test.
3. RF3: no pulse/ping storm: every icon now has a "best" chance before the throw. Pinned by: T4 (pings = 0).
4. RF4: a hidden name at throw and death -> collection name, never a secret value in chat. Pinned by: T6.

## Cross-cutting checklist (answer every line; "n/a: reason" is fine)
- [x] Protocol: unchanged: the chance and the throw are never sent.
- [x] Stored data: unchanged schema; Steady Hand keeps its id, only its catalog value changed.
- [x] Trust model: n/a: no peer data involved.
- [x] Localization: two new keys and one changed key (escape line, tooltip, Steady Hand effect) in deDE; enUS is the key.
- [x] Load order: n/a: no new file.
- [x] Packaging: n/a: no new file.
- [x] Tests: rewritten chance/quality tests, new time-roll test, plain-ring and catch-line blocks in test_load.
- [x] Docs: README, CHANGELOG (Unreleased), doc.md.

## Decisions (user answers and design choices, newest last)
- 2026-12-08: "change the chance mechanic from "hp" to - started catch - to death, this also aligns it with high crit
  classes." (the health is hidden on this client, so every roll was 20%)
- 2026-12-08: numbers: best 90% up to 1 s, 20% at 3 s, Steady Hand 1.5 s (claude's pick, keeps the old 20%..90% range).
- 2026-12-08: the ring stays plain until the throw, so its colour only means "the clock runs" (user: "yeah that makes sense").

## Open questions
- Are 1 s / 3 s fair for melee and casters alike? (needs: user, after play)
