# 200 Rename to AzeCaught Companion Surfer and Companion Survivor: log

Append only. Newest entry at the bottom. The last entry must say what to do next.
Format: `## <YYYY-MM-DD HH:MM> | <PLAN|DECISION|BUILD|TEST|VERIFY|DOC|DEVIATION|BLOCKED|DONE|NOTE> | <short title>` then Did / Result / Evidence / Next.

## 2026-12-26 14:34 | PLAN | Feature created
- Did: scaffolded `features/200-rename-to-azecaught-companion-surfer-and-companion-survivor/` from the templates
- Result: spec.md is empty
- Evidence: n/a
- Next: fill in spec.md (goal, requirements, design, tasks, cross-cutting checklist)

## 2026-12-26 14:34 | PLAN | Spec written
- Did: counted every name in the repo, wrote spec.md (R1-R9, T1-T12, D1-D4)
- Result: AzeCatch has 0 hits; the open spelling is AZEcaught (321 in guildgames, history included). No code changed.
- Evidence: `grep -rniE 'aze[ _-]?catch'` and a file name search without a hit
- Next: user confirms or changes D1-D4, then T1 (baseline suites)

## 2026-12-26 14:35 | PLAN | CurseForge listing added
- Did: read the General and Description pages of project 1815339 (nothing changed there), wrote curseforge-listing.md, added R10, RF6, T12, T13, D5
- Result: the project is still named "Guild Pet Fights - AzeCatch"; its description also has outdated rules
- Evidence: curseforge-listing.md
- Next: user confirms or changes D1-D5, then T1 (baseline suites)

## 2026-12-26 15:00 | DECISION | Go from the user
- Did: D1 to D5 accepted; D6 to D8 added in spec.md
- Result: status in-progress, now verifying
- Evidence: n/a
- Next: T1 to T12

## 2026-12-26 15:00 | BUILD | T1 to T10 and T12
- Did: `title` option (LibGuildSync), dev TOC title, all displayed names EN and DE, tests/test_names.lua (failed first, 4 of 5), wallet history hover, skills page, READMEs, skill descriptions, CHANGELOG, upload display name
- Result: ids, saved data, prefix, folder and message shapes unchanged. The public skills page was not republished.
- Evidence: baseline guildgames 929, libguildsync 59, professionshare 772, all 0 failed
- Next: T11

## 2026-12-26 15:00 | TEST | T11 suites and dev deploy
- Did: every guildgames test file as its own process, the other suites beside it, then `python tools/pipeline/deploy.py guildgames`
- Result: all green once two old test problems are set aside (both also in commit 9f5e49c): test_load.lua and test_options_layout.lua need the global `time` that an earlier test file leaves behind (6 failures when run alone, none with `time` defined); the "/ggd duel both" test fails at random in about 2% of runs (5 of 250 clocks, the same 5 on both trees)
- Evidence: guildgames 934 tests, 6 failed for the reason above and passed on the rerun; libguildsync 60 passed; professionshare 772 passed; pipeline 20 OK; survivor npm test exit 0; `GuildGames-Dev: 134 files, 41 written`
- Next: user restarts the game and goes through the in-game checklist in verify.md; T13 (CurseForge listing) after the release upload and the user's yes

## 2026-12-26 21:57 | BUILD | T13 CurseForge page changed, 1.23.0 released
- Did: on the user's request released 1.23.0 (file 10633359) and saved the new project name, summary and description; slug and logo unchanged
- Result: the page reads "AzeCaught"; against the draft the text also names the main companion, rounds in duels, duels with other guilds and the tour
- Evidence: "Changes saved successfully"; commit 55115db, tag guildgames/v1.23.0
- Next: user goes through the in-game checklist in verify.md
