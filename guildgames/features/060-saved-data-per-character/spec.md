# 060 Saved data per character: spec

- Status: done
- Created: 2026-11-29
- Target version: 0.19.0
- Owner: claude
- Links: [log](log.md) | [verify](verify.md) | [doc](doc.md) | fixes [B008](../../bugs/B008-final-trap-gift-seemed-to-cost-9999-gold/bug.md)

## Goal
Every character of an account has its own GuildGames state (wallet, items, companions, gifts, runner games), so switching
characters, or playing characters in different guilds, never moves gold or items between them.

## Requirements
- R1: The balance, ledger, daily casino limit, inventory, boosts, charm, arena buffs, gifts, companions/collection/roster,
  arena state, journal and the runner states (`runner`, `lanes`) belong to the logged-in character only.
- R2: Switching to another character of the account never changes the first character's balance or items (B008 test).
- R3: Schema 3 -> 4: the existing account-wide state goes, unchanged, to the FIRST character that logs in after the
  update; every other character starts fresh (20g grant, empty inventory, gift unclaimed).
- R4: Nothing is written into a character before it is known: journal lines and repairs from the load (ADDON_LOADED,
  before PLAYER_LOGIN) land in the right character once it is bound, none are lost.
- R5: The name fix after login ("Name-" -> "Name-Realm", Events.lua:88) moves the character's state to the new key;
  it never leaves an orphan or splits one character in two.
- R6: Pruning game records of players outside the guild roster never drops the record of any character of this
  account (it holds that character's casino results, which are part of its balance).
- R7: Read-only sessions (saved data from a newer build) stay read-only; a migration never runs on them.
- R8: Each character's saved state is re-validated (SanitizePersisted) when it is bound, with that character's full
  canonical name as owner (B009); never with the early "Name-" name, never again on a rename.
- R9: The pending-stake marks (`ui.survivorPending`, `ui.dashPending`) belong to the character and are resolved when it
  is bound; another character's login never books them.
- R10: Account-wide settings stay account-wide: `caught.icon`, `notify`, `verbose`, `throwHintDone` move to `db.ui`
  in the migration; `db.ui` window/view settings are unchanged.
- R11: `Utility.Me()` is nil until a character is bound (no stale `db.me` from the last session).
- R12: Re-keying on a learned realm alias (`Store.CanonicalizeStoredNames`) re-keys `db.characters` too; two keys that
  meet are merged by one fixed rule (the one with state wins; both: the newer journal).
- R13: Own characters' records kept by R6 are not shown in boards, week ranking or arena candidates of a guild they are
  not in (roster filter).
- R14: `/gg clean` keeps the records of the account's characters (their casino results are part of their balance).

## Non-goals
- Moving gold or items between one's own characters.
- Separating the guild game records (`db.games`, boards) by guild beyond R6.
- Any change to what is sent to the guild (records stay one per character, as today).

## Design
- Data shape (schema 4):
  `db.characters["Name-Realm"] = { caught = {...}, runner = {...}, lanes = {...} }`;
  `db.legacy = { caught, runner, lanes }` holds the schema-3 account state until the first character claims it.
  `db.caught`, `db.runner`, `db.lanes` are gone after the migration.
- `Core/Data/Store.lua` (changed): migration 3 -> 4 (move to `db.legacy`); `Store.Character()` returns the bound
  character's table, or a session scratch table before binding; `Store.BindCharacter(name)` (claims legacy if the
  character has no state yet, merges scratch journal lines, runs the sanitizers); `Store.RenameCharacter(old, new)`;
  `Store.Prune` keeps every name in `db.characters`.
- Callers moved from `db.caught` / `db.runner` / `db.lanes` to `Store.Character()`:
  `Core/Minigames/AzeCaught.lua:150` (State), `:189`, `:883`; `Core/Data/Wallet.lua:44`, `:198`;
  `Core/Minigames/Runner.lua:364`; `Core/Minigames/LaneRunner.lua:763`; the sanitizers called from
  `Store.SanitizePersisted`.
- `Core/Game/Events.lua` (changed): PLAYER_LOGIN binds FIRST (before the minimap button, Events.lua:66, which reads
  `notify`); the 3 s identity fix calls `Store.RenameCharacter`; `/gg clean` keeps own records.
- Sanitizers split: account level (`Games`, `Trace`, `ui`) at ADDON_LOADED; character level (`AzeCaught`, `Wallet`,
  `Arena`, `Items`, `Runner`, `LaneRunner`) take `(characterTable, name)` at bind. `LaneRunner.lua:957` and
  `AzeCaught.lua:1974` change signature.
- Pending marks: `Survivor.lua:785,868,883,896`, `LaneRunner.lua:827,838-840,873`, `Wallet.lua:74-84`, `Model.lua:501`
  read them from `Store.Character()`.
- `Core/Base/Utility.lua:12` `Me()`: from the bound character, not the saved `db.me`.
- `UI/PetView.lua:554` own PLAYER_LOGIN handler: opened from Events after the bind.
- `Store.Character()` must work while `Store.db` is nil (file-load journal lines: `AzeCaughtOptions.lua:247`,
  `CatchItems.lua:273`).
