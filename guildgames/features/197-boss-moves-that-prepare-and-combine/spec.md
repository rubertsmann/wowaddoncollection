# 197 Boss moves that prepare and combine: spec

- Status: in-progress
- Created: 2026-12-26
- Target version: a later GuildGames minor
- Owner: claude
- Links: [log](log.md) | [verify](verify.md) | [doc](doc.md) | **[the 152 moves](moves.md)** | continues 195, touches 118, 196

## Goal
The 152 boss moves that still come from 17 shared templates each get their own function, built on preparing something or
combining it with other moves, that fits the boss.

## The five categories (all moves: [moves.md](moves.md))
| | Category | Idea | Moves | The enemy's answer |
|---|---|---|---|---|
| A | Marks | something sits on the enemy until it, or your next hit, sets it off | 37 | switch, cleanse, don't trigger it |
| B | Traps and stances | something waits on you until the enemy makes the wrong move | 22 | wait, dispel, use another move |
| C | Build-up | you spend turns or take risks now for one big moment | 33 | stun, force out, finish first |
| D | Combos | the move reads what came before and pays for the right order | 27 | cleanse, break the order |
| E | Reinforcements and relay | something fights on for the team, also when you switch | 33 | drive helpers off, wait, dispel |

## Requirements
- R1: Each of the 152 moves does what its row in moves.md says; no two boss moves have the same effect list.
- R2: Every move has a setup, a condition or a delayed part. None is only "deal damage" or damage plus a chance.
- R3: Every payoff is reachable alone or with common/rare books every companion may learn, and every setup has an answer.
- R4: Ids `boss<npc>`, books `tomeBoss<npc>` and learner types stay. Owned books and learned moves become the new move.
- R5: Both clients compute the same fight: every new piece of state is in the checksum.
- R6: The player sees what is prepared: an icon with turns or charges on the side it sits on, a tooltip, a journal line
  when it is set, triggers or runs out.
- R7: The bot sets up and cashes in: it uses payoffs when their condition is met.
- R8: Each move wins 25-75% against the catalog legendaries, with a fitting partner move in the moveset.
- R9: Name and description in English and German.

## Non-goals
- The 20 signature moves of 195, the 100 catalog abilities, drop rates and the bosses' own fights beyond their move.
- Rounds by speed (196).

## Design
Not 152 special cases: five building blocks, and every move stays a data entry.
| Block | What it adds | Used by |
|---|---|---|
| Waiting effect | "when X happens, do these effects", with turns and charges; sits on a duelist, on a side (survives a switch) or on the enemy side. X = its attack, it is hit, it uses a cooldown move, heals, raises a stat, enters, leaves, faints, a turn starts, time is up, a shield breaks | A, B, C, E |
| Hit modifier | the next n hits (or n turns): more or less damage, pierce, strike again, lifesteal, miss, swallow | A, B, C, E |
| Condition | one effect list if true, another if not: status on the target, health, last move, moves used, a stage, fainted members | D, some of all |
| Counter | a number that grows (uses, turns, damage taken, embers) and feeds power or picks the next form | C, D, E |
| Transfer | move, copy, turn round or cash in statuses, stages, shields; switch out and hand over | A, D, E |

Rules for all blocks:
- A waiting effect can't set off another one in the same action (no endless loops). Order: older first, then side a, b.
- Same move again renews its effect, never stacks it, unless its row says so. At most 3 waiting effects per side.
- Leaving the ring ends what sits on the duelist, unless its row says otherwise; what sits on a side stays. Cleanse
  removes marks, dispel removes traps, build-ups and banners.
- Damage outside the own move (helpers, thorns, delayed) can bring a duelist to 0 and then runs the normal faint.
- Moves limited to "once per duel" keep their flag on the side, as `side.revived` does.

