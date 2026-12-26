# 196 Duel rounds by speed: spec

- Status: verifying
- Created: 2026-12-26 (extended 2026-12-26: secret picks, order groups, DLvl with speed, explanations)
- Target version: a later GuildGames minor
- Owner: claude
- Links: [log](log.md) | [verify](verify.md) | [doc](doc.md) | changes 090 (alternating turns), 091 (turn messages) and
  103 (DLvl formula) | touches 195/197 (boss moves), 198 (duels with other guilds)

## Goal
Every round both players choose in secret, then speed decides who acts first; the duel level counts speed, and every
text that explains duels or the level says so.

## Today (checked 2026-12-26)
- `Duel.New` compares the speed of the two first companions once: the faster side takes turn 1. After that the sides
  strictly alternate. A companion that comes in later never uses its speed, and moves have no speed.
- Bot fights, equal stats except speed, 1500 each: the faster side wins 58.9% (1v1) and 52.1% (3v3), the same at +1%
  and at +100% speed. So speed is worth the first turn and nothing else.
- `Arena.DuelLevel` = level of an untrained normal creature with the same average of attack and defense. Speed is in
  every fighter snapshot (`spd`) but not in the level. Beasts trade defense for speed, so they look weaker than they are
  meant to be.

## Words used
- **Round**: both sides choose, both actions are carried out. **Turn**: one companion's action inside a round. Each
  companion has one turn a round, so "its next turn", cooldowns and durations keep their meaning and most ability texts
  stay true as they are.

## Requirements
Rounds
- R1 Both sides choose an action at the same time (60 s, one shared clock). A choice is final and stays hidden until both
  are in; a modified client cannot read it early or change it afterwards.
- R2 Order in the round: 1. switch, 2. item, 3. pure protection moves, 4. all other moves. Inside a group the higher
  `companion speed x move speed` acts first (groups 1 to 3: companion speed alone); a tie goes to the seeded roll, never to
  the inviter.
- R3 Every move has a speed (quick, normal, slow) or "always first" (group 3), shown on its button and in its tooltip.
- R4 A companion that faints, or is forced out, before its turn loses that turn. Replacements are chosen after the
  round, by both sides at once if both fainted.
- R5 An action that is no longer allowed when its turn comes (silenced, taunted, stunned, asleep) is lost with a line that
  says why. A lost move starts no cooldown; a lost item is not used up.
- R6 A side whose companion certainly skips or charges this round is not asked; the other side still chooses.
- R7 The view shows that the opponent has chosen, never what, and after both picks who acts first and why.
- R8 Bots (NPC duels, practice, balance runs) choose without seeing the other side's choice.
- R9 Time runs out for one side: it loses, as today. For both in the same round: the duel ends without a winner.
- R10 Balance: the moves stay inside the limits of the balance tests under the new rules, and speed is worth
  something: +25% speed wins 55 to 72% of 1v1 bot fights between equals (first target was 55 to 65%; measured 67%).

Duel level
- R11 DLvl counts attack, defense and speed. An untrained normal creature of level L still shows DLvl L. A fighter
  without a speed value gets the old average instead of a wrong low level.
- R12 Every place shows the same number for the same fighter (plate, NPC icon, team picker, box badge and sorting,
  Abilities, roster, info panel).

Explanations
- R13 Every text that explains the duel level, the duel order or a move's timing mentions speed correctly, in English and
  German (list under "Texts").

Non-goals: speed stages (moves that raise or lower speed), companions acting twice a round, dodge or crit from speed in
duels, changes to the arena's automatic fights (they already use speed).

## Design

### Engine (`Core/Minigames/Duel.lua`)
- Phase `turn` becomes `choose`. `Duel.Refusal(state, side, action)` answers "may I choose this now". New
  `Duel.MustChoose(state, side)` (false when the companion skips or charges, R6), `Duel.Order(state, actions)` (pure; also
  gives the reason for the view) and `Duel.ResolveRound(state, actions)`.
