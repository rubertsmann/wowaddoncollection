# Rename to AzeCaught, Companion Surfer and Companion Survivor

Status: verifying | Since version: 1.23.0| Spec: [spec](spec.md) | Verification: [verify](verify.md)

## What it does
GuildGames is now AzeCaught, your progress stays, `/gg` still works. Survivor is called Companion Survivor and Survivor
Dash is called Companion Surfer, in English and German.

## How to use
- Commands: `/gg` as before; `/azecaught` replaces `/guildgames` (dev: `/ggd`, `/azecaughtdev`).
- Wallet history: hover a line to read all of it.

## How it works
- Data (SavedVariables): no change; folder `GuildGames`, `GuildGamesDB`.
- Messages: no change.
- Modules: `Addon.Setup` in LibGuildSync takes `title` (what players read) apart from `name` (the identity). The dev build
  and the CurseForge file name take the title from the TOC. `tests/test_names.lua` fails when an old name comes back.

## Localization
The new names are the same in German. Old change log entries keep the names of their version.

## Limits and known issues
- The AddOns folder and the zip are still called GuildGames: a new folder would start with empty saved data.
- Guild members on an older version still see the old names on their side.

## Changelog line
- GuildGames is now AzeCaught, Survivor is Companion Survivor, Survivor Dash is Companion Surfer. Your progress stays, `/gg` still works.
