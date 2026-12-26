# Changelog

## MINOR 13 (unreleased)
- Channel option `open`: a channel for players outside the guild. No guild, roster, HELLO or records needed; it starts
  only after `channel.Enable()` and `channel.Stop()` ends it for good (the minute tick does not start it again). The
  addon's `accept(sender, chatChannel)` runs before a chunk is parsed, `admit(sender)` before a message is decoded;
  incomplete messages are bounded per sender (3), in total (30) and in length (24 chunks). Sends on CHANNEL ask
  `channelNumber()` each time; a chat channel throttle is retried 3 times; `onSendFailed` reports the rest. The gate of
  guild channels is unchanged.
- `Addon.Setup` option `title`: the name players see (title and long slash command) when it differs from `name`. Saved
  data, prefix, frames and the slash key still come from `name`.
- `Utility.ExactName`: the canonical name without completing a bare first name from the roster (for strangers).

## MINOR 12 (shipped, GuildGames 1.16.0)
- Lockdown wait: the client refuses addon messages in combat in a dungeon or raid (AddOnMessageLockdown). The send
  queue now waits instead: nothing is handed to the client while `Channel.InInstanceCombat()` (IsInInstance "party" /
  "raid" and InCombatLockdown; a secret or failed answer counts as no), and a refusal it did not predict is kept and
  tried again after `Channel.LOCKDOWN_RETRY_SECONDS` (15). The wait is shared by every channel (`Channel.Waiting`),
  logged once at its start and end (DEBUG), and shown as `waiting` in `Channel.Status`. A lockdown refusal is no
  longer an ERROR, counts no send failure and schedules no extra HELLO (B022 of ProfessionShare). Other refusals are
  unchanged.
- The queue lives in memory (a /reload empties it; the login HELLO rebuilds the stored state for the guild).
- A newer HELLO replaces one still waiting (it carries every change) and keeps a login HELLO's `login` flag.
- Channel option `maximumWaitSeconds` (type -> seconds): a message nobody started sending that waited longer is
  dropped (`Channel.DropStale`, DEBUG line, trace "dropped"); every other type has `Channel.MAXIMUM_WAIT_SECONDS`
  (1800). Replaces `holdOnLockdown` (ignored now) and `LOCKDOWN_HOLD_SECONDS`. ProfessionShare: DROP / DROPA 900;
  GuildGames: DUEL 300. Tests: `tests/test_channel.lua` (5 new, the 2 hold tests replaced).

## MINOR 11 (unreleased, GuildGames 1.14.0)
- Channel option `holdOnLockdown` (message types, off by default): a chunk of such a message that the client refuses
  with AddOnMessageLockdown (combat in an instance) stays first in the queue and is tried again, for at most
  `Channel.LOCKDOWN_HOLD_SECONDS` (300) after it was queued; then it fails as before. Other types are unchanged.
  GuildGames holds DUEL messages. Test: `tests/test_channel.lua`.