- `ResolveRound` runs for each side in order: turn start (field, shield, damage and healing over time, skip, charge), the
  action, turn end (cooldowns, silence, taunt). These are today's `beginTurn`, `Apply` and `endTurn`, no longer chained to the
  other side. After the first turn faints are settled; a fainted or replaced actor loses its turn.
- `state.round` counts rounds and `state.turn` goes on counting turns, so each turn keeps its own roll stream. The order
  roll has its own stream. `TURN_LIMIT` 150 turns becomes 75 rounds. `Checksum` covers `round`; pending choices are never in it.
- Block, guard and counter last until the user's next turn, as now. Protection chosen by the slower side works because
  group 3 acts before every attack.

### Move speed (`DuelMoves.lua`, `DuelAbilities.lua`, `DuelBossMoves.lua`)
- Field `speed` = `quick` 1.5 | `normal` 1 | `slow` 0.7 (first values, set in T8); absent = normal. `first = true` = group 3.
- Group 3: `block` and moves without damage whose effects hold `guard` or `counter` (a data test keeps list and rule
  equal). "Defense Up", shields and heals are ordinary moves. A damaging move with a guard or counter keeps its own speed.
- Starting rule for the rest: light hits quick, heavy hits and strong control slow, everything else normal; then by balance.

### Secret choice (`DuelSession.lua`, `DuelRemote.lua`)
- `Needs()` returns `choose` for each side that must still choose. The session keeps the choices to itself and hands
  other seats only "has chosen". It resolves once every needed choice is there.
- Network, one round:
  1. I choose: send `pick {n, h, c}`. `n` = round, `h` = checksum before the round, `c` = the first 32 hex digits of SHA-256 over
     fight id, round, side, action and a random nonce.
  2. I have sent my `pick` and hold the opponent's (or the opponent has no choice this round): send
     `act {n, h, a, mv, sl, x}` with `x` = the nonce.
  3. The action must match its `c`, otherwise the duel ends as `desync`. Both there: both clients resolve the same round.
- The fight's own hash (`Arena.Seed`, 31 bit, linear) is no use here: two actions with the same value are easy to find. New small pure
  module `Core/Base/Sha256.lua` on the client's `bit` library, tested with the published vectors.
- `pick`/`act` of round n that arrive again are ignored; a pick for round n+1 that overtakes the last action is held.
- Timers: 60 s to choose. Step 2 needs no player, so it also runs while the duel is paused. An opponent who never opens its
  pick runs into the existing timer + 15 s: ended without a winner.
- Four short messages a round instead of two.

### Versions
- Duels need the same addon version, so old and new rules never meet. The decline text names the reason and the update
  (check the current wording). Guild protocol minor goes up; `GGDuel` stays 1.0 if it has not been released yet, else goes up.

### Bot (`DuelBot.lua`)
- `Choose(state, side)` gets the state without the other side's choice. It rates a move by simulating a round against the
  opponent's likeliest answers (its own best guess, a plain attack), and knows from `Duel.Order` whether it would act
  first. `Simulate` runs rounds.

### View (`DuelModel.lua`, `DuelView.lua`)
- Titles: "Choose" / "{name} is choosing" / "Both have chosen". The chosen button stays lit, the others grey; a tick at the
  plate of a side that has chosen. One clock for both.
- Speed on each plate as a small icon with the number; hover explains the order. Quick / slow / always first as a small icon on
  the move button, words only in the tooltip (docs/ui-rules.md; overlap tests for every new state).
