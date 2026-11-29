# 060 Saved data per character: log

Append only. Newest entry at the bottom. The last entry must say what to do next.
Format: `## <YYYY-MM-DD HH:MM> | <PLAN|DECISION|BUILD|TEST|VERIFY|DOC|DEVIATION|BLOCKED|DONE|NOTE> | <short title>` then Did / Result / Evidence / Next.

## 2026-11-29 21:26 | PLAN | Feature created
- Did: scaffolded `features/060-saved-data-per-character/` from the templates
- Result: spec.md is empty
- Evidence: n/a
- Next: fill in spec.md (goal, requirements, design, tasks, cross-cutting checklist)

## 2026-11-29 21:27 | PLAN | spec written: schema 4, state per character, legacy to first login
- Did: read Store.lua, Events.lua (load order), AzeCaught.State, Wallet, Runner/LaneRunner state, Store.Prune; filled spec.md (R1-R8, T1-T8, RF1-RF5)
- Result: plan ready; found Store.Prune drops other characters' game records (their casino nets) when in another guild -> R6
- Evidence: Core/Data/Store.lua:161 keeps only keptName; Events.lua:67 sets db.me only at PLAYER_LOGIN, Store.Init sanitizes at ADDON_LOADED
- Next: user OK on the plan, then T1/T2 failing tests

## 2026-11-29 21:48 | PLAN | plan re-scanned by a subagent; 7 requirements added
- Did: read-only subagent scan of the plan against the code; checked its arena finding myself (Arena.lua:585, :1172, AzeCaught.lua:1974)
- Result: added R8-R14 (owner name at bind, pending marks, settings stay account-wide, Me(), alias re-key, roster filter, /gg clean), T9, T10, RF6, RF7; T6 is L (17 test files). Opened B009 (arena wipe on character switch, exists today)
- Evidence: subagent report; Arena.lua:1172 empties ch/an/bt/co when one entry fails the owner check
- Next: user answers the two open questions (paidWeek per alt; legacy arena entries), then T1/T2

## 2026-11-29 22:30 | DECISION | defaults for the two open questions
- Did: user said "go ahead implement it" without answering; took the defaults
- Result: weekly payout per character; legacy arena entries and pending stakes go to the character they name
- Evidence: spec.md Decisions
- Next: build

## 2026-11-29 22:30 | BUILD | T3-T5, T9, T10: state per character
- Did: Core/Data/Store.lua (schema 4, legacy, Character, BindCharacter, RenameCharacter, IsOwnCharacter, SanitizeCharacter, Prune/Clean/Canonicalize keep and re-key own characters); AzeCaught.State/Settings; Wallet ledger/casinoDay/PendingStake; Runner/LaneRunner state; Survivor/LaneRunner pending marks; Model; Games.StoredRecords (+ Catcher, AzeCaughtPanel, GamesTab); Events bind first at PLAYER_LOGIN and rename on the late name fix; settings callers (Catcher, Window)
- Result: builds; 32 old-layout tests failed as expected
- Evidence: luajit tests/run.lua -> "250 passed, 32 failed"
- Next: T6

## 2026-11-29 22:30 | TEST | T1, T2, T6: tests on the new layout
- Did: tests/run.lua Harness.load; 15 test files moved to it / Store.Character(); test_wallet B008 test rewritten; new tests/test_character_state.lua (8 tests)
- Result: T2 found a real case: early name claims legacy while the full name holds its arena -> rename now merges field by field (DEVIATION in spec Decisions); a self-merge journal overflow fixed
- Evidence: luajit tests/run.lua -> "290 passed, 0 failed"
- Next: T8 in game (verify.md checklist); then release

## 2026-11-29 22:30 | DOC | T7
- Did: CHANGELOG (Unreleased, 3 lines), README (per character section, gift wording), Catcher/deDE gift string, doc.md, verify.md
- Result: status verifying (features/INDEX.md, spec.md)
- Evidence: verify.md
- Next: user runs the in-game checklist in verify.md (needs a build: tools/deploy.ps1)

## 2026-11-29 22:49 | VERIFY | dev build migrated in game, first character unchanged
- Did: user reloaded on the dev build; compared GuildGames-Dev.lua (schema 4) with WoW's backup GuildGames-Dev.lua.bak (schema 3, 22:32)
- Result: every checked field the same on the claiming character; settings moved to ui.caught; legacy and top-level caught gone; the live GuildGames is still 0.18.1 (schema 3, untouched)
- Evidence: journal "2026-11-29 22:32:19 INFORMATION [caught.load] the character's state was bound :: characters=1 claimedLegacy=true"
- Next: user logs in a second character on the dev build (fresh 20g, /gg gift once), then back to the first

## 2026-11-29 22:52 | VERIFY | second character starts fresh in game
- Did: user logged in a second character on the dev build and reloaded; read GuildGames-Dev.lua (22:51:54)
- Result: second character: 20.00g, no items, no companions, gift unclaimed; first character unchanged (1718.77g, items, 25 open arena entries) apart from its own food/water at 22:49; ui.caught shared
- Evidence: journal "2026-11-29 22:51:35 INFORMATION [caught.load] the character's state was bound :: characters=2"
- Next: /gg gift on the second character, then back to the first and /reload

## 2026-11-29 22:59 | DONE | released as 0.19.0 (060 only, 059 kept out)
- Did: user "works fine - commit push release"; user chose to release 060 without 059 (059 changes taken out of the tree, backed up, restored after the release)
- Result: status done; B008 fixed, B009 verifying (Fixed in 0.19.0)
- Evidence: see the release commit
- Next: none for 060
