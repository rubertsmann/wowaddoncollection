# 080 Challenge probe evaluation and cleanup: verification

Levels: `OFFLINE` (luajit suite) | `IN-GAME` (WoW client, evidence from user or disk) | `MULTI-CLIENT` (two real guild members) | `READ-ONLY` (reasoned, not run) | `NOT-VERIFIED`.
`done` needs every row at OFFLINE, IN-GAME or MULTI-CLIENT, or an explicit user acceptance below.

Evidence for the IN-GAME rows: `read_probe.lua` on the dev SavedVariables (`GuildGames-Dev.lua`, 18 sessions, 55 kills).

| ID | Requirement / Review Focus | How verified (test name or steps) | Level | Evidence (output line, file, screenshot) | Result | Date |
|---|---|---|---|---|---|---|
| R1 | reader prints E1-E7 | run on the dev SavedVariables | IN-GAME | "sessions=18 kills=55 jumps=300 events=191" | pass | 2026-12-06 |
| E1 | kill gaps of an AoE pull | no pull recorded; closest counted kills 1.23 s and 1.47 s apart | NOT-VERIFIED | killGap buckets | accepted gap | 2026-12-06 |
| E2 | type/family readable in combat | killLive.type.readable 55/55, combatTarget 967 samples, no secret | IN-GAME | read_probe E2 | pass | 2026-12-06 |
| E3 | step length per state | foot max 9.48 yd, form16 max 5.87, taxi up to 612 (excluded by state) | IN-GAME | read_probe E3 | pass | 2026-12-06 |
| E4 | loading screens / teleports | taxi jumps over 15 yd, first sample after loading dropped | IN-GAME | read_probe E4 | partly | 2026-12-06 |
| E5 | group events | never grouped in the sessions | NOT-VERIFIED | | accepted gap | 2026-12-06 |
| E6 | dialog events carry NPC ids | GOSSIP/QUEST/MERCHANT/TRAINER with npc ids | IN-GAME | 080 log 2026-12-06 12:14 | pass | 2026-12-06 |
| E7 | guild chat in combat | no test line | NOT-VERIFIED | | accepted gap | 2026-12-06 |
| R4 | cleanup | `UI/ChallengeProbe.lua` and its TOC line removed; grep empty; suite green | OFFLINE | release gate test passes | pass | 2026-12-06 |

## Accepted gaps
- E1, E5, E7 (and E4 partly): accepted by the user on 2026-12-06 ("cleanup helper ... we will use the live version and
  data now to further validate"). Defaults kept: `CHAIN_WINDOW` 1.0, `Api.IsGrouped`, chat line held until out of combat.
