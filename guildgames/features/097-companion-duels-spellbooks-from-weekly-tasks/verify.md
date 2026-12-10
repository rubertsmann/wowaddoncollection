# 097 Companion duels: spellbooks from weekly tasks: verification

Levels: `OFFLINE` (luajit suite) | `IN-GAME` (WoW client, evidence from user or disk) | `MULTI-CLIENT` (two real guild members) | `READ-ONLY` (reasoned, not run) | `NOT-VERIFIED`.
`done` needs every row at OFFLINE, IN-GAME or MULTI-CLIENT, or an explicit user acceptance below.

Baseline before work: `luajit tests/run.lua` -> 499 passed, 0 failed (after 096)
Result after work:    `luajit tests/run.lua` -> 506 passed, 0 failed

| ID | Requirement / Review Focus | How verified (test name or steps) | Level | Evidence (output line, file, screenshot) | Result | Date |
|---|---|---|---|---|---|---|
| R1 | 100 books, ids, name, tooltip, type-bound line | test_spellbooks "one unlisted book per ability ..."; test_items catalog guard; in-game step 3 | OFFLINE / IN-GAME | 506 passed; user QA 2026-12-10 | pass | 2026-12-10 |
| R2 | 6 book tasks, same book for all, paid once with the coins, ranks +50% | test_challenges "a book task pays its spellbook once ...", "the same book for everyone ..." | OFFLINE | 506 passed | pass | 2026-12-10 |
| R3 | books local, not giftable | Items.GIFTS untouched; no message change (docs/protocol.md unchanged) | READ-ONLY | Items.lua | pass (reasoned) | 2026-12-10 |
| R4 | Abilities view, teach modal, inventory without Use | test_load flow "Abilities: a card opens the teach dialog ..."; in-game steps 1-5 | OFFLINE (flow) / IN-GAME | 506 passed; user QA 2026-12-10 (book learning tested) | pass | 2026-12-10 |
| R5 | no-attack warning | layout test (noAttack state); `AbilitiesView.LosesDamage`, test_spellbooks HasDamage | OFFLINE | 506 passed (warning look not reported) | pass offline | 2026-12-10 |
| R6 | book used up, slot replaced, journal, Companion view 4 moves | test_spellbooks "teach replaces the slot ..."; test_load flow (moveIcons) | OFFLINE | 506 passed | pass | 2026-12-10 |
| R7 | no teaching in a duel or team pick | test_spellbooks refusal "busy"; `AbilitiesView.Busy` = `Duels.Busy` (pick and fight) | OFFLINE | 506 passed | pass | 2026-12-10 |
| R8 | clean UI, icons, compare arrows, flip + burst | test_load "abilities view and teach modal do not overlap ..." (24 states, six tabs, move row); in-game step 4 | OFFLINE (rects) / IN-GAME | 506 passed; user QA 2026-12-10 | pass | 2026-12-10 |
| RF1 | two characters: one book each | rewards and paid marks are per character (`Challenges.State` in db.caught) | READ-ONLY | Challenges.lua payGoal | pass (reasoned) | 2026-12-10 |
| RF2 | retired ability: book kept, not teachable | test_spellbooks "... retired ..." (sanitize keeps it, refusal "retired") | OFFLINE | 506 passed | pass | 2026-12-10 |
| RF3 | teach during a team pick refused | test_spellbooks refusal "busy" | OFFLINE | 506 passed | pass | 2026-12-10 |
| RF4 | /reload between choosing and Learn: nothing changed | test_load flow "closing keeps everything (RF4)"; the modal is memory only | OFFLINE | 506 passed | pass | 2026-12-10 |
| RF5 | six tabs fit, tooltips; bound book kept until a fitting companion | layout test (tabs); test_spellbooks "type" refusal keeps the book | OFFLINE / NOT-VERIFIED (arena guide arrow) | 506 passed | open in game | 2026-12-10 |

## In-game checklist (things only the user can do)
Restart the game first (a new file in the TOC), dev build.
- [x] 1. AZEcaught: six tab icons fit in one row, the second is Abilities (book icon, tooltip "Abilities"); the arena guide arrow still points at the Arena tab (if the guide runs).
- [x] 2. Abilities: the companion's portrait, name, type icon, weak/resist element icons with x1.5 / x0.75, level; the arrows step through the roster; 4 cards (icon, name in rarity colour, power and accuracy, element, clock badge with the cooldown, type icons on a bound ability); nothing overlaps (German too).
- [x] 3. `/ggd duel book random` (or `book all`): the books list fills ("Your spellbooks (n)"), known ones with a tick, a type that cannot learn one with a red cross; Inventory > Spellbooks lists them without a Use button, tooltips with stats.
- [x] 4. Click a card: the dialog covers the panel; choose a book -> old and new side by side with green/red arrows, the warning line (and the "no attack left" line when you replace the last damaging move); Back, Cancel, the X and Escape keep everything; Learn: the card turns over with sparks in the element colour, the status line says what was learned, the book count drops, the Companion view shows the new move icon.
- [x] 5. `/ggd duel bot`: the learned move is in the Fight menu; during the duel a card click says "Not during a duel."
- [ ] 6. `/ggd ch week +n` shows another week, `/ggd ch state` the tasks (or play this week's tasks): a book task's row shows the book icon (tooltip); completing it prints "You got Tome: ..." and the book is in the list.
- [ ] 7. `/ggd duel icons`: 0 missing (now includes the Abilities view icons).

## Accepted gaps
- Checklist 6 (book icon on the task row, "You got Tome" line) and 7 (`/ggd duel icons`), R5 look: accepted open by the user on 2026-12-10 ("that is fine - cleanup continue with the next feature"); offline tests cover the logic.
