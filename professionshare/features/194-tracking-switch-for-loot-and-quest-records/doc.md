# Tracking switch for loot and quest records

Status: verifying | Since version: next release | Spec: [spec](spec.md) | Verification: [verify](verify.md)

## What it does
One option decides whether the addon tracks where you loot rare items, which quest line items you hold and what quest
screens show. It is off by default.

## How to use
- UI: Options > Loot and quest tracking > "Track loot places and quest items".
- Commands: `/ps lootp` and `/ps qitems` print whether tracking is on. `/ps qitems scan` updates the record only while it is on.

## How it works
- Data (SavedVariables): `db.ui.tracking = true`, absent = off. Existing `lootp`, `qitems`, `qseen` records stay.
- Messages: no change. Off: HELLO carries no `lrev`/`qrev`, no WANTL/WANTQ goes out, received LOOTP/QITEMS are not stored.
- Modules: see the design in [spec](spec.md).
- After switching on, the records of guild members arrive with their next HELLO (at most 15 minutes while they are online).

## Localization
Five new texts, English and German. Nothing new is sent.

## Limits and known issues
- Kept records stay visible in the Drops table, More info and the quest line window, and grow old while the option is off.
- Guild members who already received your records keep them.
- The known problems of the tracking itself remain while it is on (spec, Non-goals).

## Changelog line
- Loot and quest tracking is now an option, off by default.
- Player line (ProfessionShare in-game change log, English, <= 90 characters, no `|` codes): Loot and quest tracking is now optional and off by default (Options).
