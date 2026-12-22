# B024 Viewing another player's professions stores their recipes as mine

- Status: verifying
- Severity: S1
- Reported: 2026-12-22
- Found in: live (viewer's version unknown; saved data read with 2.16.3)
- Fixed in: 2.16.4
- Links: [log](log.md)

## Report
- Who saw it: the user, on a guild member's record
- Build / version: live
- Where: the game's profession window, opened on another player's shared professions
- What happened (their words): "there is a functionality to look at the professions of other players when you share it - this caused the tool to report his data as his known recipes"
- Expected: only my own learned recipes are stored and sent to the guild
- How often: every time by the code path; seen on two guild members' records

## Reproduction
- Steps: open another player's profession from a chat link and keep the window open for 2 seconds.
- Offline repro: `tests/test_foreign_profession.lua` (5 of 6 tests fail before the fix)

## Root cause
`Core/Game/Api.lua` `GetOpenProfession`: the window's recipe list was read without asking whose it is, and in another
player's window `GetRecipeInfo().learned` describes that player. `Core/Data/Scanner.lua` `Refresh` then stored it in my
record, which was sent to the guild. Two effects:
- a profession I do not have is added (without a skill line id, which only comes from my own profession list);
- a profession I have gets its recipe list and rank replaced by the other player's, until I open my own window again.

## Fix
- Change: `Core/Game/Api.lua`: new `OpenWindowIsForeign` (linked, guild, guild member, NPC). `GetOpenProfession` answers
  nil for such a window and for a profession that is not in my own list. The craft button check (`OpenWindowHasRecipe`)
  and the cooldown readers skip such a window too.
- Wrong data already stored or still sent by older versions: `Core/Data/Store.lua` `SanitizeCharacter` drops professions
  without a skill line id when another profession of the record has one. It runs on received records and on load. On load
  the record's revision goes up by one, so the owner's correction also reaches members on older versions.
- Not repairable from the data: a replaced recipe list of a profession the player has (it keeps its id). The owner opens
  their own window of that profession once.
- One-time reset (user's decision): at the first login with the fix each character's own recipe lists are emptied
  (`Scanner.ResetBooksOnce`) and sent to the guild; a chat line at every login names the professions not opened since.
  Stored in `booksReset`, no schema change (additive). `PEER_DATA_EPOCH` stays: refetching would bring the same lists back.
- `/ps books clear` empties the player's own recipe lists (new revision, sent to the guild) so they can be read again;
  `/ps books send` sends them again.
- Regression test: `tests/test_foreign_profession.lua`; FAIL before, pass after
- Protocol / schema: unchanged
- CHANGELOG: "Fixed: ..." line under 2.16.4

## Verification
| Check | How | Level | Evidence | Result | Date |
|---|---|---|---|---|---|
| regression test | `luajit tests/run.lua` | OFFLINE | 762 passed, 0 failed | pass | 2026-12-22 |
| ownership functions exist | names searched in the client program | READ-ONLY | all four names found | pass | 2026-12-22 |
| another player's profession I do not have | open it from a chat link, `/psd owner` | IN-GAME | dev log 22:35:50: IsTradeSkillLinked = true plus the owner's name; "someone else's window, ignored"; stored value unchanged | pass | 2026-12-22 |
| another player's profession I have too | `/psd owner`: "someone else's window", stored values unchanged | NOT-VERIFIED | needs the user | | |
| my own window | open it, open each own window after `/psd books clear` | IN-GAME | dev log 22:54: 42, 13 and 2 recipes read again under the right skill lines | pass | 2026-12-22 |

## Open questions
- none (IsTradeSkillLinked answers true and the owner's name for a linked window on this client)

## Accepted gaps
- none yet
