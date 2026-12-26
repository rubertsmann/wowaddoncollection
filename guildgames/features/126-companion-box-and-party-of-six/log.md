# 126 Companion box and party of six: log

Append only. Newest entry at the bottom. The last entry must say what to do next.
Format: `## <YYYY-MM-DD HH:MM> | <PLAN|DECISION|BUILD|TEST|VERIFY|DOC|DEVIATION|BLOCKED|DONE|NOTE> | <short title>` then Did / Result / Evidence / Next.

## 2026-12-12 00:12 | PLAN | Feature created
- Did: scaffolded `features/126-companion-box-and-party-of-six/` from the templates
- Result: spec.md is empty
- Evidence: n/a
- Next: fill in spec.md (goal, requirements, design, tasks, cross-cutting checklist)

## 2026-12-12 00:16 | DECISION | 10 questions answered
- Did: asked 10 questions (party model, box state, access, cost, full-party catch, party-only views, release, Caught list, box order, design delivery); user added innkeeper heal sets all needs to 100 %
- Result: every answer recorded in spec.md "Decisions"; party = 110 active list, box = resting, so no stored-data migration
- Evidence: spec.md Decisions (2026-12-12)
- Next: design round 1

## 2026-12-12 00:16 | PLAN | spec + design round 1
- Did: filled spec.md (R1-R13, T0-T8, RF1-RF6, checklist); design.md round 1 with 4 variants (A twin rings, B party belt + box ring, C spinning wheel, D party ring + box shelf) published as the mockup canvas linked in design.md
- Result: plan ready; build blocked on the design pick
- Evidence: features/126-companion-box-and-party-of-six/spec.md, design.md
- Next: user picks/mixes a round-1 variant -> design round 2 on the canvas (states: 0 party, full party, 200+ box, drag ghost, confirm); then T1

## 2026-12-12 00:18 | DECISION | design round 1 pick: B
- Did: user picked variant B (party belt + box ring, release gate in the centre)
- Result: recorded in spec.md Decisions and design.md
- Evidence: user message "we use optiuon b"
- Next: design round 2

## 2026-12-12 00:18 | PLAN | design round 2 published
- Did: canvas page "Round 2": B in idle+tooltip, dragging a party member, right-click menu and release confirm; design.md round 2
- Result: waiting for user feedback
- Evidence: canvas link in design.md (pages Round 1, Round 2)
- Next: user feedback on round 2 -> round 3 (edge states: party 0, party full + "swap" drop, 200+ box pages, a dungeon catch that waits, German strings); then T1

## 2026-12-12 00:20 | DECISION | duels skip the team pick (R14)
- Did: user asked to skip the duel preparation phase because the full party always fights; added R14, T9 and RF7 to spec.md
- Result: auto team = party in order, sent via the existing count/team actions (no protocol change); fainted left out in NPC/dungeon duels; empty party refused "noparty"; dev "both sides" keeps the pick
- Evidence: spec.md R14, T9, RF7, Decisions
- Next: user feedback on design round 2 (and on the assumption: lead fighter = party slot 1, reordered only in the box) -> round 3; then T1

## 2026-12-13 17:57 | DECISION | design round 2 (variant B) is final
- Did: user said "and implement it" after round 2; rounds 3-4 skipped
- Result: spec.md Decisions and Open questions updated
- Evidence: user message "and implement it."
- Next: T1-T9

## 2026-12-13 17:57 | BUILD | T1-T7, T9 party, box window, auto team
- Did: Core/Minigames/AzeCaught.lua (Party, Boxed with 4 sorts, MoveToParty fill/swap, MoveToBox, ReorderParty, Welcome = R10 catch/restore rule, FillNeeds, BoxIntroduction); Core/Minigames/Innkeeper.lua RestParty (heal + 4 needs 100 %, party only); Core/View/Model.lua CompanionBoxLayout/Drop/Action/Lines + BOX_* constants; UI/CompanionBox.lua (new: belt of 6 sockets, ring via DungeonRing.NewBody, pages, sort toggle, drag ghost, drops with shake/burst, release gate + right-click menu with confirm, rename); UI/InnkeeperTab.lua second tab; UI/AzeCaughtPanel.lua read-only with box badge; UI/DuelPick.lua sends the party at once (count, team), dev chat duels keep the pick; NpcDuels "noparty" refusal; Duels/Catcher/NpcDuelButton/BookShopView/AbilitiesView/DungeonCatch/DuelDev/Window -> Party(); Locales/deDE.lua +34 / -12 keys; GuildGames.toc + Dev toc
- Result: builds, all tests green
- Evidence: `luajit tests/run.lua` -> 658 passed, 0 failed
- Next: docs (T8)

