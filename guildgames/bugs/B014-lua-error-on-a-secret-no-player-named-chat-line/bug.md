# B014 Lua error on a secret no-player-named chat line

- Status: verifying
- Severity: S1
- Reported: 2026-12-04
- Found in: GuildGames 1.1.0 (LibGuildSync MINOR 8; ProfessionShare 2.5.1 embeds the same code)
- Fixed in: GuildGames 1.1.1, ProfessionShare 2.5.2 (LibGuildSync MINOR 9)
- Links: [log](log.md) | [evidence](evidence/lua-error.txt)

## Report
- Who saw it: the user
- Build / version: live, GuildGames 1.1.0 with LibGuildSync MINOR 8, German client
- Where: not known; secrets are handed out in combat and instances
- What happened (their words): "there seems to be an issue with the old logic of the whisper change" plus the Lua error
  `Channel.lua:239: attempt to index local 'text' (a secret string value, while execution tainted by 'GuildGames')`
  ([evidence](evidence/lua-error.txt))
- Expected: system chat lines the library does not understand are ignored without an error
- How often: once (Count: 1)

## Reproduction
- Steps: a CHAT_MSG_SYSTEM line arrives as a secret string (combat/instance), the library's event frame calls
  `Channel.OnSystemMessage(text)`.
- Offline repro: `tests/test_channel.lua` "channel: a system line the client hands over as a secret is left alone (no error,
  not hidden)" (stubs `issecretvalue` and makes `string.match` raise on the secret, as the client does).

## Root cause
`libguildsync/LibGuildSync/Channel.lua` `Channel.NotFoundName` (line 239 in MINOR 8): the guard `type(text) ~= "string"`
lets a secret through (type() says "string"), and `text:match(...)` then indexes the secret, which the client refuses.
The same function runs in the CHAT_MSG_SYSTEM chat filter, so that path could raise as well. Code from MINOR 7 (B010 of
ProfessionShare, the hidden "no player named X" notice).

## Fix
- First fix (replaced, see log): `NotFoundName` returned nil for a secret.
- Final fix: the notice handling is removed (user: "i dont think we need that anymore"). Both addons run the library with
  `guildOnly = true` and never whisper, so there is no notice to hide. The library no longer registers the CHAT_MSG_SYSTEM
  chat filter or event frame; `Channel.FilterSystemMessage` / `Channel.OnSystemMessage` stay as no-ops because a hook an
  older copy (MINOR 7/8) added calls them through the module table. Removed: `NotFoundName`, `whisperedAt`,
  `offlineNotices`, the two timing constants. LibGuildSync MINOR 8 -> 9 in every file, so this copy wins.
- Regression test: `tests/test_channel.lua` "channel: system chat lines are left alone, also when the client hands one over
  as a secret" (string.match/find/gsub raise on the secret line); the MINOR 8 code fails it, `50 passed, 0 failed` after.
- Protocol / schema: unchanged.
- CHANGELOG: libguildsync MINOR 9; "Unreleased" lines in GuildGames and ProfessionShare.

## Verification
| Check | How | Level | Evidence | Result | Date |
|---|---|---|---|---|---|
| regression test | `luajit tests/run.lua` (libguildsync) | OFFLINE | `50 passed, 0 failed` | pass | 2026-12-04 |
| addons still pass | `luajit tests/run.lua` (guildgames, professionshare) | OFFLINE | `304 passed, 0 failed` / `547 passed, 0 failed` | pass | 2026-12-04 |
| reported symptom gone | play with the released build in an instance / combat while addon whispers fail; no Lua error | NOT-VERIFIED | needs the user after a release | | |

## Open questions
- Where was the user when it fired (instance, combat)? (needs: user; does not change the fix)

## Accepted gaps
- An addon that uses the library without `guildOnly` and whispers would show the game's notice in chat again (no such
  addon today).
