# 079 Tolerant record checks: spec

- Status: verifying
- Created: 2026-12-06
- Target version: 2.5.4 (protocol stays 3.2, schema unchanged)
- Owner: claude
- Links: [log](log.md) | [verify](verify.md) | [doc](doc.md)

## Goal
Make every check on received and stored peer data skip what it does not know (a new value, an entry over its limit)
instead of rejecting the whole record or order, so later features can extend those values and limits as a protocol
minor without older 3.x clients losing data.

## Background
Policy since 2.5.3 (`docs/protocol.md` section 2): no more major bumps, every wire change must keep syncing with every 3.x
peer, because players update slowly. Today, unknown message types and unknown fields are already safe (allow-list copy,
`LibGuildSync/Sync.lua:225` drops unknown types), and some checks already skip unknown entries (Reputation factions
`Reputation.lua:68`, cooldown groups `CraftCooldowns.lua:99`, order event/mail kinds `Orders.lua:190,199`). The checks
below still reject the whole record (or order) on ONE value they do not know, so extending them in a later build would
break older clients. The fix only helps once players run it, so it should ship well before any feature needs it.

| Place | Rejects the whole record on |
|---|---|
| `Access.Sanitize` (`Core/Data/Access.lua:137,147`) | an unknown key location (`bag keyring bank`), an unknown attunement key (`mc ony bwl naxx ubrs`), more than 60 keys |
| `Offers` `sanitizeItems` (`Core/Data/Offers.lua:104`) | an unknown item location (`bag bank reagent mail auction gbank1..8`), more than 300 items / 200 dibs |
| `Discovery.Sanitize` (`Core/Data/Discovery.lua:193,209`) via `ParseKey` / `ParseDropKey` | an unknown fact kind (`t v i g`), an unknown drop source (`c o f`), more than 500 facts / 100 places / 200 drops |
| `Feedback.Sanitize` (`Core/Data/Feedback.lua:114`) | an unknown message kind (`feedback feature bug`), more than 10 items / 3 logs |
| `Orders.Sanitize` (`Core/Data/Orders.lua:290,299`) | an unknown `closed` value (`done cancelled`), an unknown claim state (`claimed withdrawn`), more than 50 claims; an entry list longer than 120 is dropped entirely (`Orders.lua:182`) |
| `Store.SanitizeCharacter` (`Core/Data/Store.lua:637`) | more than 16 professions or 2000 recipes |
| `Reputation.Sanitize`, `CraftCooldowns.Sanitize` | more than 64 factions / 16 groups (unknown values already skipped) |

## Requirements
- R1: A well-formed entry with a value this build does not know (location, attunement key, fact kind, drop source,
  feedback kind, claim state) is skipped; the rest of the record is kept.
- R2: A record or list over a count limit keeps entries up to the limit instead of being rejected. Which entries are kept
  is the same on every client (deterministic order, not `pairs` order).
- R3: An order with an unknown `closed` value is kept and counts as `done` (closed, pruned like a done order), with its
  `closedAt` and `closedBy` kept as received.
- R4: Malformed data is still rejected exactly as today: wrong types, out-of-range numbers, unsafe names/strings, bad
  timestamps, a record whose `name` is not safe. Only "well-formed but unknown" and "too many" become tolerant.
- R5: The same rules apply to persisted data (`SanitizePersisted` paths), so a SavedVariables file written by a newer
  build is not stripped of whole records by an older one.
- R6: Nothing this build SENDS changes: protocol stays 3.2, schema stays 9, a 3.0/3.1/3.2 peer sees no difference.
- R7: A skipped entry is noted in the network trace (one note per record, with a count), so a version gap is visible in
  `/ps trace` and the export report.

## Non-goals
- No new feature values (no new location, attunement, kind); this only prepares older clients for them.
- No change to the chunk header, codec, size limit `Codec.MAX_ENCODED`, or the major/minor rule.
- No change to GuildGames (user decision 2026-12-06: it does not get the same treatment).
- Raising any limit for this build's own sending.

