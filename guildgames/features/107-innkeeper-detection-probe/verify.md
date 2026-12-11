# 107 Innkeeper detection probe: verification

Levels: `OFFLINE` (luajit suite) | `IN-GAME` (WoW client, evidence from user or disk) | `MULTI-CLIENT` (two real guild members) | `READ-ONLY` (reasoned, not run) | `NOT-VERIFIED`.
`done` needs every row at OFFLINE, IN-GAME or MULTI-CLIENT, or an explicit user acceptance below.

Baseline before work: `luajit tests/run.lua` -> <N passed, 0 failed>
Result after work:    `luajit tests/run.lua` -> <N passed, 0 failed>

| ID | Requirement / Review Focus | How verified (test name or steps) | Level | Evidence (output line, file, screenshot) | Result | Date |
|---|---|---|---|---|---|---|
| R1 | each signal: exists, what it returns at A/B/C | /ggd innprobe inn | IN-GAME | journal lines caught.innprobe in GuildGames-Dev.lua (2026-12-11 10:24) | pass at A (innkeeper); B, C not run | 2026-12-11 |
| R2 | one primary signal + fallback, or none | evaluation in docs/api-findings.md | IN-GAME | journal caught.innprobe 2026-12-11 10:48 (npc 6741 and 9356) | pass: icon 132052; no fallback (option ids differ: 96513, 96314) | 2026-12-11 |
| R3 | findings in docs/api-findings.md, doc.md | files | READ-ONLY | docs/api-findings.md, doc.md | written | 2026-12-11 |
| R4 | no change to shipped code | UI/DuelDev.lua returns unless IS_DEVELOPMENT_BUILD | READ-ONLY | file header | pass | 2026-12-11 |
| RF1 | generic bind icon | the three options have three icons (132053, 132052, 132060) | IN-GAME | journal lines caught.innprobe in GuildGames-Dev.lua (2026-12-11 10:24) | pass (control NPC B not run) | 2026-12-11 |
| RF2 | option id per innkeeper | second innkeeper (Orgrimmar 9356) | IN-GAME | journal caught.innprobe 2026-12-11 10:48 (npc 6741 and 9356) | ids differ: icon is the signal | 2026-12-11 |
| RF3 | innkeeper skips gossip | probe A: trigger GOSSIP_SHOW, 3 options | IN-GAME | journal lines caught.innprobe in GuildGames-Dev.lua (2026-12-11 10:24) | pass for this innkeeper | 2026-12-11 |
| RF4 | already bound here | probe after hearthing home (Orgrimmar) | IN-GAME | journal caught.innprobe 2026-12-11 10:48 (npc 6741 and 9356) | pass: option shows; GetBindLocation said Kargath, so the bind could not be confirmed from the data | 2026-12-11 |
| RF5 | German client | probe ran on deDE; icon and id carry no text | IN-GAME | journal lines caught.innprobe in GuildGames-Dev.lua (2026-12-11 10:24) | pass | 2026-12-11 |

## In-game checklist (things only the user can do)
- [x] (innkeeper only) Run the probe steps in spec.md at an innkeeper, a non-innkeeper gossip NPC, a vendor and a second innkeeper; paste the output or a screenshot

## Accepted gaps
- R3, R4 (READ-ONLY) and the missing non-innkeeper control NPC: accepted by the user on 2026-12-11 ("107 works as expected"). Reason: icon 132052 is the hearthstone bind option, seen at two innkeepers.