Files:
- `Core/Minigames/DuelEffects.lua` (new): the five blocks, pure. TOC entry, so the first test needs a game restart.
- `Core/Minigames/DuelAbilities.lua`: vocabulary entries; `BOSS_KINDS` goes away once the last move is replaced.
- `Core/Minigames/DuelBossMoves.lua` (new): the 172 boss moves as data, moved out of DuelAbilities, one block per category.
- `Core/Minigames/Duel.lua`, `DuelMoves.lua`: trigger points (turn start and end, hit, move used, enter, leave, faint), checksum.
- `Core/Minigames/DuelBot.lua`: values a setup when nothing is prepared yet, and a payoff when its condition holds.
- `Core/View/DuelModel.lua`, `UI/DuelView.lua`: plans, journal lines, status icons for both sides, helpers as small icons.
- `tools/boss_move_data.py`: all bosses become `signature`; `Locales/deDE.lua`.
- Data shape change: none stored. Message shape change: none; a duel already needs the same version on both sides.

## Tasks (the user tests in game after each stage)
- [x] T1 (L): the five blocks, triggers, checksum. Verify: a test per trigger, two clients with the same seed agree
- [x] T2 (M): view: icons, tooltips, journal, layout with 3 effects per side. Verify: `test_duel_view_model`, overlap test
- [x] T3 (M): the bot understands setups and payoffs. Verify: it beats the old bot with the same combo moveset
- [x] T4 (M): balance test runs every boss move, each with a partner move for its condition
- [ ] T5 (L, built, user check open): stage 1, category D (27): needs the fewest blocks. Tests, German, balance, deploy, user check
- [ ] T6 (L): stage 2, category A (37)
- [ ] T7 (M): stage 3, category B (22)
- [ ] T8 (L): stage 4, category C (33)
- [ ] T9 (L): stage 5, category E (33)
- [ ] T10 (S): remove the 17 templates and `SHORT_NAMES`; doc of 118 and 195, README, CHANGELOG, the new-move skill
T1 to T4 build only what the next stage uses. Until T10, moves not replaced yet keep working as they do today.

## Review Focus (failure modes a happy-path test would miss)
1. RF1: a trap's damage triggers the other side's trap -> it stops after one step. Pinned by: T1
2. RF2: the holder faints or is forced out while something waits -> each effect ends or moves on as its row says. T1
3. RF3: both sides at 0 from one action (thorns, bombs) -> one clear result on both clients. T1
4. RF4: stun and locked moves stack into a fight without any turn -> the target always gets a turn between two. T6
5. RF5: a new boss move is far too strong together with one of the 20 signatures or a catalog legendary -> pair test. T4

## Cross-cutting checklist
- [x] Protocol: unchanged; no new message, and duels need the same version on both sides
- [x] Stored data: unchanged; ids stay
- [x] Trust model: unchanged; only move ids travel, checked against the catalog
- [ ] Localization: 152 names and descriptions, status titles and journal lines in German
- [ ] Load order: two new files, after DuelMoves and before anything that reads the ability list
- [x] Packaging: n/a, normal Core files
- [ ] UI layout: up to 3 waiting effects per side next to the statuses, overlap test
- [x] 3D models: n/a, helpers are icons, no extra creature models
- [ ] Tests: `tests/test_duel_effects.lua`, `tests/test_boss_moves.lua`, balance per move
- [ ] Docs: README, CHANGELOG, doc.md

## Decisions (user answers and design choices, newest last)
- 2026-12-26: user: replace the function of all other boss moves with combination and preparation skills, in 5 categories
- 2026-12-26: each boss has its own move; the 5 categories are for order and design, not 5 shared templates
- 2026-12-26: numbers in moves.md are starting values; the balance test may move them, the function stays
- 2026-12-26: order D, A, B, C, E, so each stage adds few new blocks

- 2026-12-26: 197 is built before 196 (rounds by speed); 196 stays planned and would need a new balance run
- 2026-12-26: stage 1 builds only the blocks category D needs: conditions, counts, cash-in/transfer and the memory of
  the last turns (`state.past`). Waiting effects and hit modifiers come with stage 2
- 2026-12-26: a prepared move whose moment is now has a gold card plate and the tooltip line "Now is its moment."
- 2026-12-26: Shatter the Ward uses up only the shield (a guard is gone once its owner acts); Avenge the Fallen counts at
  most 3 fallen; splash damage leaves 1 health; moves used never count the move itself (at most +75 power); a charging
  turn is not remembered as a move

## Open questions
- none for stage 1
