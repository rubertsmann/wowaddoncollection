# Whisper cleanup run

Status: built, in-game check open | Since version: unreleased (ships with the next release of each addon) | Spec: [spec](spec.md) | Verification: [verify](verify.md)

## What it does
Nothing new for players. After the guild-only cuts (ProfessionShare 2.0.0, GuildGames 1.0.0) this pass removes what was
left of the addon-side whisper sync, so code, tests and docs say the same thing: sync uses the guild channel only.

## How to use
- Nothing to do. The player's own chat whispers (Whisper buttons, click a name) work as before.

## How it works
- Data (SavedVariables): no change.
- Messages: no change (protocol 3.0 / 2.0).
- Modules:
  - `Core/Debug/Trace.lua` (both): the WANT/WANTG trace summary no longer prints `via=`.
  - `Core/Game/MailSender.lua`, `UI/Window.lua`: `Utility.ShortName` (the library's alias of `WhisperTarget`) for mail
    recipients and chat whispers.
  - Tests: the fake buses deliver GUILD only; `test_hardening` pins the guild-only gate; `test_whisper_target.lua` is
    `test_short_name.lua`; `test_no_sync_whispers.lua` (both) also scans comments and locale strings.
  - LibGuildSync keeps its whisper code for addons without `guildOnly`.

## Localization
No string changed: every "whisper" string is a player chat whisper.

## Limits and known issues
- The comment/locale scan checks a fixed phrase list; a new wording can slip past it.

## Changelog line
- Whisper cleanup (no behaviour change): trace without `via=`, `Utility.ShortName` for mail and chat names, GUILD-only
  test buses, source test covers comments and locale strings, whisper paths in the docs marked as history.
