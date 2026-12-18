# Change log window

Status: done | Since version: 1.15.0 | Spec: [spec](spec.md) | Verification: [verify](verify.md)

## What it does
A gold "?" in the bottom row of the GuildGames window opens the change log: every version from 0.1.0 to today, newest
first, each with its date and a few short lines on what changed for players.

## How to use
- UI: click "?" (left of the resize grip). Click again, press Escape or the x to close.

## How it works
- Data: static, `Core/Data/ChangeLog.lua` (`ChangeLog.ENTRIES`, `ChangeLog.Rows`); nothing saved, nothing sent.
- Modules: `UI/ChangeLogWindow.lua` (window), `UI/Window.lua` (`UI.Layout` bottom row rect `changelog`, the button).
- Release: every release adds its entry at the top (`.claude/skills/release/SKILL.md` step 3);
  tests/test_change_log.lua fails without it.

## Localization
The window title is translated ("Änderungsprotokoll"); the history lines are English on every client.

## Limits and known issues
- No "what's new" notice after an update.

## Changelog line
- Change log window: a "?" button in the bottom row lists every version's changes in game.
- Player line: "New: the ? button in the bottom row shows this change log."