## Design
- Files touched (changed): `Core/Data/Access.lua`, `Core/Data/Offers.lua`, `Core/Data/Discovery.lua`,
  `Core/Data/Feedback.lua`, `Core/Data/Orders.lua`, `Core/Data/Store.lua`, `Core/Data/Reputation.lua`,
  `Core/Data/CraftCooldowns.lua`; `docs/protocol.md` (section 2 rule + per-section notes); new `tests/test_forward_compat.lua`.
- Pattern per check: split "malformed" (return nil as today) from "unknown" (skip entry, count it) and "over limit"
  (stop reading after the limit, count the rest). Sanitizers return the clean record plus a skipped count (second return
  value, so existing callers keep working); `Sync` adds the trace note.
- Deterministic cut for R2: sort keys (numeric ids ascending, string keys byte order; Discovery/Feedback by `at`/`t`
  newest first, matching what the author keeps) before applying the limit.
- Shared reader: `Utility.ReadTolerant(map, limit, readEntry, comesFirst?)` in `Core/Base/Utility.lua`; readEntry returns
  the clean value, `Utility.SKIP` (unknown, well-formed) or nil (malformed). `Utility.IsToken` = what "well-formed value"
  means (1..16 letters, digits, `_`). The trace note is a wrapper `notingSkips` around each record kind's `sanitize`
  in `Core/Net/Sync.lua` (a `sys` entry), so LibGuildSync (shared with GuildGames) is not touched.
- Orders deviation from R2: claims are read up to 500 and never cut below that (every claim's `t` is in
  `Orders.Version`, a cut would cause the RF6 push loop); entry lists longer than 120 read their LAST 120 entries
  (lists are sent oldest first, the newest 30 are kept).
- Discovery's other `ParseKey`/`ParseDropKey` callers (`Discovery.lua:249-673`) already run on sanitized records, so
  an unknown key never reaches them once T5 skips it; check each in T5 anyway.
- Hard safety ceiling stays: a table with far more entries than any build could send (e.g. 10x the limit) is still not
  iterated past the ceiling, so a hostile peer cannot cost CPU (the read stops, the record keeps what it read).
- Data shape change: none. Message shape change: none.
- Pure logic lives in: the `Core/Data/*` sanitizers; no WoW calls.

## Tasks
- [x] T1 (S): Decide R3 (unknown `closed` value): counts as `done` (Decisions 2026-12-06). Unknown claim state: see RF6.
  Verify: Decisions entry.
- [x] T2 (M): Tests first: `tests/test_forward_compat.lua` with, per place in the Background table, a record carrying one
  unknown value and one over-limit record (expected: kept, entry skipped, deterministic cut), plus malformed cases that
  must still be rejected (R4). Verify: suite fails on the old code for each tolerant case.
- [x] T3 (S): Access: skip unknown locations / attunement keys; cut keys at 60. Verify: T2 access cases.
- [x] T4 (S): Offers: skip unknown locations; cut items at 300, dibs at 200. Verify: T2 offers cases.
- [x] T5 (M): Discovery: skip facts with an unknown kind and drops with an unknown source; cut facts/places/drops.
  Verify: T2 discovery cases; `tests/test_recipe_discovery.lua`, `tests/test_recipe_drop_sources.lua` still pass.
- [x] T6 (S): Feedback: skip items with an unknown kind; cut items/logs. Verify: T2 feedback cases, `tests/test_feedback.lua`.
- [x] T7 (M): Orders: R3 rule for `closed`, skip claims with an unknown state, cut claims at 50, read the first 120
  entries of a longer list instead of dropping it. Merge must stay convergent (same result on every client).
  Verify: T2 order cases, `tests/test_orders.lua`, `tests/test_order_chat.lua`, `tests/test_order_mail.lua`.
- [x] T8 (S): Store character, Reputation, CraftCooldowns: cut at the limits instead of rejecting.
  Verify: T2 cases, `tests/test_sync.lua`.
