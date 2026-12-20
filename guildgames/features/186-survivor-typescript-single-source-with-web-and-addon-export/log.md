# 186 Survivor TypeScript single source with web and addon export: log

Append only. Newest entry at the bottom. The last entry must say what to do next.
Format: `## <YYYY-MM-DD HH:MM> | <PLAN|DECISION|BUILD|TEST|VERIFY|DOC|DEVIATION|BLOCKED|DONE|NOTE> | <short title>` then Did / Result / Evidence / Next.

## 2026-12-20 09:59 | PLAN | Feature created
- Did: scaffolded `features/186-survivor-typescript-single-source-with-web-and-addon-export/` from the templates
- Result: spec.md is empty
- Evidence: n/a
- Next: fill in spec.md (goal, requirements, design, tasks, cross-cutting checklist)

## 2026-12-20 10:05 | PLAN | Migration plan written
- Did: filled spec.md (R1-R10, RF1-RF6, T1-T22, decisions D1-D11 from the user's 10 answers); verify.md rows created
- Result: plan ready for review; no code touched
- Evidence: spec.md
- Next: user reviews the plan and answers how to group the open work into the baseline commit (T1); then T1, T2 spike

## 2026-12-20 10:09 | DECISION | Baseline is the 1.16.0 release
- Did: the Survivor session committed and released the open work (features 181-185) as GuildGames 1.16.0
- Result: T1 baseline = 9e598cc (tag guildgames/v1.16.0, on origin/master); the open question about grouping is gone
- Evidence: `git log --oneline -1 9e598cc` -> "release(guildgames): 1.16.0 (...)"
- Next: on the user's go: tag guildgames-survivor-pre-ts on 9e598cc, branch survivor-ts, commit the plan there, then T2 spike

## 2026-12-20 10:25 | BUILD | T1 baseline tag and branch
- Did: local tag guildgames-survivor-pre-ts on 9e598cc; branch survivor-ts from it; status in-progress
- Result: rollback point set; master untouched
- Evidence: `luajit tests/run.lua` -> "797 passed, 0 failed"
- Next: T2 TSTL spike in guildgames/survivor/
