# Saved data per character

Status: final | Since version: 0.19.0 | Spec: [spec](spec.md) | Verification: [verify](verify.md)

## What it does
Every character of an account keeps its own GuildGames data: money pool, items, companions, arena fights, the Final
Trap gift, the weekly payout and both Dash games. Switching characters never moves gold or items. The rope icon,
reminder and verbose settings are shared by the account. Fixes B008 and B009.

## How to use
- Nothing to do. After the update the first character logged in takes over the data saved so far; the others start
  with 20g.

## How it works
- Data (SavedVariables, schema 4): `characters["Name-Realm"] = { caught, runner, lanes, survivorPending, dashPending }`;
  `legacy` holds the schema-3 account state until the first `Store.BindCharacter` claims it (open arena entries and
  pending stakes go to the character they name, `legacy.me` for the arena); `ui.caught = { icon, notify, verbose }`.
- Load order: `Store.Init` (ADDON_LOADED) clears `db.me`, checks account data only; lines written before the login go
  to `Store.scratch`. `Events.PLAYER_LOGIN` binds first; the name fix 3 s later calls `Store.RenameCharacter` (what the
  full name has stays, it gets every part only the early name has). `CanonicalizeStoredNames` re-keys characters too.
- `Store.Prune` and `Store.Clean` keep the records of the account's characters; `Games.StoredRecords` hides those not
  in the current guild roster (boards, week ranking, arena candidates, companion winner).
- Messages: no change (only the current character's record is ever sent, `Core/Net/Sync.lua:42`).
- Modules: `Core/Data/Store.lua` (schema, bind, rename), `AzeCaught.State/Settings`, `Wallet`, `Runner`, `LaneRunner`,
  `Survivor` (pending marks), `Games.StoredRecords`, `Core/Game/Events.lua`.

## Localization
One changed string: "This gift was already claimed on this character." (enUS, deDE).

## Limits and known issues
- A character in another guild keeps its own record on this account but it is not shown there; the guild records
  (`db.games`) are still one list for the account.
- `UI/PetView.lua` opens the pet view from its own PLAYER_LOGIN handler; it runs after the bind only because
  `Events.lua` is earlier in the TOC.
- The weekly payout and the restore code are now once per character.

## Changelog line
- See CHANGELOG.md "Unreleased" (three lines).
