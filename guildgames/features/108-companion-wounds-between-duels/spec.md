# 108 Companion wounds between duels: spec

- Status: done
- Created: 2026-12-11
- Target version: 1.6.0
- Owner: claude
- Links: [log](log.md) | [verify](verify.md) | [doc](doc.md)
- Followed by: 109 (healing at an innkeeper), 112 (healing items outside duels)

## Goal
A companion keeps the health it ends an NPC duel with. It recovers slowly while its needs are cared for, it faints at 0, and its health is shown in every view that shows the companion.

## Requirements
Rules:
- R1: After an NPC duel with a winner (including a forfeit), each of my companions that fought stores its remaining health as a percentage of its maximum. A duel without a winner (combat, abort, the enemy left) changes nothing.
- R2: An NPC duel starts each duelist at its stored percentage of its current maximum, rounded, and at least 1 when it is above 0. A companion that never fought starts at full health.
- R3: Fainted (0%): it cannot be picked for an NPC duel. When every companion is fainted, the NPC duel icon greys with the reason "Your companions need rest at an innkeeper".
- R4: Recovery: `REGEN_PER_HOUR = 25`% of the maximum per hour of play time (the needs clock). It runs only while all four needs (hunger, thirst, affection, energy) are in their ok zone; otherwise it pauses. A resting companion recovers the same way, judged by its frozen needs (D10). A fainted companion does not recover on its own; it needs healing (features 109, 112).
- R5: Only NPC duels wound. Guild duels and the arena start at full health and leave wounds unchanged (D1).
- R6: Local only. Stored on the character, never sent to the guild, never part of a duel message.

