# Main companion is the first in the party

Status: verifying | Since version: 1.23.0 | Spec: [spec](spec.md) | Verification: [verify](verify.md)

## What it does
The first companion of your party is your main companion. Companion Dash, Companion Surfer and Companion Survivor play
with it, and it is shown first after the login. A gold dot marks it in the party.

## How to use
- UI: AzeCaught > Collection > box icon (or the companion box at an innkeeper): drag a companion onto the first place.
- Commands: none.

## How it works
- Data (SavedVariables): no change; `caught.activeIDs[1]` is the main companion, `caught.shownID` the carousel's page.
- Messages: no change.
- Modules: `AzeCaught.Main()` (games), `AzeCaught.Shown()` (care, training, names).

## Localization
Two texts through `Text`, with German. Nothing is sent.

## Limits and known issues
- An open run keeps the companion it started with.
- The guild list shows the strongest companion, not the main one.

## Changelog line
- See `CHANGELOG.md`, Unreleased.