- [x] T9 (S): Trace note for skipped entries (R7) in `Core/Net/Sync.lua` record store path. Verify: T2 trace case.
- [x] T10 (S): Persisted paths (R5): `SanitizePersisted` uses the same tolerant sanitizers. Verify: T2 persisted case,
  `tests/test_load.lua`.
- [x] T11 (S): Docs: `docs/protocol.md` (section 2 rule "new values: skipped by clients from this build on", notes in sections 6,
  12, 13, 22, 23), README trust model unchanged, CHANGELOG, doc.md. Verify: review.
- [x] T12 (S): Run `review-professionshare` on the change (it touches network input). Verify: review notes in log.

## Review Focus (failure modes a happy-path test would miss)
1. RF1: Hostile peer sends a record with 100 000 unknown entries -> iteration stops at the ceiling, no long frame, record
   kept with what was read. Pinned by: T2.
2. RF2: Two clients cut the same over-limit record -> they keep the same entries (no `pairs`-order dependence), so the
   sync status does not show a permanent "differs". Pinned by: T2, T3-T8.
3. RF3: An order whose `closed` value is unknown to me is merged with a copy from a client that knows it, in both orders
   of arrival -> both clients end with the same order; my fallback never "reopens" or overwrites it. Pinned by: T7.
4. RF4: A malformed value inside a tolerant spot (e.g. location `"bag|x"`, attunement value not boolean) -> still
   rejected (R4), not silently skipped. Pinned by: T2.
5. RF5: An older client stores my skipped-down copy of a peer record -> it never re-serves it (only the owner answers a
   pull, `docs/protocol.md` section 21), so the owner's full record is not shortened for others. Pinned by: read-only
   check of `LibGuildSync/Sync.lua` answer path in T9, noted in verify.md.
6. RF6: Skipping a claim with an unknown state lowers `Orders.Version` (it sums `claim.t`, `Orders.lua:87-91`) on the
   older client only -> the newer client sees it "holds older" after every HELLO and pushes the order again (OPUSH
   loop, permanent "differs"). T7 must keep the skipped claim's `t` in the version (e.g. keep the claim as an inert
   entry the UI ignores) or otherwise prove there is no push loop. Pinned by: T7.

## Cross-cutting checklist (answer every line; "n/a: reason" is fine)
- [x] Protocol: `addon.PROTOCOL` unchanged (3.2); only receiving becomes more tolerant, nothing sent changes.
- [x] Stored data: `Store.SCHEMA` unchanged (9); shapes unchanged, no migration.
- [x] Trust model: still allow-list copy; only well-formed unknown values and over-limit entries are skipped, malformed
  data rejected as today; CPU ceiling for hostile input (RF1). Peer strings escaped as before (no display change).
- [x] Localization: n/a: no new UI text (trace notes are developer text like the existing ones).
- [x] Load order: n/a: no new file in the TOC (only a new test file).
- [x] Packaging: n/a: no new shipped file.
- [x] Tests: new `tests/test_forward_compat.lua`; adversarial cases RF1-RF4.
- [x] Docs: protocol.md, CHANGELOG, doc.md (README unchanged unless the trust model text names "one bad entry rejects").

## Decisions (user answers and design choices, newest last)
- 2026-12-06: Policy: stay inside protocol major 3; additive minors only (user: players are slow to update). Recorded in
  `docs/protocol.md` section 2.
- 2026-12-06: Write this feature down now; implementation not started (user asked to write it down only).
- 2026-12-06: GuildGames does not get the same treatment (user); scope stays ProfessionShare only.
- 2026-12-06: An order with an unknown `closed` value counts as `done` (user). Convergence holds: `Orders.Version` sums
  `closedAt`, not the state, so both builds compute the same number (no push loop); merge keeps the earliest `closedAt`
  and on a tie only `cancelled` wins (`Orders.lua:339-350`), so a relayed `done` never overwrites the newer build's own
  state and the newer build's value turns into `done` again on the older client.

- 2026-12-06: DEVIATION (claude): order claims are not cut at 50 but read up to 500 (version convergence, RF6); entry
  lists read their last 120 entries, not the first. Recorded in log.md.

## Open questions
- none
