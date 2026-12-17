# 139 Challenge Start buttons follow the run state: verification

Levels: `OFFLINE` (luajit suite) | `IN-GAME` (WoW client, evidence from user or disk) | `MULTI-CLIENT` (two real guild members) | `READ-ONLY` (reasoned, not run) | `NOT-VERIFIED`.
`done` needs every row at OFFLINE, IN-GAME or MULTI-CLIENT, or an explicit user acceptance below.

Baseline before work: `luajit tests/run.lua` -> 715 passed, 0 failed
Result after work:    `luajit tests/run.lua` -> 727 passed, 0 failed

| ID | Requirement / Review Focus | How verified (test name or steps) | Level | Evidence (output line, file, screenshot) | Result | Date |
|---|---|---|---|---|---|---|
| R1 | Click shows 3, 2, 1 at once, status too | test_challenges_ui "the run's Start shows 3, 2, 1 from the click, then Running, then Done"; test_challenge_start_state "the countdown shows 3, 2, 1 ..." | OFFLINE | 727 passed | pass (look in game open) | 2026-12-16 |
| R2 | Running, time left ticks while shown | same UI test (Running); "the time left ticks only while the panel is shown during a run" | OFFLINE | 727 passed | pass (look in game open) | 2026-12-16 |
| R3 | Done after the run; Solo only grouped, reason in tooltip | start_state "after the run Done ...", "grouped reads Solo only ..." | OFFLINE | 727 passed | pass | 2026-12-16 |
| R4 | Group join in countdown/run -> true state | UI "a group joined in the countdown puts Start on Solo only ..." | OFFLINE | 727 passed | pass | 2026-12-16 |
| R5 | Circle Start -> countdown -> Stop -> Start; off in run | UI "the circle button counts down, reads Stop ..."; start_state "circle state ..." | OFFLINE | 727 passed | pass (in-game attempt open) | 2026-12-16 |
| R6 | /reload mid-run shows Running | start_state "a running run reads Running ... (also after a /reload)": state from `Challenges.Running()` only; the tracker fires CHALLENGES_CHANGED on load with a run on | OFFLINE | 727 passed | pass (in-game /reload open) | 2026-12-16 |
| RF1 | Click while grouped: Solo only, no countdown | start_state grouped test; the button is off, so no click | OFFLINE | 727 passed | pass | 2026-12-16 |
| RF2 | Group in second 2: not stuck on 2 | UI group test, start_state "also over a countdown still shown" | OFFLINE | 727 passed | pass | 2026-12-16 |
| RF3 | /reload mid-run: Running, right time | as R6 (time from `endsAt`) | OFFLINE | 727 passed | pass | 2026-12-16 |
| RF4 | Hidden view: no ticker | UI ticker test (hidden -> cancelled, no new one) | OFFLINE | 727 passed | pass | 2026-12-16 |
| RF5 | Run ends by its timer: Done without reopening | UI test: `Challenges.Tick` + CHALLENGES_CHANGED -> Done | OFFLINE | 727 passed | pass | 2026-12-16 |

## In-game checklist (things only the user can do)
- [ ] Deployed 2026-12-16 13:46, `/reload`. `/gg` > Challenges, solo: click Start -> the button reads 3, 2, 1 (off), then Running; the status line's time left counts down each second.
- [ ] During the run: close and reopen the panel -> still Running with the right time; `/reload` -> Running.
- [ ] After the run (or `/ggd ch run short 60` before Start, then wait): button reads Done; hover -> reason in the tooltip.
- [ ] Join a group (if the run is used: `/ggd ch reset run` first): button reads Solo only, hover shows the reason; leave -> Start.
- [ ] German UI (`/gg locale deDE`, `/reload`): Läuft / Erledigt / Nur solo / Stoppen fit their buttons (screenshot).
- [ ] Week with the circle (`/ggd ch add circle`): row button Start -> 3, 2, 1 -> Stop; click Stop -> attempt ends, button back to Start; during the run's countdown the circle button is off.

## Accepted gaps
- none