## MINOR 10 (2026-12-05, ProfessionShare 2.5.3, GuildGames 1.2.1)
- A HELLO the client refuses (e.g. AddOnMessageLockdown) schedules the next one for the end of the HELLO interval
  (`channel.helloDueAt`, sent by `SendDueHello`) instead of being lost until the next change; other refused messages
  are unchanged (B015 of GuildGames: a member's new revision and build stayed unknown after a blocked HELLO). Test:
  `tests/test_channel.lua`.

## MINOR 9 (2026-12-04, ProfessionShare 2.5.2, GuildGames 1.1.1)
- Removed the "no player named X is currently playing" handling of MINOR 7 (hide the notice after an addon whisper, log
  it instead): both addons sync on GUILD only and never whisper. It read every system chat line, and a line the client
  hands over as a secret (combat, instances) raised "attempt to index local 'text' (a secret string value)" (B014 of
  GuildGames). The library no longer hooks CHAT_MSG_SYSTEM; `Channel.FilterSystemMessage` / `Channel.OnSystemMessage`
  stay as no-ops for the hooks an older copy added. Gone: `Channel.NotFoundName`, `channel.whisperedAt`,
  `offlineNotices`, `WHISPER_ERROR_SECONDS`, `OFFLINE_NOTICE_LOG_SECONDS`. Test: `tests/test_channel.lua`.

## MINOR 8 (2026-12-03, ProfessionShare 2.0.0, GuildGames 1.0.0)
- Option `guildOnly` (Channel option and Sync environment field, off by default): every request, retry, answer and
  login reply goes on GUILD; requests carry only the canonical name (no `via`, no asked-name copies, no realm
  learning); the gate (`Guard.Accept(channel, sender, roster, guildOnly)`) rejects every WHISPER (trace "whisper: not
  used in guild-only sync"); the channel drops sends for other chat channels. Login replies in this mode: my HELLO on
  GUILD after 0-10 s, skipped when a HELLO of mine already went out after the login, deferred to the end of the 30 s
  interval otherwise. Addons without the option are unchanged (GuildGames uses it since 1.0.0).
- Pending sends can be `cancelled` (dropped at their due time) - used by an addon to drop a send someone else made.
- Status for a display: `Channel.Status(channel, now)` / `channel.Status()` (queue, answers, estimate, oldest queued,
  in-flight transfers, last HELLO/heard, failures with time, rejected, peers on another major) and `Sync:Status(now)`
  (pulls per kind: pending, given up, oldest; scheduled sends by type; peers heard in 15 min and how many differ, with a
  `differs` HELLO hook). Chunks carry `queuedAt`; the channel keeps `lastSendFailureAt`; the engine keeps the last HELLO
  revisions per peer (bounded) and `lastHelloAt`.

## MINOR 7 (2026-12-01, ProfessionShare 1.10.1)
- The game's "no player named X is currently playing" line is hidden when it answers an addon whisper this client sent
  to X in the last 10 s (a member who logged out right after logging in, e.g. a bank character). It goes to the debug
  log instead (`communication.send`), at most once per recipient every 5 minutes with the number hidden since; nothing
  is sent in reply. The notice for a whisper the player typed to anyone else stays visible. New:
  `Channel.NotFoundName`, `Channel.FilterSystemMessage` (chat filter), `Channel.OnSystemMessage`, `channel.whisperedAt`.

## MINOR 6 (2026-11-23)
- `Widgets.CreateMinimapButton` also adds the button to the addon compartment (the numbered button at the top right
  of the minimap) through LibDBIcon's `AddButtonToCompartment`, on clients that have one. LibDBIcon keeps
  `settings.showInCompartment`, so the entry stays after a reload. With a button collector such as Leatrix Plus that
  hides or gathers minimap buttons, the window can still be opened from there. Tests: `tests/test_widgets.lua`.

## MINOR 5 (2026-11-23)
- Channel option `replaceableTypes`: a newer message of such a type (record answers) to the same recipient on the same
  channel replaces one still waiting with no chunk sent (trace `replaced`). A live session had 434 chunks waiting, the
  oldest 12 minutes, 53 of them outdated answers.
- Whispers to a member the guild roster shows offline (and not heard from in 120 s) are dropped from the queue instead
  of sent (trace `dropped`, "recipient offline (guild roster)"); the game answered those with "no player named ... is
  online". `Guild.GetGuildRoster` records the online flag, `Guild.IsOnline(name)` reads it; a channel's guild access may
  offer `IsOnline` (optional).
- `Channel.SendChunk` split out of `SendQueued`; new `Channel.RemoveWaiting`, `Channel.RecipientOffline`,
  `Channel.DropWhispersTo`; `channel.lastHeardAt`.

## MINOR 4 (2026-11-23)
- `Widgets.CreateMinimapButton` is rebuilt on the standard libraries: a LibDataBroker-1.1 `launcher` object registered
  with LibDBIcon-1.0, so button collectors (Leatrix Plus "Combine addon buttons", Minimap Button Bag, ElvUI, ...) and data
  displays (Titan Panel, ChocolateBar) find it. They only pick up LibDBIcon buttons, so the hand-made button was missing.
  New options: `name`, `label`, `icon`, `settings` (LibDBIcon's saved table: minimapPos, hide, lock), `defaultPosition`, `onClick`,
  `onTooltip`. LibDBIcon owns placement and dragging (left-drag now). The counter badge is kept; the icon changes
  through `button.dataObject.icon`. Returns nil when the libraries are not loaded. `Widgets.MinimapButtonOffset` and its
  constants are removed. **Breaking:** the embedding addon must load CallbackHandler-1.0, LibDataBroker-1.1 and
  LibDBIcon-1.0 before this library; the old saved angle is not carried over.

## MINOR 3 (2026-11-21)
- Every HELLO carries `ver` = "<addon version>/<MINOR>" (Channel); receivers keep it per member for the session
  (`Channel.PeerVersions`), note it in the HELLO trace line and `/<cmd> comm` prints both. Optional field, no protocol change.
- `Utility.CanonicalName`: on a client that reports no realm at all (WoW Forever), "Name-AnyRealm" now folds to the
  realm-free "Name". Before, a request from a member whose client still reports realms ("Dorn Vask-SomeRealm") was
  ignored as "name mismatch", so that member never received the record. MINOR bump so this copy replaces an older
  MINOR 2 copy embedded by another addon, whatever the load order.
- `Widgets.CreateMinimapButton`: the button sat at a fixed 80 px from the centre, INSIDE the larger Forever minimap. It
  now sits half the minimap's size + 5 px out (`Widgets.MinimapButtonOffset`, LibDBIcon's rule incl. square minimap
  shapes), so it lines up with other addons' buttons (Spoken), and follows the minimap when it is resized.

## MINOR 2 (2026-11-20)
- New module `Addon` (GuildGames feature 019): `Addon.Setup(addon, addonName, { name, prefix, command, fallbackVersion,
  color })` sets an addon's identity (build flag, version, title, prefix, SavedVariables, frame names, slash commands,
  Print), warns about a TOC that saves another global, and registers the slash dispatcher; `Addon.AddDiagnosticCommands`
  adds `comm`, `hello`, `debug`, `trace`. Both addons used to carry a copy. Additive: a MINOR 1 copy loaded first is
  upgraded in place and gains the module.

## MINOR 1 (2026-11-18)
- First version, extracted from TalentShare 0.6.0 (feature 015): Utility, Log, Trace, Codec, Guard, Locale, Events,
  Sync (generic record-pull engine), Guild, Channel (shared send bucket across addons), Widgets (incl. the minimap
  button both addons use).
