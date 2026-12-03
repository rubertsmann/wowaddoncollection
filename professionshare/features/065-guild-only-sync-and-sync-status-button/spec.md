# 065 Guild-only sync and sync status button: spec

- Status: verifying
- Created: 2026-12-01
- Target version: 2.0.0 (protocol 3.0, LibGuildSync MINOR 8): a hard cut, announced in a release before it
- Owner: claude
- Links: [log](log.md) | [verify](verify.md) | [doc](doc.md)

## Goal
Every sync message goes on GUILD and the whisper layer is removed completely, in one release with a protocol major
bump (a hard cut, no grace period), and every player can hover a small status button to see how far the sync has got
and what is still left.

## Why
The whisper path has caused every sync failure so far: realm spellings in the whisper target (0.4.0 diagnosis),
offline recipients ("no player named X", B010), and silent loss (a failed whisper is not reported to the sender;
pulls wait 45 s before the GUILD retry). GUILD is server-enforced to the guild, needs no target name and already
works as the fallback path (`via = "GUILD"`, protocol 2.2).

## Measured on live data (2026-12-01, one client's save file, 1.10.0)
Each stored record encoded with the addon's own encoder, counted in 225-byte messages; the sender budget is 0.9 messages
per second per player (shared with GuildGames). 17 character records, 619 catalog entries, 7 orders, 10 members seen in 11.8 h.

| Message | median / largest |
|---|---|
| SNAP with catalog | 14 / 29 |
| SNAP without catalog | 3 / 4 |
| OFFERS, ACCESS, REP, CDS | 1 / 2 |
| HELLO with digests (7 / 100 orders) | 2 / 4 |

| Situation (up to 9 others online) | Whispers | GUILD | GUILD + catalog on request |
|---|---|---|---|
| largest record changes | 261 msgs, 4.8 min | 29, 32 s | 4, 4 s |
| crafting, a new version every 30 s (budget 27) | 870 % of the budget | 97 % | 11 % |

The catalog (recipe name, icon, product, skill, reagents per recipe id) is about 85 % of every SNAP and the same for
everyone. The whisper model multiplies each record change by the number of members behind; that produced the
434-message backlog of feature 023. Interactive version with sliders: the "Guild-only sync explained" page (log.md).

Correction to an earlier claim: whispers and guild messages cost the same in OUR pacer, not on the server. The Warcraft
Wiki says whispers outside instances are exempt from the per-prefix allowance (review/sharing-architecture.md A7). The
addon never used that room, and it fixes neither the failures nor the per-member cost: rejected as an alternative.

## Today's whispers (what is replaced)
| Id | Message | Sent from | Replacement |
|---|---|---|---|
| A | record answers SNAP, OFFERS, ACCESS, REP, CDS, FEEDBACK | `libguildsync/LibGuildSync/Sync.lua` `_answer` | always on GUILD, deduplicated per revision for 60 s |
| D | DROPA | `professionshare/Core/Net/Sync.lua` `AnswerDrop` | GUILD with `to = <looter>`; others ignore it |
| H | HELLO reply to a login | `libguildsync/LibGuildSync/Sync.lua` `_onHello` | coalesced GUILD HELLO (skipped when mine went out recently) |
| O | OPUSH | `professionshare/Core/Net/Sync.lua` orders HELLO hook | GUILD with suppression (orders someone else already pushed are dropped from my batch) |
| W | WANT, WANTO, WANTA, WANTR, WANTC, WANTF | `libguildsync/LibGuildSync/Sync.lua` `_pull` | every try on GUILD; `via` is no longer needed |

## Sends and reads
Sends are the limit (0.9 per second per player); a read costs a receiving client next to nothing (no receive throttle is
known; a 225-byte message decodes in well under a millisecond). Apart from feedback, no view needs player-to-player
privacy: every other message is guild information anyway.
| Message | Sends today -> 2.0 | Reads per other member today -> 2.0 |
|---|---|---|
| a record changes | one copy per member behind -> **one copy** | its own copy -> one copy |
| missing orders after a login | every holder -> **the first; the rest skip** | none -> one push |
| replies to a login | one per member online -> **fewer** (skipped within 30 s) | none -> one per reply |
| recipe drop answers (DROPA) | one per member who can use it -> the same | none -> one per answer |
| record requests | one per member behind -> the same | none -> one per request |

