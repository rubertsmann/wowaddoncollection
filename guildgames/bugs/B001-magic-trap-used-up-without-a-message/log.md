# B001 Magic trap used up without a message: log

Append only. Newest entry at the bottom. The last entry must say what to do next.
Format: `## <YYYY-MM-DD HH:MM> | <REPORT|TRIAGE|REPRO|HYPOTHESIS|ROOTCAUSE|FIX|TEST|VERIFY|BLOCKED|CLOSED|NOTE> | <short title>` then Did / Result / Evidence / Next.

## 2026-11-28 10:31 | REPORT | Bug created
- Did: scaffolded `bugs/B001-magic-trap-used-up-without-a-message/` from the templates
- Result: bug.md has an empty report
- Evidence: n/a
- Next: fill the Report section from the user's words, then hunt (code path, journal, offline repro)

## 2026-11-28 10:31 | TRIAGE | report filled
- Did: report and hypotheses written from the user's status review of feature 034
- Result: status reported; root cause not shown yet
- Evidence: user report 2026-11-28
- Next: answer the open questions in bug.md, then an offline repro for H1

## 2026-12-26 18:56 | FIX | message before the effect
- Did: moved the chat message in `Catcher.UseTrap` before the rope effect and protected the effect; regression test in `tests/test_load.lua`
- Result: a failing effect no longer hides the message
- Evidence: test_load: 38 passed, 1 failed (the stale dev TOC, not this)
- Next: the user uses a trap in the game (`/ggd testbugs`)
