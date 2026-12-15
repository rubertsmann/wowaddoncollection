# Hearts history

Status: draft | Since version: unreleased | Spec: [spec](spec.md) | Verification: [verify](verify.md)

## What it does
Shows why a companion's hearts changed: the last 50 changes with time, reason, +/- and the hearts after it.

## How to use it
Click the hearts in the AZEcaught panel (the shown companion) or the corner heart of the pet view. Click again or the
close button to close; drag to move.

## How it works
- `changeHearts` books every change in `companion.hl` (`{ t, d, r, a, n? }`); neglect losses within 30 minutes of the
  previous neglect line are merged (`n` = count). Newest 50 kept.
- `AzeCaught.HeartLedger(uid)`, `AzeCaught.CleanHeartLedger(raw)` (on load), `Model.HeartHistory(uid)`,
  `Model.HeartReasonText(entry)`; window in `UI/HeartHistory.lua`.
- Local only: not in the guild record, not in restore codes.

## Limits and known issues
- Starts empty: changes before the update are not known (the journal has lost them).
- Hearts set by dev commands or a restore code are not booked.

## Localization
Reason and window texts EN/DE; an unknown reason id is shown as it is (escaped).