## 2026-12-13 17:57 | DEVIATION | R3, R5, R8 narrowed to what was built
- Did: R3/R5 no dungeon-run refusal and no "catch waits" rule (the box opens only at an innkeeper; a dungeon run has no waiting state outside a duel); R8 party marker = the existing gold highlight of active rows, box rows get a box icon
- Result: spec.md R3, R5, R8, Design refusals and Decisions updated
- Evidence: spec.md
- Next: T8

## 2026-12-13 17:57 | TEST | stub regions in the load test
- Did: tests/test_load.lua opt-in `separateRegions` (own stub per texture/font string) for the box test only; the global switch broke the LibDBIcon minimap test
- Result: box load test and minimap test both pass
- Evidence: `luajit tests/run.lua` -> 658 passed, 0 failed
- Next: T8

## 2026-12-13 17:57 | DOC | T8 README, CHANGELOG, doc.md, verify.md
- Did: README (roster, Caught list, duels, innkeeper, new companion box paragraph), CHANGELOG "Unreleased", doc.md, verify.md; INDEX + spec status -> verifying
- Result: offline rows OFFLINE, in-game rows NOT-VERIFIED
- Evidence: `luajit tests/run.lua` -> 658 passed, 0 failed
- Next: user in-game run of the verify.md checklist (deploy with `python tools/pipeline/deploy.py guildgames`, /reload); no commit until asked

## 2026-12-13 18:14 | BUILD | one full companion hover everywhere
- Did: user asked for the pet view's full hover in the box instead of the custom lines. UI/AzeCaughtPanel.lua ShowNpcInfo with a companion = the standard companion hover (name, species, origin, health, DLvl/TLevel/arena level stacked, stats, abilities, needs as one icon row with minutes, traits, hint; no history, no hidden-values line); ShowCompanionTooltip uses it (box, Details, Abilities view, team pick, Caught rows, name). UI/Helpers.lua AddLevelLines: no DLvl explanation, order DLvl, TLevel, arena level. Model.CompanionBoxLines removed; 8 deDE keys removed
- Result: tests green, deployed
- Evidence: `luajit tests/run.lua` -> 657 passed, 0 failed; deploy.py guildgames done
- Next: user in-game check of the hover (box portrait, pet view model) plus the verify.md checklist

## 2026-12-13 18:20 | BUILD | box portraits show DLvl
- Did: user: the circle badge (bottom right) still showed the TLevel. UI/CompanionBox.lua portrait badge and release confirm show the duel level; AzeCaught.Boxed "level" sort (and the type sort's tie break) by DLvl; deDE "{rarity} · DLvl {n}" replaces the TLevel key; sort test checks the rule instead of a fixed order
- Result: tests green, deployed
- Evidence: `luajit tests/run.lua` -> 657 passed, 0 failed; deploy.py guildgames done
- Next: user in-game check of the box badges and hover, then the verify.md checklist

## 2026-12-13 18:22 | BUILD | DLvl badge on a black disc
- Did: user: the portrait number is hard to read. UI/CompanionBox.lua: a 20 px black disc (UI/Textures/Disc, 85 % alpha) under the DLvl number in the bottom right corner, hidden on empty sockets
- Result: tests green, deployed
- Evidence: `luajit tests/run.lua` -> 657 passed, 0 failed; deploy.py guildgames done
- Next: user in-game look at the badge, then the verify.md checklist

## 2026-12-26 19:12 | NOTE | open checks reworded
- Did: verify.md: the Caught list is gone.
- Result: the checks fit the current game again; nothing was checked in the game.
- Evidence: tools/test_commands.txt has a setup for each
- Next: the open checks in the game (docs/test-commands.md)
