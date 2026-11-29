# 058 Final Trap: spec

- Status: verifying
- Created: 2026-11-29
- Target version: 0.18.0
- Owner: claude
- Links: [log](log.md) | [verify](verify.md) | [doc](doc.md)

## Goal
A fourth Magic Trap, the Final Trap (9999g, one owned at most), that catches every rank including world bosses, with no
fight needed, outside dungeons and never an NPC of the player's own faction; plus `/gg gift`, which gives one Final Trap
once per account, and a check command to compare the live values in a town.

## Requirements
- R1: catalog entry `trapFinal` (group catch, kind trap, tier `worldboss`, price 9999g, stack 1); the three other traps
  still refuse world bosses.
- R2: the Final Trap catches normal, elite, rare, rare elite and world boss NPCs.
- R3: the Final Trap needs no fight: an NPC not fighting me is caught; the other traps still refuse it (`nofight`).
- R4: the Final Trap refuses an NPC of my own faction (`faction`); an NPC without a faction or of the other/neutral faction
  is allowed; my own faction unreadable: refused.
- R5: the other trap checks stay: unknown, already rolled/thrown, tapped by others, dead, dungeons/raids; a refusal keeps
  the trap.
- R6: the catch-items row greys the Final Trap out with the refusal text (tier or faction) on the target.
- R7: `/gg gift` (dev `/ggd gift`) gives one Final Trap once per account; refused when already claimed, when one is
  already owned (the gift is not used up), and in read-only sessions.
- R8: the gift mark is validated on load (unknown ids or non-true values dropped).
- R9: (removed after the in-game check) `/gg caught trapcheck` was a one-off helper for the town check; it was taken
  out again in the release cleanup (its verdicts ignored players, the dead and the hostile flag).
- R11: never a player and never an NPC I cannot attack (the hostile check, bug B006).
- R10: texts EN + DE; README, CHANGELOG.

## Non-goals
- Hiding `/gg gift` from the word list LibGuildSync prints for an unknown command (that list is built in the library;
  changing it means a library MINOR bump for a cosmetic gain).
- An NPC-id deny list (faction leaders etc.): the faction rule and the dungeon rule are the only limits.

## Design
- `Core/Minigames/Items.lua` (changed): `TIER_RANK.worldboss = 4`, `CLASS_RANK.worldboss = 4`; item fields
  `noFight` and `otherFaction`; `Items.TrapRefusal(item, target)` -> "tier" | "faction" | nil (shared by the core and
  the UI); `Items.GIFTS` + `Items.ClaimGift(id)`; `SanitizePersisted` checks `caught.gifts`.
- `Core/Minigames/AzeCaught.lua` (changed): `TrapCatch` skips `nofight` for `noFight` items, uses `Items.TrapRefusal`.
- `Core/Game/Api.lua` (changed): `UnitSnapshot.faction` (`UnitFactionGroup`), `Api.PlayerFaction()`.
- `Core/Game/Catcher.lua` (changed): passes `faction` / `myFaction` to the trap; refusal text "faction";
  `addon.SlashCommands.gift`; `commands.trapcheck`.
- `UI/CatchItems.lua` (changed): `Refusal` uses `Items.TrapRefusal` with my faction.
- `Locales/deDE.lua`, `README.md`, `CHANGELOG.md`, `tests/test_items.lua`.
- Data shape change: new optional `db.caught.gifts` (`{ [itemID] = true }`), validated on load; schema unchanged
  (additive optional field, an older build ignores it).
- Message shape change: none (items are local).
- Pure logic lives in Items / AzeCaught; WoW calls only in `Core/Game/Api.lua`.

## Tasks
- [x] T1 (S): tests first (R1-R5, R7, R8) in `tests/test_items.lua`. Verify: they fail before T2-T4.
- [x] T2 (M): Items: tier, fields, entry, TrapRefusal, gifts, sanitize. Verify: tests.
- [x] T3 (S): AzeCaught.TrapCatch: noFight, TrapRefusal. Verify: tests.
- [x] T4 (M): Api faction, Catcher (target fields, refusal text, gift, trapcheck), CatchItems.Refusal. Verify: test_load
  slash command smoke, full suite.
- [x] T5 (S): texts DE, README, CHANGELOG, doc.md, verify.md. Verify: catalog guard (translations).
- [x] T6: in-game: `/gg caught trapcheck` on a guard, a faction leader, a neutral and a hostile monster in a town; the
  icon shows. Needs the user.

## Review Focus (failure modes a happy-path test would miss)
1. RF1: Final Trap on a world boss with the other three traps -> those still refuse (`tier`). Pinned by: T1
2. RF2: gift claimed while already owning one -> refused, not marked claimed, still claimable later. Pinned by: T1
3. RF3: my faction unreadable (nil) -> Final Trap refused, other traps unaffected. Pinned by: T1
4. RF4: saved `gifts` garbage (string, unknown id, `false`) -> dropped on load. Pinned by: T1
5. RF5: NPC faction "Neutral" or nil -> allowed. Pinned by: T1

## Cross-cutting checklist (answer every line; "n/a: reason" is fine)
- [x] Protocol: unchanged, items are local and nothing about them is sent.
- [x] Stored data: `Store.SCHEMA` unchanged; optional `caught.gifts`, sanitized in `Items.SanitizePersisted`.
- [x] Trust model: n/a: no peer data; SavedVariables re-validated on load (R8).
- [x] Localization: the item id is stored; texts through `Text[...]`, DE added; faction values are compared as the
  client's English tokens (`UnitFactionGroup` first return), never shown translated by us.
- [x] Load order: no new file.
- [x] Packaging: no new file; `features/` stays ignored.
- [x] Tests: `tests/test_items.lua` (tiers, no fight, faction incl. nil/Neutral, gift once/owned/read-only, sanitize).
- [ ] Docs: README, CHANGELOG, doc.md.

## Decisions (user answers and design choices, newest last)
- 2026-11-29: name Final Trap, catches world bosses, no fight, not in dungeons, not the own faction; 9999g asked to be
  judged: kept (about 20 first places of the weekly payout; the catch pays ~2.8g back). (user)
- 2026-11-29: the gift is for everyone, once: `/gg gift` live, `/ggd gift` dev. (user)
- 2026-11-29: one owned at most (stack 1); a tag by others still refuses; unreadable own faction refuses. (claude, shown
  in the design, the user said "implement it")
- 2026-11-29: icon `Interface\Icons\Spell_Shadow_SoulGem`, to be checked in game with the trapcheck command. (claude)
- 2026-11-29: a town check command for the user to compare the live values: `/gg caught trapcheck`. (user)
- 2026-11-29: "once" is per account: GuildGamesDB is account-wide. (claude, from the code)

## Open questions
- Does the icon exist in WoW Forever, and what do faction leaders / guards report (classification, faction)? (needs: game)