- At the start of the playback a short mark on the companion that acts first; the journal line gives the reason ("acts first:
  speed 84 against 71", "a switch comes first", "same speed: the roll decided").

### Duel level (`Core/Minigames/Arena.lua`)
- `average = (2 x attack + 2 x defense + speed) / 5`, then as today `(average - 10) / 2`, rounded, at least 1. All three start at
  the same value for a normal creature, so level L stays DLvl L. No usable `spd`: average of attack and defense.
- Untrained level 100 by type, computed from the type weights:

  | type | today | with speed (2:2:1) | equal thirds |
  |---|---|---|---|
  | beast (1.1 / 0.9 / 1.3) | 100 | 106 | 111 |
  | demon (1.3 / 0.9 / 1.0) | 111 | 108 | 107 |
  | undead (1.0 / 1.3 / 0.7) | 116 | 106 | 100 |
  | mechanical (0.9 / 1.4 / 0.8) | 116 | 108 | 104 |
  | others | 100 | 100 | 100 |

- 2:2:1 is the starting weight. T9 measures how many bot fights a point of each stat wins and sets the final one.
- The function stays the only formula. `Core/View/Model.lua:584` must pass `spd = combat.speed`. The level is not sent. NPC
  duel entries keep the `dl` of the day they were fought (`NpcDuels.lua:464`); they show the new number after the next fight.

### Texts (R13, each with its German entry in `Locales/deDE.lua`)
| Where | Now | New |
|---|---|---|
| `UI/ArenaView.lua:211`, `UI/DuelView.lua:266` | "... strength in a fight, from attack and defense." | "DLvl (duel level): strength in a fight, from attack, defense and speed." / "DLvl (Duellstufe): Stärke im Kampf, aus Angriff, Verteidigung und Tempo." |
| `UI/DuelView.lua:343` clock | "When the time runs out, the side to act loses the duel." | who has not chosen loses; if neither has, nobody wins |
| `UI/DuelView.lua:754`, `DuelModel.DuelTurn`, `DuelRefusalText` | "Your turn", "{name}'s turn", "Not your turn." | choosing / has chosen / waiting |
| `UI/ArenaView.lua`, `UI/TeamDialog.lua:637` Speed line | name and number only | tooltip line: in duels the faster companion acts first; in the arena it acts more often (check against `Arena.Fight`) |
| Move tooltips (duel, Abilities, book shop, boss pages) | no speed | Quick / Normal / Slow / Always first, with one sentence |
| Block, guard and counter descriptions | "The next hit before your next turn ..." | the same plus "Always acts first." |
| Ability and boss texts with "turn" | own turns | stay; read each one once for "next turn" with a target that has not acted yet |
| Duel items, `Items.lua:145-169` | "Uses your turn." | plus: items come before moves |
| Swift Tonic, `Items.lua:139` | arena only | stays, but must not read as if it worked in duels |
| `README.md` 143-155, 210-240 | alternating turns, DLvl from attack and defense | rounds, order, DLvl with speed |
| `docs/protocol.md` 171, 215-256, `features/103-*/doc.md` | `atk`/`def`, `act` | new formula, `pick`/`act` |
| skills `guildgames-new-move`, `guildgames-new-item` | "each use is the side's turn", turn order | `speed`/`first` fields, order groups |

## Tasks (the user tests in game after each stage)
Stage 1: rounds against NPCs and in practice
- [x] T1 (L) Engine rounds, order, lost turns, double faint. Verify: `tests/test_duel_rounds.lua`; existing duel tests moved to rounds
- [x] T2 (M) `speed` / `first` for base, catalog and boss moves. Verify: data test (every move valid, group 3 rule)
- [x] T3 (M) Bot without the other choice. Verify: test that a hidden choice never changes the bot's answer
- [x] T4 (M) Session: two open choices, one clock, both time out. Verify: `tests/test_duel_session.lua`
- [x] T5 (M) View: choosing, waiting, chosen, order mark, speed icons. Verify: layout and model tests, in game

Stage 2: duels between players
- [x] T6 (S) `Core/Base/Sha256.lua`. Verify: published test vectors
- [x] T7 (L) `pick` / `act`, held and repeated messages, pause, protocol minor, version text, guild and `GGDuel` channel. Verify:
  `tests/test_duel_remote.lua`, `test_duel_pause.lua`, two clients

Stage 3: balance, level, texts
- [x] T8 (L) Balance of all moves and boss moves, move speed values, first-boss one-shot test. Verify: balance tests, R10
- [x] T9 (M) DLvl formula, final weight, callers, fallback. Verify: `tests/test_duel_level.lua`, `test_boss_duels.lua`, `test_companion_box.lua`
- [x] T10 (M) All texts of the table, German. Verify: locale test, and no text left with the old DLvl sentence
- [x] T11 (S) README, protocol, CHANGELOG, doc.md, skills

Players must never get stage 1 without stage 2: no release in between.

## Review Focus
1. RF1 Block, Purity and counters chosen by the slower side must still be worth a turn (T1).
2. RF2 Stun, sleep, silence and forced switch landing before the target's turn in the same round; "skips its next turn" must cost
   exactly one turn, whoever is faster (T1).
3. RF3 Crossing picks, a pick for the next round overtaking an action, a lost or repeated message, pause and timeout with
   only one side chosen (T7).
4. RF4 Both active companions faint in one round, also with no one left (T1).
5. RF5 A modified client: changed action after the pick, wrong nonce, opening before my pick, never opening (T7).
6. RF6 Slow in one round and first in the next means two hits in a row: no one-shot of a fresh companion by two ordinary moves (T8).
7. RF7 A DLvl caller that passes no speed would silently show the old number (T9).

## Cross-cutting checklist
- [x] Protocol: guild minor up (new `DUEL` kind `pick`, `act` gets `x`); no major bump, since duels need equal versions.
- [x] Stored data: no schema change, nothing migrated. Kept NPC entries keep their old `dl`.
- [x] Trust model: `pick`/`act` through the allow-list of `DuelRemote.Parse` (hex, fixed length); commitment checked before use.
- [x] Localization: only ids are sent; new texts in English and German; the reason for the order is built locally.
- [x] Load order: `Core/Base/Sha256.lua` before `DuelRemote.lua` in the TOC (game restart).
- [x] Packaging: no new library; tests and features stay excluded.
- [x] UI layout: pure rectangles and overlap tests for waiting, chosen and order mark; icons first.
- [x] 3D models: none new; the order mark uses the existing effect layer.
- [x] Tests: new `test_duel_rounds.lua`, `test_sha256.lua`; adversarial cases from RF3 and RF5.
- [x] Docs: see "Texts" and T11.

## Decisions
- 2026-12-09 (user, 090): alternating turns, not simultaneous picks. **Reversed** by the request below.
- 2026-12-26 (user): every round should be decided who attacks first, and an ability should have its own speed.
- 2026-12-26 (user): "plan it like this" on the described rounds: both choose in secret, the faster companion acts first, a
  knocked out companion loses its action, block, guard, counter and switch come first, a seeded roll breaks ties, picks
  are locked by a hash before they are shown.
- 2026-12-26 (user): the duel level and all explanations must mention speed.
- 2026-12-26 (T8, DEVIATION): any lead in speed is worth the same (+10% and +25%: 67% in 1v1, 73% in 3v3, 2000 fights each,
  random catalog moves). Per +25%: attack 92%, defense 83%. So speed is the weakest of the three.
- 2026-12-26 (T9): DLvl weight stays 2:2:1, which fits that measurement.
- 2026-12-26 (T7): guild protocol 2.6. `GGDuel` stays 1.0, it was never released.
- 2026-12-26 (T8): Curse of Weakness (11518) 30 -> 22 power. Change of Garb (14324): the priest form strikes with 40, since a
  form that only heals was never used at full health and blocked the strong forms.
- 2026-12-26 (design): items come before moves; durations and cooldowns stay in own turns (one per round).

## Open questions (a recommendation is used unless the user objects)
- Speed is worth 67% instead of the 65% first aimed at. Widening the damage roll would lower it, but re-opens the balance of
  every move. Kept unless the user wants less.
- Answered by the work: 197 was built first; its moves were balanced again under rounds.
