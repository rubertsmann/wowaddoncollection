# Guild-only sync and sync status button

Status: built, verifying (unreleased) | Since version: 2.0.0 | Spec: [spec](spec.md) | Verification: [verify](verify.md)

## What it does
ProfessionShare syncs only over the guild channel (protocol 3.0): nothing is whispered and addon whispers are rejected.
Answers, order pushes and recipe details go out once for everyone instead of once per member. A round light next to the
window title shows the sync state and, on hover, what is still left. 2.0 is a hard cut: it does not sync with 1.x.

## How to use
- UI: the light right of the window title. Green in sync, yellow syncing, red stuck, grey off (not in a guild).
  Hover: what is left (refreshed every second). Click: network trace (Debug tab). Shift-click: `/ps comm` in the chat.
- Minimap tooltip: one line "Sync: in sync" / "Sync: 12 left" / "Sync: stuck".
- Settings page, section Sync: "Show the sync status button" (on by default; `ui.hideSyncButton`).
- Dev build (`/psd`, Triggers): "Sync button: fake given-up pull" and "fake send backlog" (toggles; nothing is sent).

## How it works
- Data (SavedVariables): `ui.hideSyncButton` (true when hidden). Schema 9 unchanged.
- Messages: protocol 3.0, `docs/protocol.md` section 21 (GUILD only, SNAP without catalog, WANTCAT/CATALOG, OPUSH
  suppression, HELLO.odigFrom, DROPA.to, coalesced login replies).
- Modules: `libguildsync/LibGuildSync/Sync.lua` (guild-only mode, login replies, `Sync:Status`), `Channel.lua`
  (`guildOnly`, `Channel.Status`), `Guard.lua` (WHISPER rejected); `Core/Net/Sync.lua` (catalog on request, push
  suppression, DROPA `to`, digest range, orders `differs`), `Core/Data/Orders.lua` (Digest range, Missing),
  `Core/View/SyncStatus.lua` (pure: state rules and tooltip lines), `UI/SyncStatusButton.lua` (the button),
  `UI/Window.lua` (placement, minimap line), `UI/Alerts.lua` (setting), `UI/DevProbe.lua` (fake states).
- State rules: stuck = a given-up pull, a send failure in the last 5 min, or a message waiting over 120 s; syncing =
  anything waiting, in progress or scheduled, or a member whose last HELLO shows data I lack; else in sync.

## Localization
Tooltip, title, setting and summary strings through `Text[]` with deDE. Only counts and durations are shown, no member
names (those stay in `/ps comm`). On the wire: ids, counts, versions and the looter's name in DROPA.

## Limits and known issues
- Hard cut: members on 1.x and 2.x do not see each other until everyone updates (the announcement release, T2, is
  deferred by the user).
- Recipes only offline members know show their id until one of them logs in (catalog on request).
- Every client reads every GUILD message: in the 20-member login simulation 4320 chunks are read in all (620 on 2.11),
  for 216 sent instead of 601. Reads are cheap; with 100+ members online a cap on login replies may be needed.
- A member "differs" only when it has something I lack; what it lacks from me shows as scheduled pushes.
- Not checked in game yet (verify.md).

## Changelog line
- Guild-only sync (protocol 3.0, hard cut) with far fewer messages, and a sync status button next to the window title.
