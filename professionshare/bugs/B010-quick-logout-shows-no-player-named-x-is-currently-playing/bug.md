# B010 Quick logout shows no player named X is currently playing

- Status: verifying
- Severity: S3
- Reported: 2026-12-01
- Found in: 1.4.2 (reporter); unchanged up to 1.10.0
- Fixed in: 1.10.1
- Links: [log](log.md)

## Report
- Who saw it: the user, from a guild member on 1.4.2 and the user's own prod logs
- Build / version: live 1.4.2; the code path is the same in 1.10.0
- Where: any; triggered by a guild member whose character logs in and out within seconds (a bank character that only reads and sends mail)
- What happened (their words): "no player name 'playername' is currently playing"
- Expected: the addon's sync never shows a game error in the chat
- How often: every short login of such a character, once per online member with the addon and per queued whisper

## Reproduction
- Steps: character B logs in (HELLO login on GUILD) and logs out within about 10 s; the other members' queued whispers to B (HELLO reply 0-10 s, OPUSH 1-6 s, WANT pulls) are sent after B left.
- Offline repro: `libguildsync/tests/test_channel.lua` "the game's 'no player named' notice after an addon whisper is hidden from chat and logged" (FAIL before the fix)

## Hypotheses (not shown yet)
- none open

## Root cause
`libguildsync/LibGuildSync/Channel.lua` `Channel.RecipientOffline`: a whisper is dropped only when the roster shows the recipient offline AND nothing was heard from them for 120 s; a character that just sent its login HELLO was heard seconds ago, so the queued whispers to it are sent after it logged out and the server answers each with ERR_CHAT_PLAYER_NOT_FOUND_S. `SendAddonMessage` returns success and no event reports the failure.

## Fix
- Change: `Channel.lua` remembers every delivered whisper's target (`whisperedAt`); a CHAT_MSG_SYSTEM chat filter hides "no player named X" when X was whispered in the last 10 s (`Channel.FilterSystemMessage`), and one CHAT_MSG_SYSTEM handler writes a Debug line (`Channel.OnSystemMessage`), at most once per name per 5 minutes with a count of the hidden ones. Nothing is sent in reply, so a member logging in and out all the time cannot cause a loop. LibGuildSync MINOR 6 -> 7.
- Regression test: the test above plus "a member logging in and out all the time gives one log line per interval and no sends"; both FAIL before, pass after.
- Protocol / schema: unchanged
- CHANGELOG: professionshare "Fixed: ... (B010)" under Unreleased; libguildsync MINOR 7

## Verification
| Check | How | Level | Evidence | Result | Date |
|---|---|---|---|---|---|
| regression tests | `luajit tests/run.lua` in libguildsync | OFFLINE | `43 passed, 0 failed` | pass | 2026-12-01 |
| ProfessionShare suite | `luajit tests/run.lua` in professionshare | OFFLINE | `456 passed, 0 failed` | pass | 2026-12-01 |
| reported symptom gone | a second character logs in and out within 10 s while this client is online; no chat line, one DEBUG line in `/ps debug` | NOT-VERIFIED | needs the user | | |

## Open questions
- Does the German client's ERR_CHAT_PLAYER_NOT_FOUND_S contain exactly one %s (the pattern is built from the global)? (needs: game)

## Accepted gaps
- A whisper the player types by hand to the same name in the same 10 s window also loses its notice (accepted by the user: "just hide the message and put it into the internal logs").
