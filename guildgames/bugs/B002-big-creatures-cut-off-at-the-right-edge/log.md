# B002 Big creatures cut off at the right edge: log

Append only. Newest entry at the bottom. The last entry must say what to do next.
Format: `## <YYYY-MM-DD HH:MM> | <REPORT|TRIAGE|REPRO|HYPOTHESIS|ROOTCAUSE|FIX|TEST|VERIFY|BLOCKED|CLOSED|NOTE> | <short title>` then Did / Result / Evidence / Next.

## 2026-11-28 10:31 | REPORT | Bug created
- Did: scaffolded `bugs/B002-big-creatures-cut-off-at-the-right-edge/` from the templates
- Result: bug.md has an empty report
- Evidence: n/a
- Next: fill the Report section from the user's words, then hunt (code path, journal, offline repro)

## 2026-11-28 10:31 | TRIAGE | report filled
- Did: report and hypotheses written from the user's status review of feature 043
- Result: status reported; root cause not shown yet
- Evidence: user report 2026-11-28
- Next: answer the open questions in bug.md, then an offline repro for H1

## 2026-12-26 18:56 | NOTE | frames grew since the report
- Did: compared the reported frame size with today's code; pinned both sizes in `tests/test_model_view.lua`
- Result: not reproduced; probably gone since the larger frames
- Evidence: `ModelView.PRESET.actor.pad` 1.8, `PET_PAD` 2, report at 1.15
- Next: the user looks at a very big creature in Companion Survivor and Companion Surfer (`/ggd testbugs`)