Visuals: at full health no bar shows anywhere, so a healthy roster looks as today. Fainted means greyed plus a small badge everywhere; the 3D model stays normal (D9).
- R7: Round pet view: a thin red ring around the pet circle that empties as it loses health. The ring is drawn with the existing ring textures (`RingArcs`), outside the portrait and inside the care gauges, overlapping nothing.
- R8: Companion view of the panel: one extra bar "Health" under the four need bars, in the same style. It has threshold marks, and its tooltip gives the recovery state: "+25%/h", "paused: a need is low" or "fainted: needs healing".
- R9: Abilities view: a thin health bar under the row of type, weakness and resistance icons (y 68-74, above the move cards). Hovering the portrait shows the shared companion tooltip with health (R11).
- R10: Lists with a small bar per companion:
  - the collection list in the panel ("caught overview": the caught companions' rows);
  - the team pick when starting a fight (`UI/TeamDialog.lua`, duel mode).
  Fainted rows are greyed with a badge; in the NPC duel pick they cannot be chosen.
- R11: The shared hover tooltip (`AzeCaughtPanel.ShowCompanionTooltip`, used by the panel, Abilities view and team pick) gets a health bar plus a line "Health 64% · +25%/h" (or "paused" / "Fainted").
- R12: Every bar and badge is placed from the views' pure `Layout()`, with an overlap test for these states: full, wounded, fainted (`docs/ui-rules.md`).
- R13: Offline tests:
  - store and apply, rounding, fainting;
  - recovery with needs ok or low;
  - no-winner ends;
  - guild duels unaffected;
  - the layout checks.

## Non-goals
- Healing at an innkeeper (109), and healing items in the Abilities view (112).
- Wounds in guild duels or the arena (D1).
- A lying or fainted pose for the 3D model (D9).

## Design
- New `Core/Minigames/Wounds.lua` (pure):
  - `Get` / `Set`;
  - `StartHealth(pct, maximum)`;
  - `IsFainted`;
  - `AfterDuel(companions, results)`;
  - `Recover(companion, seconds, needsOk)`;
  - `Heal(companion, pct)` and `Revive(companion, pct)`, used by 109 and 112;
  - `HealAll(roster)`;
  - `Summary(roster)`;
  - `State(companion) -> "full" | "recovering" | "paused" | "fainted"`.
- Data: optional `companion.hpPct` (number 0 to under 100, full precision; nil means full) and `companion.hpAt` (the active clock when it was last settled); no schema bump. `AzeCaught` settles the share on every needs tick, when a companion goes to rest and when it wakes; reading adds the recovery since `hpAt` (D11). The companion clean code keeps both (`Wounds.CleanInto`).
- `Core/Minigames/Duel.lua`: `Duel.New(teamA, teamB, id, startHealth)` takes an optional `{ a = { [i] = pct } }`. Without it, behaviour is unchanged, so guild duels stay identical on both clients.
- `Core/Game/Duels.lua`: `Start` takes `npc` and sets `session.npc` before the first prompt (the pick must know it is an NPC duel); `StartNpc` and the icon's facts pass the ready count.
- `UI/DuelPick.lua`: an NPC duel's confirm refuses fainted companions and stores `session.startHealth.a = Wounds.StartShares(uids)` next to `session.myUids` (both local, never sent); `DuelSession` hands `startHealth` to `Duel.New`.
- `UI/NpcDuelButton.lua`: the NPC duel end handler calls `Wounds.AfterDuel(myUids.a, state.sides.a.team)` when there is a winner.
- `Core/Minigames/NpcDuels.lua`: `Refusal` gets `fainted`; the NPC pick leaves fainted companions out.
- `Core/Minigames/AzeCaught.lua`: the needs tick calls `Wounds.Recover` with the same seconds and whether all zones are "ok".
- `Core/View/Model.lua`: `Model.HealthView(companion)` returns `{ pct, share, state, shown, color, valueText, stateText, line }` for every view; `Model.HealthBarMarkup` (tooltip bar) and `Model.BarPiece` (shared with the panel's stat bars); `Model.PetViewLayout` has a `healthRing` and an orbit 4 px wider for it.
- `UI/Textures/RingArcsThin.tga` (made by `tools/ring_arcs_thin.py`): the RingArcs grid as a thin ring, for the pet view's health ring.
- UI files:
  - `UI/PetView.lua`: the ring;
  - `UI/AzeCaughtPanel.lua`: the Health bar, the collection rows and the tooltip;
  - `UI/AbilitiesView.lua`: the bar under the type row and the portrait tooltip;
  - `UI/TeamDialog.lua`: the row bars and the fainted badge.
  Each changes its `Layout()` and its test.
- A shared bar widget: `addon.UI.Widgets.CreateHealthBar(parent, height)`, one helper used by every view, as the coding conventions require.
- Message shape change: none.

## Tasks
- [x] T1 (S): keep `hpPct` through the companion clean and migration. Verify: round-trip test.
- [x] T2 (M): `Wounds.lua` and `tests/test_wounds.lua`. Verify: rounding, fainted, at least 1 hp, recovery only with needs ok, 25%/h, no-winner ends.
- [x] T3 (M): duel start health and uid list; guild duels unchanged. Verify: test that an NPC duel starts at 40% and a guild duel at 100%.
- [x] T4 (S): store at the duel's end. Verify: test_load, an NPC duel to its end versus an aborted one.
- [x] T5 (M): fainted cannot be picked; the icon's refusal. Verify: test_npc_duels rule row, test_load pick.
- [x] T6 (S): `Model.HealthView` and `Widgets.CreateHealthBar`. Verify: test_wounds view states.
- [x] T7 (M): the pet view ring. Verify: test_load layout, ring between portrait and gauges.
- [x] T8 (M): the Companion view Health bar with threshold marks and its tooltip. Verify: test_load layout and the tooltip text.
- [x] T9 (M): the Abilities view bar and portrait tooltip; the collection rows; the team pick rows and fainted badge. Verify: test_load layout checks for the three states.
- [x] T10 (S): health in the shared tooltip. Verify: test_load tooltip lines for full, wounded, paused and fainted.
- [x] T10b (S): `/ggd wounds [set <n> <pct> | random | heal]`, dev only, to test every view without fighting. Verify: test_load.
- [x] T11 (S): locale (deDE), README, CHANGELOG, doc.md. Verify: the locale test.

## Review Focus (failure modes a happy-path test would miss)
1. RF1: the maximum health grows after a wound (training, level). The percentage holds, with no 0 hp from rounding. Pinned by: T2.
2. RF2: a companion released while wounded, or a uid missing at the duel's end. It is skipped, with no error. Pinned by: T2, T4.
3. RF3: a guild duel with a wounded companion. Both clients start at 100%; no desync. Pinned by: T3.
4. RF4: combat or /reload in the middle of a duel. Nothing is stored. Pinned by: T4.
5. RF5: every companion is fainted. The icon says why, and no pick window opens with an empty team. Pinned by: T5.
6. RF6: a need drops below its threshold mid-hour. Recovery pauses from that tick and resumes later, with no catch-up for the paused time. Pinned by: T2.
7. RF7: the extra ring and bars in a small pet view size or a long companion name. Nothing overlaps. Pinned by: T7-T9 (layout at the smallest size).

## Cross-cutting checklist (answer every line; "n/a: reason" is fine)
- [x] Protocol: unchanged (D1); the uid stays out of the fighter snapshot.
- [x] Stored data: optional `hpPct`; no `Store.SCHEMA` bump; nil means full.
- [x] Trust model: n/a, local only.
- [x] Localization: only numbers are stored; the labels and the tooltip lines go through the locale (deDE).
- [x] Load order: `Core\Minigames\Wounds.lua` right after AzeCaught.lua; both TOCs and `tests/run.lua`. Needs a game restart (also for the new texture).
- [x] Packaging: n/a.
- [x] UI layout: the ring (`Model.PetViewLayout`, test_pet_view), the Health bar (`Panel.CompanionRows`, test_load; the companion model is 130 px tall instead of 150 to make room), the Abilities bar (`AbilitiesView.Layout`, test_load), list rows and the tooltip bar.
- [x] 3D models: unchanged (no pose); the portraits stay `PetView.Portrait`.
- [x] Tests: `tests/test_wounds.lua` plus test_load.
- [x] Docs: README, CHANGELOG, doc.md.

## Decisions (user answers and design choices, newest last)
- 2026-12-11: the user wants damage tracking for companions between fights, healed at an innkeeper (from feature 107).
- 2026-12-11 (user, D1): only NPC duels wound; guild duels and the arena stay at full health.
- 2026-12-11 (user, D2/D9): at 0% a companion is fainted and cannot fight NPCs; it shows greyed with a badge, and the model keeps its normal pose.
- 2026-12-11 (user, D3): recovery of 25% per hour of play time, only while all four needs are in their ok zone; fainted companions do not recover on their own.
- 2026-12-11 (user): health visuals in:
  - the round pet view, as a ring around the portrait;
  - the Companion view, as an extra bar with thresholds;
  - the Abilities view, under the type row, plus the portrait hover;
  - the collection list;
  - the team pick for a fight;
  - the shared hover tooltip, as a bar plus a text line.
- 2026-12-11: the "caught overview" is read as the panel's collection list (its caught rows). Correct this if another view was meant.

- 2026-12-11 (assumed, D10): resting companions recover at the same 25%/h, judged by their frozen needs. The user asked to build without answering; the proposal was taken. Correct this if they should not recover.
- 2026-12-11 (user): D10 confirmed.
- 2026-12-11 (D11): the share is stored at full precision; rounding it on every 5 s needs tick lost about 14% of the recovery.
- 2026-12-11 (user, D12): health is always green at any share; only a fainted companion is grey.

## Open questions
- Feature 110 (several active companions, planned in parallel) will show several circles or a carousel in the pet view. The health ring (R7) is drawn per circle, so it carries over. 110 adapts to this when it is built.