Recipe drop example (k others online, m can use it): sends 1 + m before and after; the looter reads m answers before and
after; every other member reads 1 message today and 1 + m in 2.0. The two-member drop flow was never checked in game
(feature 027 verify.md); today's DROPA whispers have the same failure paths as every whisper. No recipe-drop bug is on
record. Interactive version: the "Fewer sends, more reads" section of the explainer page.

## Costs and risks (the losses of this migration)
| Cost | Who | Size |
|---|---|---|
| Hard cut | everyone until updated | members on 1.x neither see nor send anything new; recipe drop alerts across versions are lost; actions in the split can clash (double crafting, a second mail, double dibs) |
| Privacy of feedback | the members who write feedback | on GUILD every client receives the text; ProfessionShare drops it, but any addon that prints addon messages could read it (see Feedback below) |
| Catalog on request | fresh installs, rare recipes | extra request rounds before names show; recipes only offline members know show as ids |
| Whisper headroom given up | senders | whispers outside instances are exempt from the per-prefix allowance (wiki); never used, now dropped |
| No members outside the guild | future features | a bank character in a separate bank guild or a partner guild cannot sync on GUILD (the gate blocks it today too) |
| New code | releases | protocol major, WANTCAT/CATALOG, digest range, suppression rules, status button, GuildGames: new code brings new bugs (B007-B010 were exactly such changes) |
| Suppression can hide a send | data freshness | a wrong "already sent by someone else" leaves a gap until the next 15-minute HELLO |
| Harder tracing | debugging | a broadcast answer does not say whom it was for |
| Model, not measurement | the numbers above | fitted to one save file and computed from the budget; the real gain may be smaller |

Scaling note (not a loss at today's size): every client reads every login reply, N per login (linear per client; only the
guild-wide total is N x N). It matters only with 100+ members online during a login wave; the fix then is a cap on who
replies (about 5 random members; everyone else is caught by the 15-minute HELLO). Not built now.

Alternative to decide (user): ship catalog on request (R19-R22) first, with whispers kept. It alone cuts the largest
record change from 261 to 36 messages (9 x 4) without a hard cut, but the whisper failures stay.

## Feedback and status reports (only the developer sees the values)
- Today: the reader is decided on each client by `Model.IsBuildViewer` (a hash of the first name in the code) or any dev
  build (`Feedback.IsReader`, `Core/Data/Feedback.lua:52`). Only a reader pulls FEEDBACK (WANTF whisper, answer whisper);
  pull retries are answered on GUILD, where other clients receive the text and do not store it.
- Build versions (`HELLO.ver`) and window spell reports (`HELLO.wsp`) already travel on GUILD; every client keeps the
  versions and `/ps comm` prints them for anyone. They are guild information and stay as they are (the status button
  needs them).
- Finding, independent of this feature: every dev build counts as a reader, and the repo is public, so any member who
  builds a dev version pulls everyone's feedback. To be opened as a bug.
- Options for feedback under guild-only: (A) tagged in-game mail to the developer's character, read into the feedback
  view like order pickups; private by the server, works offline, waits for the next mailbox visit, 30 copper, about 500
  characters per mail (recommended); (B) GUILD with a note that the guild's addon traffic can read it; (C) one whisper
  exception (against R8); (D) encryption (not recommended in WoW Lua).

## Requirements
Sync on GUILD only:
- R1: The client sends nothing on WHISPER, for every message type in the table above, and rejects every inbound
  WHISPER in the gate (`Guard.Accept`, trace "whisper: not used in guild-only sync").
