# 107 Innkeeper detection probe: log

Append only. Newest entry at the bottom. The last entry must say what to do next.
Format: `## <YYYY-MM-DD HH:MM> | <PLAN|DECISION|BUILD|TEST|VERIFY|DOC|DEVIATION|BLOCKED|DONE|NOTE> | <short title>` then Did / Result / Evidence / Next.

## 2026-12-11 10:09 | PLAN | Feature created
- Did: scaffolded `features/107-innkeeper-detection-probe/` from the templates
- Result: spec.md is empty
- Evidence: n/a
- Next: fill in spec.md (goal, requirements, design, tasks, cross-cutting checklist)

## 2026-12-11 10:12 | PLAN | spec: innkeeper detection probe
- Did: spec.md filled: candidate signals S1-S7, /dump probe steps at an innkeeper, a gossip NPC and a vendor, RF1-RF5; no code (user: plan only)
- Result: plan ready; nothing built
- Evidence: spec.md
- Next: user runs the probe steps in spec.md and pastes the output or a screenshot; then T2 evaluates the signals

## 2026-12-11 10:18 | BLOCKED | probe output not on disk
- Did: user ran the /dump commands next to an innkeeper with the hearthstone option; user's UI wish recorded in spec Decisions (extra dialog line, else a tab on the right side); probe steps extended with /fstack and /chatlog
- Result: the output is not readable here: newest screenshot in _forever_\Screenshots is from 2026-11-28, no WoWChatLog.txt in _forever_\Logs
- Evidence: directory listing of _forever_\Screenshots and _forever_\Logs
- Next: user pastes the /dump output, or repeats it between two /chatlog commands so WoWChatLog.txt can be read; then T2

## 2026-12-11 10:21 | NOTE | /chatlog gives nothing; probe moved to saved variables
- Did: user ran /chatlog + the dumps + /reload; WoWChatLog.txt is 0 bytes (/dump prints with AddMessage, not as chat). spec.md probe steps now use /run lines that store into GuildGamesDevDB (as the 080 challenge probe did)
- Result: still no probe data
- Evidence: _forever_\Logs\WoWChatLog.txt 0 bytes, 10:19
- Next: user runs the /run lines at innkeeper, gossip NPC, vendor, second innkeeper, then /reload; read GuildGames-Dev.lua

## 2026-12-11 10:27 | BUILD | /ggd innprobe dev command
- Did: UI/DuelDev.lua (dev build only): /ggd innprobe [label] reads gossip options (all fields), GetNumOptions/GetText/quests, GetGossipOptions, tooltip lines, IsResting, GetBindLocation, GossipFrame and GreetingPanel children; at once if the dialog is open, else at the next GOSSIP_SHOW/MERCHANT_SHOW; chat + journal "innprobe". README dev line. spec R4 and probe steps updated (user asked for a command)
- Result: tests green; deployed to the dev copy
- Evidence: `luajit tests/run.lua` -> 557 passed, 0 failed
- Next: user /reload, /ggd innprobe inn at the innkeeper (+ fm, vendor, inn2), /reload; read the journal lines "innprobe" from WTF\...\SavedVariables\GuildGames-Dev.lua; then T2

## 2026-12-11 10:31 | VERIFY | innkeeper probe result
- Did: read journal lines caught.innprobe from WTF\...\SavedVariables\GuildGames-Dev.lua; wrote docs/api-findings.md, doc.md, verify rows
- Result: recognisable. C_GossipInfo.GetOptions() at GOSSIP_SHOW gives the bind option icon 132052, gossipOptionID 96513 (other options 132053/96511 dungeons, 132060/142299 vendor); GetGossipOptions absent; tooltip title localized ("Gastwirt"); IsResting true; GossipFrame is Mainline (GreetingPanel.ScrollBox, GoodbyeButton)
- Evidence: journal 2026-12-11 10:24:43, npc 6741, deDE
- Next: optional checks (second innkeeper, a flight master, the home inn); plan the follow-up feature (companion wounds between duels, healed at an innkeeper) once the user asks

## 2026-12-11 10:52 | VERIFY | second innkeeper and home inn
- Did: read journal lines 10:48 (inn2 and the first home run were the Undercity innkeeper 6741 again; the second home run was Orgrimmar 9356 after hearthing)
- Result: icon 132052 at both; option ids differ (96513 vs 96314), so no id fallback; the bind option shows after hearthing home; GetBindLocation said "Kargath" in both places (unreliable)
- Evidence: GuildGames-Dev.lua journal 2026-12-11 10:48:18-10:48:55
- Next: optional control NPC; 107 can be set done once the user accepts that gap (probe command stays dev-only)

## 2026-12-11 11:44 | DONE | user accepted the remaining rows
- Did: recorded the user's acceptance in verify.md "Accepted gaps"; status done in spec.md and INDEX.md
- Result: done; not committed yet (commit hash goes into INDEX.md when the user asks for the commit)
- Evidence: user message 2026-12-11
- Next: commit when the user asks
