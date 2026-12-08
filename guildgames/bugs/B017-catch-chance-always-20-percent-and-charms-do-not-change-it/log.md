# B017 Catch chance always 20 percent and charms do not change it: log

Append only. Newest entry at the bottom. The last entry must say what to do next.
Format: `## <YYYY-MM-DD HH:MM> | <REPORT|TRIAGE|REPRO|HYPOTHESIS|ROOTCAUSE|FIX|TEST|VERIFY|BLOCKED|CLOSED|NOTE> | <short title>` then Did / Result / Evidence / Next.

## 2026-12-08 11:43 | REPORT | Bug created
- Did: scaffolded `bugs/B017-catch-chance-always-20-percent-and-charms-do-not-change-it/` from the templates
- Result: bug.md has an empty report
- Evidence: n/a
- Next: fill the Report section from the user's words, then hunt (code path, journal, offline repro)

## 2026-12-08 11:51 | REPORT | user report: always 20%, "?" in the catch line
- Did: filled the Report from the user's words (one report, two bugs: B016 the name, B017 the chance)
- Result: reported
- Evidence: the user's message; SavedVariables journal has no roll lines left (only icon/model noise, all `health=hidden`)
- Next: root cause in code

## 2026-12-08 11:51 | ROOTCAUSE | hidden health always rolls at the 35% threshold
- Did: read AzeCaught.Chance/Throw/OnDeath, Items charms, Catcher.StyleIcon; feature 039 log
- Result: hidden health -> THROW_HEALTH -> 20% for every normal NPC; Steady Hand only moves the health best moment
- Evidence: FAIL `tests/test_azecaught.lua:67: killed 0.5 s after the throw: 0.2`
- Next: the user decides the mechanic

## 2026-12-08 11:51 | FIX | chance by time from throw to death
- Did: user decision "started catch - to death"; AzeCaught.Chance by elapsed seconds (90% to 1 s, 20% at 3 s), Steady Hand 1.5 s, live ring (Catcher.ColorRing), escape line with seconds, dev chance command, README, deDE, CHANGELOG
- Result: verifying
- Evidence: `luajit tests/run.lua` -> 377 passed, 1 failed (test_model_view: concurrent feature 086 code, not this fix)
- Next: deploy (`python tools/pipeline/deploy.py guildgames`) and run the in-game rows of the Verification table

## 2026-12-08 12:05 | NOTE | moved into feature 087
- Did: the mechanic change and this fix are planned and verified in features/087-catch-chance-by-kill-speed
- Result: verification rows live in 087 verify.md
- Evidence: features/087-catch-chance-by-kill-speed/spec.md
- Next: close together with 087 after the in-game checklist

## 2026-12-08 21:08 | VERIFY | fix checked in game
- Did: the user ran feature 087's in-game checklist (which covers this bug) with the dev copy
- Result: pass ("did that and looked good")
- Evidence: user report in chat, 2026-12-08
- Next: commit; close when it ships in the next release
