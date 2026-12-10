# 087 Catch chance by kill speed: log

Append only. Newest entry at the bottom. The last entry must say what to do next.
Format: `## <YYYY-MM-DD HH:MM> | <PLAN|DECISION|BUILD|TEST|VERIFY|DOC|DEVIATION|BLOCKED|DONE|NOTE> | <short title>` then Did / Result / Evidence / Next.

## 2026-12-08 12:01 | PLAN | Feature created
- Did: scaffolded `features/087-catch-chance-by-kill-speed/` from the templates
- Result: spec.md is empty
- Evidence: n/a
- Next: fill in spec.md (goal, requirements, design, tasks, cross-cutting checklist)

## 2026-12-08 12:01 | PLAN | feature for the kill-speed chance (started as bugs B016/B017)
- Did: scaffolded the folder; spec from the user's decision and the B017 fix already built
- Result: R1-R7, T1-T8
- Evidence: bugs/B017-catch-chance-always-20-percent-and-charms-do-not-change-it/bug.md
- Next: plain ring before the throw

## 2026-12-08 12:05 | BUILD | T1-T7: chance by time, Steady Hand, plain ring, name fallback, docs
- Did: Core/Minigames/AzeCaught.lua, Core/Game/Catcher.lua (StyleIcon: plain ring until armed), Core/Minigames/Items.lua, Locales/deDE.lua, README.md, CHANGELOG.md, tests (test_azecaught, test_item_batch, test_items, test_load)
- Result: plain-ring test failed first (`the ring stays plain until the throw ...: expected nil, got 0.94`), passes after
- Evidence: `luajit tests/run.lua` -> 378 passed, 0 failed
- Next: T8: deploy and run the in-game checklist in verify.md (needs the user)

## 2026-12-08 21:08 | VERIFY | T8 in-game checklist
- Did: the user ran the in-game checklist (verify.md items 1-5) with the dev copy
- Result: pass ("did that and looked good"); R4 now IN-GAME
- Evidence: user report in chat, 2026-12-08
- Next: commit; then done (INDEX needs the commit hash), ships with the next release

## 2026-12-08 21:40 | DONE | released in 1.4.0
- Did: release commit abd5b1e, tag guildgames/v1.4.0, CurseForge file 10145315
- Result: done; in-game checklist and R5 passed (user)
- Evidence: `luajit tests/run.lua` -> `398 passed, 0 failed`; zip sha256 01f51d56...349c reproducible
- Next: none

## 2026-12-08 21:34 | NOTE | correction
- Did: the DONE entry above is stamped 21:40, a guessed time; the release was before 21:34
- Result: n/a
- Evidence: n/a
- Next: none
