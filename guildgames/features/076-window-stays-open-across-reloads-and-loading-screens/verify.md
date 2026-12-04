# 076 Window stays open across reloads and loading screens: verification

Levels: `OFFLINE` (luajit suite) | `IN-GAME` (WoW client, evidence from user or disk) | `MULTI-CLIENT` (two real guild members) | `READ-ONLY` (reasoned, not run) | `NOT-VERIFIED`.
`done` needs every row at OFFLINE, IN-GAME or MULTI-CLIENT, or an explicit user acceptance below.

Baseline before work: `luajit tests/run.lua` -> 304 passed, 0 failed
Result after work:    `luajit tests/run.lua` -> 304 passed, 0 failed (the extended load test failed before the change)

Test T = `tests/test_load.lua` :: "load: all TOC files run in order for both identities; the window builds, a flip and a spin run" (the block after the full window opens).

| ID | Requirement / Review Focus | How verified (test name or steps) | Level | Evidence (output line, file, screenshot) | Result | Date |
|---|---|---|---|---|---|---|
| R1 | open window reopens after world load | T: leave, hide, enter -> shown | OFFLINE | 304 passed, 0 failed | pass | 2026-12-05 |
| R1 | same, in the client | zone / `/reload` with the window open | NOT-VERIFIED | needs the user | | |
| R2 | player close stays closed | T: hide outside leaving -> flag nil, enter -> stays hidden | OFFLINE | 304 passed, 0 failed | pass | 2026-12-05 |
| R3 | client hide while leaving keeps the flag | T: OnWorldLeft + hide -> flag true | OFFLINE | 304 passed, 0 failed | pass | 2026-12-05 |
| R4 | pet view not doubled | T: mode minimal -> ShowFull not called | OFFLINE | 304 passed, 0 failed | pass | 2026-12-05 |
| R5 | failure does not break loading | handler runs in `Log.Protected("window.reopen", ...)` | READ-ONLY | UI/Window.lua | | 2026-12-05 |
| RF1 | client hides on loading screen | = R3 | OFFLINE | | pass | 2026-12-05 |
| RF2 | Escape close | = R2 (direct Hide + OnHide) | OFFLINE | | pass | 2026-12-05 |
| RF3 | minimal mode | = R4 | OFFLINE | | pass | 2026-12-05 |
| RF4 | already open at PEW | T: second OnWorldEntered -> ShowFull not called | OFFLINE | | pass | 2026-12-05 |

## In-game checklist (things only the user can do)
- [ ] Open the full window, walk through a loading screen (instance portal / boat / hearthstone): window is open after it.
- [ ] Open the full window, `/reload`: window is open again. Close it, `/reload`: stays closed.
- [ ] Close with Escape, zone: stays closed. Pet view (minimal) open, `/reload`: only the pet view comes back.

## Accepted gaps
- none
