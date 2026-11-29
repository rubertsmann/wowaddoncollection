# B007 Settings page opens with empty values

- Status: fixed
- Severity: S3
- Reported: 2026-11-29
- Found in: 0.18.0
- Fixed in: 0.18.1
- Links: [log](log.md)

## Report
- Who saw it: the user
- Build / version: live 0.18.0
- Where: game options, Options > AddOns > GuildGames AZEcaught (rope icon + minimal pet view settings)
- What happened (their words): "often the settings just visually reset are empty ... once one value is refreshed all other get displase"
- Expected: the page shows the stored values (rope icon on/off, x, y, size, pet view labels and sliders) as soon as it opens
- How often: often (not every time)

## Reproduction
- Steps: open the game options right after login/reload and go to the GuildGames AZEcaught page: button labels and the x / y / size numbers are blank; click any - / + / toggle and every value appears.
- Offline repro: `tests/test_load.lua` "load: all TOC files run in order ..." (options page part): the page must be built to the end and carry an `OnRefresh` hook that fills the values.

## Root cause
`UI/AzeCaughtOptions.lua` `Options.Build`: the page is a new frame without a parent and is never hidden, so it counts as shown from the start. When the options window parents and shows it, its visibility does not change, so `OnShow` (the only place that called `Options.Refresh`) does not fire. The labels and numbers stay at the empty text they were created with until a button calls `Options.Change` -> `Options.Refresh`. After you leave the page and come back, the frame was hidden, so `OnShow` fires and the values appear. That is why the page is only "often" empty.

Second finding (offline, maybe in game): `UI/AzeCaughtOptions.lua:99` called `slider[part]:SetText` on anything that was truthy. In the test stub that threw, so `Build` stopped before the `OnShow` script and the registration and the tests never reached them. In game the template parts are font strings, so this most likely does not happen, but if a client gives something else the result is the same blank page.

## Fix
- Change: `UI/AzeCaughtOptions.lua`: `frame:Hide()` right after `CreateFrame`, so the options window's `Show()` is a real change and `OnShow` refreshes; also set `frame.OnRefresh` / `frame.refresh` (the refresh hooks the Settings window and the old interface options call); the slider label clearing only calls `SetText` on a real region.
- Regression test: `tests/test_load.lua` (options page part). FAIL before: `tests/test_load.lua:400: the options page was built to the end and has an OnRefresh hook`; after: `281 passed, 0 failed`.
- Protocol / schema: unchanged
- CHANGELOG: "Fixed: the AZEcaught options page no longer opens with empty labels and values (B007)."

## Verification
| Check | How | Level | Evidence | Result | Date |
|---|---|---|---|---|---|
| regression test | `luajit tests/run.lua` | OFFLINE | `281 passed, 0 failed` | pass | 2026-11-29 |
| reported symptom gone | /reload, open Options > AddOns > GuildGames AZEcaught as the first page: labels and numbers are filled at once | IN-GAME | the user: "seems to work" | pass | 2026-11-29 |

## Open questions
- none (the symptom is gone in game; the line-99 guard stays as a safety net)

## Accepted gaps
- none yet
