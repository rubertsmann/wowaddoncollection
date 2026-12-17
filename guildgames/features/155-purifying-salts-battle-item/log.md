# 155 Purifying Salts battle item: log

Append only. Newest entry at the bottom. The last entry must say what to do next.
Format: `## <YYYY-MM-DD HH:MM> | <PLAN|DECISION|BUILD|TEST|VERIFY|DOC|DEVIATION|BLOCKED|DONE|NOTE> | <short title>` then Did / Result / Evidence / Next.

## 2026-12-16 11:18 | PLAN | Feature created
- Did: scaffolded `features/155-purifying-salts-battle-item/` from the templates
- Result: spec.md is empty
- Evidence: n/a
- Next: fill in spec.md (goal, requirements, design, tasks, cross-cutting checklist)

## 2026-12-16 11:21 | PLAN | Spec written
- Did: filled spec.md (goal, 5 requirements, 4 tasks, 3 review focus items, checklist) and the verify.md rows from the 11-item plan
- Result: planned; open questions listed in spec.md
- Evidence: n/a (plan only)
- Next: answer the open questions, then T1

## 2026-12-17 21:05 | BUILD | Built with the item batch 151-160
- Did: user asked to build every open item in one go; all tasks done (catalog, effect, deDE, tests, README/CHANGELOG, feature files); DEVIATION logged in spec.md Decisions: R2/R4: the effect text lists burn, poison, bleed, decay, silence and taunt plus lowered stats (the existing cleanse also resets negative stages); stun and sleep are not named.
- Result: offline suite green; status verifying
- Evidence: `luajit tests/run.lua` -> 758 passed, 0 failed
- Next: deploy, then the user's in-game checklist in verify.md


## 2026-12-17 21:08 | BLOCKED | Deployed; waiting for the in-game checks
- Did: `python tools/pipeline/deploy.py guildgames` -> "GuildGames-Dev: 121 files, 11 written, 0 removed" (no TOC change: /reload is enough)
- Result: the dev copy has the item batch 151-160
- Evidence: deploy output above; `luajit tests/run.lua` -> 758 passed, 0 failed
- Next: user runs the verify.md in-game checklist (needs: user, game); icons are checked there
