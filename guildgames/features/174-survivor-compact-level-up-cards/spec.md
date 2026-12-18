# 174 Survivor compact level-up cards: spec

- Status: done
- Created: 2026-12-17
- Target version: next GuildGames minor
- Owner: claude
- Links: [log](log.md) | [verify](verify.md) | [doc](doc.md)

## Goal
The Survivor level-up picker offers 5 abilities as small cards showing only icon, name and a group icon, with every detail in the card's tooltip.

## Requirements
- R1: `Survivor.Offer` draws up to 5 different abilities (was 3), same rules otherwise; fewer when fewer can level; the Heal card only when none can.
- R2: A card shows only the ability icon, its name (one line, truncated with "..." if too long) and a group icon (Attack / Upgrade / Passive) under the name, framed in the group colour. The Heal card has no group icon.
- R3: Hovering a card shows a tooltip: name (title), group name, "New!" + slots it fills ("3/5") or "Lv n", and the description. The Heal card shows name + description.
- R4: Card layout comes from a pure function `SurvivorArena.CardLayout(count)`; for 1..5 cards every card and the title lie inside the arena with >= 4 px to its edge and >= 2 px between cards (tested, `docs/ui-rules.md` rule 1).
- R5: The three group icons are listed in `Survivor.ICONS` (dev probe checks they exist) and differ from every ability icon.

## Non-goals
- No rarity tiers or new drop weights (the "rarity icon" is the group icon, user decision).
- No change to group limits, ability maximums or payout.
- No filler cards: fewer than 5 open abilities means fewer cards.

## Design
- Files touched:
  - `Core/Minigames/Survivor.lua` (changed): `Survivor.OFFER_SIZE = 5` used in `Offer`; `Survivor.GROUP_ICONS = { active = INV_Sword_04, upgrade = Ability_Warrior_BattleShout, passive = Spell_Holy_WordFortitude }`, added to `Survivor.ICONS`.
  - `UI/SurvivorArena.lua` (changed): card size 54x66 with 3 px gaps (icon 30, one name line, 14 px group icon), title and cards placed from, `CardLayout(count)` pure rects, 5 cards built, `groupIcon` + `groupFrame` textures replace the `groupMark` square, `CardTooltip(run, choice)` gives the tooltip lines (name; group + "New! 3/5" or "Lv n"; description); `levelText`, `slotsText`, `descriptionText` removed from the card face.
  - `tests/test_survivor.lua`, `tests/test_games_ui.lua` (changed): offer size 5, card face/tooltip, layout overlap.
- Data shape change: none (run.choices is in-memory only).
- Message shape change: none.
- Pure logic lives in: `Survivor.Offer`, `SurvivorArena.CardLayout`.

## Tasks
- [x] T1 (S): `Offer` up to `OFFER_SIZE` = 5; group icons in Survivor. Verify: test_survivor offer test (1..5, no duplicates), group icon distinct test.
- [x] T2 (M): `CardLayout(count)` + compact card face with group icon. Verify: test_games_ui layout test for counts 1..5, face shows name + icon + group icon only.
- [x] T3 (S): tooltip with group, New!/slots or Lv, description. Verify: test_games_ui OnEnter test on new / owned / heal card.
- [x] T4 (S): balance sanity: run `tests/survivor_bots.lua` before/after, log the change in reached minute/level. Verify: bot output in log.
- [x] T5 (S): docs (README Survivor section, CHANGELOG, docs/status.md, doc.md), deploy, in-game checklist.

## Review Focus (failure modes a happy-path test would miss)
1. RF1: German / long names ("Venom spikes", "Stachelgift") in a 54 px card -> one line, truncated, full name in tooltip. Pinned by: T2 (one-line + width) and in-game deDE check.
2. RF2: Only 1 or 2 abilities open late in a run -> cards stay centred, no empty card frames shown. Pinned by: T2 layout counts 1..5, T1.
3. RF3: Several level-ups queued (pendingLevels) -> next offer re-fills all 5 cards with fresh texts, stale tooltip data not kept. Pinned by: T3 (tooltip reads the card's current choice).
4. RF4: Heal card -> no group icon, tooltip without group/slot lines. Pinned by: T3.
5. RF5: More choice makes runs stronger -> bot run before/after logged; flag to user if payout balance shifts. Pinned by: T4.

## Cross-cutting checklist (answer every line; "n/a: reason" is fine)
- [x] Protocol: unchanged, choices are local to the run.
- [x] Stored data: unchanged, no schema change.
- [x] Trust model: n/a, no peer data.
- [x] Localization: reuses existing strings ("New!", "Lv {n}", group names, descriptions); a new tooltip line format uses `Text[]` with a deDE entry.
- [x] Load order: no new files.
- [x] Packaging: no new files.
- [x] UI layout: pure `CardLayout` + overlap test for 1..5 cards; icons first, details in tooltip.
- [x] 3D models: n/a.
- [x] Tests: extend test_survivor.lua and test_games_ui.lua (counts 1..5, heal card, long name, tooltip after re-offer).
- [ ] Docs: README, CHANGELOG, docs/status.md, doc.md.

## Decisions (user answers and design choices, newest last)
- 2026-12-17: "rarity icon" = the group icon (Attack/Upgrade/Passive) in the group colour; no rarity tiers (user).
- 2026-12-17: fewer than 5 open abilities -> show fewer cards, Heal only when none (user).
- 2026-12-17: level / New! / slots move to the tooltip, since the card face shows only name + icon + group icon (literal reading of the request).
- 2026-12-18: five choices lift weapon-first to 1.061 return per stake (200 seeds; 1.114 on the 40 test seeds). Options shown: payout from 1:05 (shifts the whole minute grid), a harder first minute, or accept. User chose "accept profit for now": BASELINE_BEST_RETURN in tests/test_survivor_balance.lua raised to 1.114; balance to revisit later (user).

## Open questions
- none