- R2 (W): every record request goes on GUILD; retry timing (45/90/180 s) and give-up are unchanged.
- R3 (A): every record answer goes on GUILD, deduplicated per kind and revision for `GUILD_DEDUPLICATION_SECONDS` (60 s).
- R4 (D): DROPA goes on GUILD and carries `to` (the looter's canonical name, required). A receiver that is not `to`
  ignores it (trace "not for me").
- R5 (O): missing orders are pushed on GUILD after the random 1-6 s delay. Before sending, every order in the batch that
  arrived meanwhile (ORDER or OPUSH from anyone) in the same or a newer version is removed; an empty batch is not sent.
- R6 (H): a login HELLO is answered with my HELLO on GUILD after a random 0-10 s delay, skipped when a HELLO of mine went
  out after the login was heard; while my last HELLO is under `HELLO_INTERVAL_SECONDS` (30 s) old the reply waits for
  the end of the interval. The login reply budget (20 per minute) stays.
- R7: Traffic is no worse than today, measured offline: a simulated guild of 20 online members, one logs in with nothing
  stored. Total chunks sent by all clients until everyone is in sync <= today's baseline (T1); the chunks every client
  receives are reported next to it. A worse result stops the work and goes back to the user.
- R8: ProfessionShare's own code contains no sync-whisper logic: no `"WHISPER"` send, no whisper handling, no whisper
  rows in the diagnostics, no WHISPER entries faked by the dev tools; the addon sets `guildOnly` and never reaches the
  library's whisper paths. The whisper logic itself stays in LibGuildSync (`_pull`/`_answer` whisper branches,
  `RecipientOffline`, `DropWhispersTo`, the offline-notice filter, `RecordUnderAskedName`, `AskNames`, `peerRealm`)
  for addons that do not set `guildOnly`. Pinned by a source test over the addon's files (not `Libs/`).
  Not sync and therefore kept: the player's own chat whispers (the Whisper buttons of the recipe and order views,
  `UI/Window.lua`) and the recipient name of mails (`MailSender`).
- R9: Protocol major 2 -> 3. Peers on 2.x and 3.x never exchange data (existing rule): a 3.0 client shows the existing
  one-time "older version cannot sync" notice, a 2.x client its "newer version, update" notice.
- R10: The library keeps the whisper paths behind a channel option (`guildOnly`, off by default); GuildGames switches in
  its own feature (guildgames 066).

Catalog on request:
- R19: SNAP carries the character record only (no catalog entries). Pinned: the largest live record is <= 5 messages.
- R20: After storing a record, a client asks for the recipe ids it has no catalog entry for: `WANTCAT {ids}` on GUILD,
  at most 100 ids per message, after a random 1-5 s delay; ids someone else asked for meanwhile are left out.