- `withAllTables` (`Store.lua:37`) creates `characters`, no longer `caught`.
- Roster filter for views: `Games.AllRecords` callers (boards, `AzeCaught.lua:1787` WeekRanking, `Arena.lua:828`
  Candidates, Arena.Fights) skip own-character records not in the current roster.
- Message shape change: none.
- Pure logic lives in Store/Wallet/AzeCaught; WoW calls only via `Api`.

## Tasks
- [x] T1 (S): B008 test in `tests/test_wallet.lua` rewritten for two bound characters. Verify: FAIL before T3.
- [x] T2 (M): `tests/test_character_state.lua`: migration to legacy, first login claims it, second starts fresh,
  scratch lines merged, rename, read-only untouched, prune keeps own characters. Verify: FAIL before T3-T5.
- [x] T3 (M): Store: schema 4, `Character`, `BindCharacter`, `RenameCharacter`, sanitizers per character.
- [x] T4 (M): move the callers listed in Design; `Store.Prune` keeps own characters.
- [x] T5 (S): Events: bind at PLAYER_LOGIN, rename on the identity fix.
- [x] T6 (L): tests: `Harness.load(addon, savedVariables, name)` in `tests/run.lua` (Init + BindCharacter);
  17 files that set `Store.db.me`, the hand-built `caught` inits (`test_arena.lua:309,315`, `test_azecaught.lua`,
  `test_roster.lua:126,165,210,234`), pending-mark tests, `test_item_batch.lua:20`; `test_store_and_locale.lua:29`
  "newer" schema 4 -> 5; `test_load.lua:93` SCHEMA 4.
- [x] T7 (S): docs: CHANGELOG, README (gift, weekly payout and restore code now per character), doc.md, B008/B009 links.
- [ ] T8: in game: log in on char A (gets the old state), switch to char B (fresh 20g), back to A (unchanged).
- [x] T9 (M): pending marks per character (R9), settings to `db.ui` (R10), `Me()` (R11), alias re-key (R12).
- [x] T10 (M): roster filter for views (R13), `/gg clean` keeps own records (R14).

## Review Focus (failure modes a happy-path test would miss)
1. RF1: a journal line or a repair written at ADDON_LOADED, before the name is known -> lands in the bound character,
   never in the previous session's character (`db.me` is stale at that point). Pinned by: T2.
2. RF2: early login gives "Name-" (empty realm), fixed 3 s later -> one character, state moved, no fresh duplicate
   that claims the legacy state. Pinned by: T2.
3. RF3: logging into a character of another guild -> the other characters' game records (casino nets) survive the
   prune. Pinned by: T2.
4. RF4: newer-build saved data (read-only) -> no migration, no bind writes, file untouched. Pinned by: T2.
5. RF5: a corrupt `db.characters` entry (not a table, bad key) -> dropped or repaired at bind, never a Lua error. Pinned by: T2.
6. RF6: legacy state holding open arena entries of the old `db.me` claimed by another character -> the entries are not
   wiped by the owner check; they are refunded to the claiming wallet (one line per refund) or kept. Pinned by: T2 (B009).
7. RF7: a failed 3 -> 4 migration -> must not wipe `games` (`Store.lua:72` does today; it would lose every casino
   net) and must not lose `db.caught`. Pinned by: T2.

## Cross-cutting checklist (answer every line; "n/a: reason" is fine)
- [x] Protocol: unchanged: nothing sent changes (records stay per character).
- [x] Stored data: `Store.SCHEMA` 3 -> 4, migration moves account state to `db.legacy`, claimed by the first bound character.
- [x] Trust model: SavedVariables stay untrusted: every character entry is re-validated at bind (R8, RF5).
- [x] Localization: no new stored text; any new chat line through `Text[...]` with deDE.
- [x] Load order: no new file.
- [x] Packaging: no new file; `features/`, `bugs/` stay excluded.
- [x] Tests: T1, T2 (tests/test_character_state.lua), T6.
- [x] Docs: T7.

## Decisions (user answers and design choices, newest last)
- 2026-11-29: split fully per character, since an account can have characters in several guilds (user).
- 2026-11-29: existing account data goes to the first character that logs in after the update; others start fresh (user).
- 2026-11-29: the Final Trap gift follows the data: once per character (consequence of the split; flagged to the user).

- 2026-11-29: plan re-scanned by a subagent; added R8-R14, T9, T10, RF6, RF7; T6 grown to L (17 test files).
- 2026-11-29: weekly payout (`paidWeek`) and restore code (`restoredAt`) become once per character with the split.

- 2026-11-29: user said "go ahead implement it" without answering the two open questions; defaults taken: weekly
  payout per character; legacy arena entries and pending stakes go to the character they name (kept, not refunded).
- 2026-11-29: `throwHintDone` stays per character (a hint per character); only icon, notify, verbose are account-wide.
- 2026-11-29: rename merges field by field (what the full name has stays) instead of "the one with state wins": the
  early name can claim legacy while the full name already holds its arena fights (found by the T2 test).

## Open questions
- none
