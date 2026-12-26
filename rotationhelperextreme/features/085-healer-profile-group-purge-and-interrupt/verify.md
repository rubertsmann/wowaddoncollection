# 085 Healer profile: group, purge and interrupt: verification

Levels: `OFFLINE` (luajit suite) | `IN-GAME` (WoW client, evidence from user or disk) | `MULTI-CLIENT` (two real guild members) | `READ-ONLY` (reasoned, not run) | `NOT-VERIFIED`.
`done` needs every row at OFFLINE, IN-GAME or MULTI-CLIENT, or an explicit user acceptance below.

Baseline before work: `luajit tests/run.lua` -> 41 passed, 0 failed
Result after work:    `luajit tests/run.lua` -> 50 passed, 0 failed

| ID | Requirement / Review Focus | How verified (test name or steps) | Level | Evidence (output line, file, screenshot) | Result | Date |
|---|---|---|---|---|---|---|
| R1 | group members readable? | offline test + probe run in a dungeon group | IN-GAME | SavedVariables `RotationHelperExtreme-Dev.lua`, run 3: group_health secret 468 (combat), group_debuff error 464 (combat) / ok 11 (idle) | pass (answer: hidden in combat) | 2026-12-06 |
| R2 | enemy buffs readable? | probe run | IN-GAME | same file: target_buff ok 696 (idle), error 110 (combat) | pass (answer: out of combat only) | 2026-12-06 |
| R3 | enemy casts visible? | probe run | IN-GAME | same file: target_cast.channel secret 2 / none 109 (combat), casting secret 4 / none 88 (idle) | pass (presence only); plain cast in combat not caught | 2026-12-06 |
| R4 | hidden value on a status bar | probe run | IN-GAME | same file: display_bar_value ok 117, display_text ok 117, display_bar_read secret | pass | 2026-12-06 |
| R5 | spellbook scan | offline: "api: target casting from presence, dispel types, spellbook highest ranks"; in game T7 | OFFLINE | 46 passed | pass offline | 2026-12-06 |
| R6, R7 | role table, template | offline: "templates: shaman healing from the spellbook, ..."; in game: user created the template | IN-GAME | SavedVariables `RotationHelperExtreme-Dev.lua` (read 2026-12-06 22:20): profile "Shaman healing1" with 11 rules (every role found), 3 fights recorded with it | pass | 2026-12-06 |
| R8 | condition kinds | offline: "rules: target casting, group effect and target buff types ..." | OFFLINE | 50 passed | pass offline; in game open (Earth Shock on a casting enemy) | 2026-12-06 |
| R10 | up-next count, same-priority levels, "or" marks | offline: "rules: priority levels, same-level runs ..."; simulator shot with 7 icons, 2 borders, "or" marks | OFFLINE | 50 passed; sim shot | pass offline | 2026-12-06 |
| R11 | my buff on my target / focus (Riptide on the selected member) | offline: "tracker and rules: my heal over time on my target ..."; probe round 4 (names and cast target readable in combat) | OFFLINE | 50 passed; probe: identity_target_name ok 19 (combat), sent_target ok 2 (combat) | target: pass offline; focus: NOT-VERIFIED (no focus in any run) | 2026-12-06 |
| R12 | hidden buff believed at most N s (Water Shield charges) | offline: "rules: a hidden buff believed at most combatTrust seconds ..."; probes 5-6: no in-combat signal for a removed buff or a charge count | OFFLINE | 50 passed; findings in docs/api-findings.md | pass offline; in game open | 2026-12-06 |
| R9 | never raises | offline: "api: every value secret", "no client APIs", "every API raises"; simulator | OFFLINE | 43 passed; sim 0 Lua errors, no probe errors | pass | 2026-12-06 |
| RF1 | hidden unit / cast field | offline: secret test (group_exists secret), cast field 8 secret | OFFLINE | 43 passed | pass | 2026-12-06 |
| RF2 | solo | offline: party3 absent stops the scan; "no client APIs" | OFFLINE | 43 passed | pass | 2026-12-06 |
| RF3 | SetMinMaxValues raises on a hidden value | offline: display_bar_range error, run continues | OFFLINE | 43 passed | pass | 2026-12-06 |
| RF4 | unlearned spell in template | offline: templates test (3 roles missing, left out) | OFFLINE | 46 passed | pass | 2026-12-06 |
| RF5 | no cast -> none | offline: channel none | OFFLINE | 43 passed | pass | 2026-12-06 |

## In-game checklist (things only the user can do)
- [ ] T2: `/reload`, `/shhd probe 300` in a group; stand idle 20 s next to a poisoned member if possible; target an
  enemy with a magic buff; fight a caster and interrupt it once with Earth Shock, let it finish one cast; `/shhd probe
  report`; then `/reload` so the SavedVariables are written. Expected: report lines `group debuffs seen`,
  `target buffs seen`, `target casts seen`, and per context the `group_*`, `target_buff_*`, `target_event:*`,
  `target_cast*`, `display_*` counts. (done, 2026-12-06, plus rounds 4-6)
- [x] Template created in game (11 rules).
- [ ] Fight a caster: Earth Shock moves to the top while it casts.
- [ ] Select a member, cast Riptide: "my Riptide on my target" turns `timer`, then missing after its duration;
  another member: Riptide recommended at once.
- [ ] Water Shield condition with "hidden: gone after N s": recommended again N s into a fight.
- [ ] Optional: a run with `/focus` on a member (for `focusmybuff`).

## Accepted gaps
- none yet