- R21: Any member whose own record knows a requested recipe may answer `CATALOG {entries}` on GUILD after a random
  1-5 s delay; entries someone else already sent meanwhile are left out. A receiver stores an entry only from a sender
  whose record (as the receiver holds it) knows that recipe (today's rule, applied per entry), sanitized by allow-list.
  A valid entry from a sender whose record the receiver does not hold yet (or that does not know it yet) waits for that
  sender's next record (bounded: 40 senders x 200 entries).
- R22: An entry nobody answers is asked again with the next record of a member who knows it, at most once per
  10 minutes per id; the recipe table shows the recipe id until the entry arrives (as today for unknown entries).

Order digest range:
- R23: HELLO's order digests state the creation time of the oldest order they cover (`odigFrom`); `Orders:Missing` only
  offers orders inside that range. Pinned: two clients holding the same 150 orders exchange no OPUSH.

Honest status and stale reports:
- R24: "In sync" on the button also requires that the last HELLO of every member seen in the last 15 minutes shows
  nothing I lack (record revisions, orders in its digest); otherwise the tooltip says "N members differ from me". What
  the member lacks from me shows as scheduled pushes.
- R25: Offline test: clients that announce wrong revisions (too old, too new within the horizon, cut-off digests) still
  end with identical data, and the traffic stays below the R7 limit.

Announcement (before the cut):
- R11: The release before 2.0.0 (a 1.10.x / 1.11.0 release) says in its player notes and once per session in chat:
  "From version 2.0 on (planned <date>) ProfessionShare syncs only with 2.0 or newer: everyone in the guild needs to
  update then." The date is set by the user.
- R12: The 2.0.0 player notes say the cut plainly: members on older versions no longer see your data and you no longer
  see theirs until they update.

Sync status button:
- R13: A small round button (16 px) at the top of the main window, next to the title, coloured by state:
  green = in sync, yellow = syncing, red = stuck, grey = not syncing (not in a guild / sync off).
- R14: Hovering shows a tooltip with "how much is left", each line only when not zero:
  - Sending: N messages waiting (about X s at the current rate), of which N are answers.
  - Receiving: N transfers in progress (parts received / total).
  - Waiting for records: N (by kind: characters, offers, access, reputation, cooldowns), oldest for X s;
    N given up (their next HELLO retries).
  - Orders: N pushes scheduled.
  - Members seen with the addon this session: N; on an older version (cannot sync): N (names only in `/ps comm`).
  - Last HELLO sent X s ago; last message received X s ago.
  - Send failures / rejected messages this session (when not zero).
- R15: State rules: stuck = any given-up pull, or a send failure in the last 5 min, or messages waiting for over
  120 s; syncing = anything waiting, in progress or scheduled; else in sync.
- R16: Clicking opens the existing network trace (`/ps debug` view); shift-click prints `/ps comm`. The button is
  shown for every player (not only the dev build) and can be hidden in the settings page (Sync section).
- R17: The tooltip refreshes every second while it is shown; nothing is computed while it is hidden.
- R18: The minimap button's tooltip gets one summary line ("Sync: in sync" / "Sync: 12 left").

## Non-goals
- No grace period and no mixed-version sync between 2.x and 3.x (user: hard cut).
- No custom chat channel (decided against: readable by anyone who guesses the name; see Decisions).
- No change to message pacing (0.9 chunks/s, burst 5) or to the record shapes.
- GuildGames does not switch in this feature (it keeps the whisper paths through the library option).
- No batching of several pulls into one request message (possible follow-up if R7 shows request overhead).

## Design
- `libguildsync/LibGuildSync/Sync.lua` (changed): environment option `guildOnly`; with it, `_pull` and `_answer` use
  GUILD only, `_onHello` answers a login through an environment callback `requestHelloSoon` (Channel), no asked-name
  copies; `Sync:Status()` returns pull counts per kind (pending, attempts, oldest, gave up) and pending sends.
- `libguildsync/LibGuildSync/Channel.lua` (changed): passes `guildOnly`; with it, no whisper bookkeeping
  (`whisperedAt`, offline drop, offline-notice filter); `Channel.Status(channel)` (pure): queue length, answers in the
  queue, estimated seconds (`#queue / REFILL_PER_SECOND`), oldest queued age, in-flight transfers, last HELLO, last
  heard, send failures with time, rejected, peers on another major.
- `libguildsync/LibGuildSync/Guard.lua` (changed): `guildOnly` gate (GUILD only).
- `professionshare/Core/Init.lua` (changed): `PROTOCOL_MAJOR = 3`, `PROTOCOL_MINOR = 0`.
- `professionshare/Core/Net/Sync.lua` (changed): DROPA with required `to`, receiver check; OPUSH on GUILD with
  `Sync.SuppressPushed(pending, order)` (pure) called from the ORDER/OPUSH handlers.
- `professionshare/Core/Net/Communication.lua` (changed): `guildOnly = true`; exposes `Communication.Status()`.
- `professionshare/Core/View/SyncStatus.lua` (new, pure): `SyncStatus.Build(channelStatus, syncStatus, now)` ->
  `{ state, lines = { {key, count, detail} } }`; state rules R15; tested offline.
- `professionshare/UI/SyncStatusButton.lua` (new): the button, tooltip (lines through `Text[]`), refresh ticker while
  hovered, click handlers. `UI/Window.lua` places it; minimap tooltip line.
- Settings page: `db.ui.hideSyncButton` (absent = shown).
- `professionshare/Core/Game/Announcement.lua` (new, in the pre-release only, removed in 2.0.0): once-per-session chat line (R11).
- `professionshare/Locales/enUS.lua`, `deDE.lua`: tooltip, announcement strings.
- Data shape change: `db.ui.hideSyncButton` only (UI settings table, no schema bump). Stored records stay valid across the
  cut (same record shapes).
- Message shape change: protocol 3.0. Same messages as 2.11, except: no message is sent or accepted on WHISPER; DROPA
  requires `to`; requests carry only the canonical name (no `via`, no legacy name forms); SNAP has no `catalog`;
  new `WANTCAT {ids}` and `CATALOG {entries}`; HELLO digests carry `odigFrom` (oldest createdAt covered).
- `professionshare/Core/Net/Sync.lua` (changed, more): SNAP without catalog; WANTCAT/CATALOG handlers with suppression
  (`Sync.SuppressCatalog`, pure). `professionshare/Core/Data/Orders.lua`: `Digest` also returns the oldest createdAt,
  `Missing` honours it.
- `professionshare/Core/Debug/Diagnostics.lua`, `UI/DevProbe.lua` (changed): whisper rows and fake WHISPER entries removed.
- `professionshare/tests/test_no_sync_whispers.lua` (new): no `"WHISPER"` in the addon's own Lua files outside `Libs/`.
- Pure logic: Sync, Channel.Status, SyncStatus, Sync.SuppressPushed; WoW calls only in `Core/Game/Api.lua` and the UI file.

## Tasks
- [x] T1 (M): traffic simulation harness (N channels wired to one fake GUILD/WHISPER bus, fake clock) + baseline
  numbers for today's code: chunks sent/received per login of one member among 20. Verify: `tests/test_traffic.lua`
  prints the baseline; numbers written to log.md.
- [ ] T2 (S): announcement release (R11): player notes + once-per-session chat line with the user's date. Verify:
  test_load + in game. Released on its own before the rest.
- [x] T3 (S): library `guildOnly`: W and A on GUILD, gate rejects WHISPER. Verify: offline (no WHISPER sent or accepted; retries unchanged; dedup).
- [x] T4 (S): H login reply via `requestHelloSoon`. Verify: offline (one HELLO per member per 30 s at most, budget kept).
- [x] T5 (M): O on GUILD with suppression. Verify: offline (two members holding the same order: one push goes out).
- [x] T6 (S): D with required `to`. Verify: offline (others ignore it; missing or hostile `to` dropped).
- [x] T7 (S): remove whisper-only code from the guild-only path (R8); protocol 3.0 (R9). Verify: offline (2.x peer
  rejected with the notice, suite green, GuildGames suite green with the option off).
- [x] T8 (M): traffic comparison against T1 (R7). Verify: test_traffic.
- [x] T9 (M): `Sync:Status`, `Channel.Status`, `SyncStatus.Build` with state rules. Verify: `tests/test_sync_status.lua`.
- [x] T10 (M): status button, tooltip, click handlers, minimap line, setting. Verify: test_load + in game (screenshot of
  each state: in sync, syncing after `/reload`, stuck with a fake given-up pull from the dev Triggers).
- [x] T11 (S): dev Triggers: "fake stuck pull", "fake send backlog" for the in-game check. Verify: in game.
- [x] T12 (S): docs (protocol.md section 21 "protocol 3", README, CHANGELOG, RELEASE_NOTES R12, doc.md, status.md),
  LibGuildSync MINOR 8. Release 2.0.0 on the announced date.
- [x] T14 (M): SNAP without catalog, WANTCAT/CATALOG with suppression and the per-entry trust rule (R19-R22).
  Verify: offline (largest live record <= 5 messages; two answerers -> one CATALOG; entry from a member who does not
  know the recipe rejected; a fresh install receives each entry once).
- [x] T15 (S): order digest range (R23). Verify: offline (150 shared orders -> no OPUSH).
- [x] T16 (S): honest status and stale-report simulation (R24, R25). Verify: test_sync_status, test_traffic.
- [x] T17 (S): addon code free of sync whispers (R8): Diagnostics, DevProbe, comments; source test. Verify: offline.
- [ ] T13 (S): two members in game on 2.0.0 and one on 1.10.x: the two sync records, orders and drop answers; the old
  one shows the update notice and gets nothing; no "no player named" line; button shows in sync. Verify: MULTI-CLIENT
  (needs the user + a second member).

## Review Focus (failure modes a happy-path test would miss)
1. RF1: login storm, 20 members online and 3 log in within 10 s -> HELLO replies stay within the budget, no member
   sends more than one HELLO per 30 s. Pinned by: T4, T8.
2. RF2: two members hold the same orders and both schedule an OPUSH -> the second one's batch shrinks to nothing;
   an order changed in between (newer version) is still pushed. Pinned by: T5.
3. RF3: a 2.x peer whispers or broadcasts to a 3.0 client -> dropped before any buffer, one notice, nothing answered;
   a forged 3.0 message on WHISPER -> rejected by the gate. Pinned by: T3, T7.
4. RF4: forged DROPA on GUILD with someone else's `to` or a hostile `to` (bad name, huge) -> ignored / dropped, never
   shown. Pinned by: T6.
5. RF5: status with an empty roster, before Start, outside a guild, or with a channel built by an older library copy
   (fields missing, GuildGames loaded first) -> grey state, no Lua error. Pinned by: T9.
6. RF6: a hostile CATALOG (entries for recipes the sender does not know, oversized, bad reagents) -> dropped per entry,
   nothing stored. Pinned by: T14.
7. RF7: a guild with more than 100 live orders -> no repeated OPUSH of the older ones. Pinned by: T15.

## Cross-cutting checklist (answer every line; "n/a: reason" is fine)
- [x] Protocol: major bump 2 -> 3 (WHISPER no longer accepted = breaking); hard cut; the announcement (T2) is deferred.
- [x] Stored data: `Store.SCHEMA` unchanged (record shapes unchanged); `db.ui.hideSyncButton` in the UI table (absent = shown).
- [x] Trust model: stricter: GUILD only (server-enforced to members). DROPA `to` validated with `Utility.IsSafeName`;
  peer names in the tooltip only as counts, names only in `/ps comm` (escaped).
- [x] Localization: tooltip and setting text through `Text[]` with deDE; only counts, ids and the looter name (DROPA) travel.
- [x] Load order: `Core/View/SyncStatus.lua` after Communication; `UI/SyncStatusButton.lua` before `UI/Window.lua`.
- [x] Packaging: new files are in the TOC; `tests/` and `features/` stay excluded.
- [x] Tests: `tests/test_traffic.lua`, `tests/test_sync_status.lua`; adversarial: RF1-RF5.
- [x] Docs: protocol.md section 21, README (status button, protocol 3), CHANGELOG, RELEASE_NOTES, docs/status.md, doc.md;
  LibGuildSync CHANGELOG.

## Decisions (user answers and design choices, newest last)
- 2026-12-01: replace the whisper layer completely, in a plan first, because it causes issues (user).
- 2026-12-01: a hoverable status button that shows how much is left (user).
- 2026-12-01: no custom chat channel; GUILD is server-enforced to members, a named channel is readable by anyone who
  guesses its name (user asked, claude recommended GUILD).
- 2026-12-01: hard cut with an announcement beforehand, no grace period (user). Therefore one stage, protocol major 3,
  no mixed-version sync, and the whisper code is removed in the same release (claude: a major bump is the existing way
  to keep 2.x and 3.x apart cleanly, with the update notices both sides already show).
- 2026-12-01: R6 does not try to detect "another member already answered": a HELLO reply only carries the replier's own
  revisions, so nobody else's reply can stand in for mine (claude).
- 2026-12-01: library option off by default, so GuildGames is unchanged until it opts in (claude).
- 2026-12-01: catalog on request, the order digest range and the honest status belong to this feature (user: "sounds
  good"), based on the live-data measurement above.
- 2026-12-01: the whisper logic stays in the shared library; ProfessionShare's own code drops it completely (user).
  GuildGames switches in guildgames feature 066; leftovers are removed in professionshare feature 067 (user).
- 2026-12-01: the player's own chat whispers (Whisper buttons) and mail recipient names are not sync and stay (claude).
- 2026-12-01: "everyone downloads everything" is a scaling note for 100+ online, not a loss at today's size; an earlier
  claim of "four times per client" for a doubled guild was wrong (per client it doubles) (claude, corrected).
- 2026-12-01: besides feedback, no view has player-to-player communication; recipe drops cost the same sends and only
  add reads (user; sends and reads section above).

- 2026-12-03: feedback travels on GUILD like every record, with no visibility note in the dialog ("its not really that
  confidential and not used often"); announcement release (T2) skipped for now; full cut at once (user).
- 2026-12-03: defaults taken: button on for everyone, R7 = "not worse than today" in chunks sent, recipe ids shown
  until an entry arrives (claude, plan defaults).
- 2026-12-03: login reply rule and "differs" as in R6/R24 (log.md); catalog entries wait for the sender's record (R21)
  (claude).

## Open questions
- Date of the cut and the announcement release (R11, T2): deferred by the user; decide before releasing 2.0.0.
