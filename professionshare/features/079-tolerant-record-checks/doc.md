# Tolerant record checks

Status: built, verifying | Since version: 2.5.4 | Spec: [spec](spec.md) | Verification: [verify](verify.md)

## What it does
A guild member's record (recipes, offers, keys and attunements, reputation, discoveries and drops, craft cooldowns,
feedback) or an order is no longer thrown away whole because it holds one value this build does not know, or more
entries than this build's limit. The unknown entry is skipped and the rest is kept, so later versions can add new
values (a new bag location, a new attunement, a new fact kind) without clients from this build on losing data.
Broken data is still rejected exactly as before.

## How to use
Nothing to do. When entries were skipped, `/ps trace` (and the export report) shows one `sys` line per record, e.g.
`access: skipped entries this build does not read` with `Peer-Realm: 2 skipped`.

## How it works
- Data (SavedVariables): no shape change, schema stays 9. Stored records are re-checked on load with the same rules.
- Messages: no change, protocol stays 3.2; nothing this build sends changes.
- Three cases per entry (`docs/protocol.md` section 2):
  - malformed (wrong type, out of range, unsafe string, bad time, unsafe name): the record (or order) is rejected.
  - well-formed but unknown (a short word, `Utility.IsToken`, that this build does not list): the entry is skipped.
  - over a count limit: the record is cut to the limit in a fixed order, so every client keeps the same entries
    (lowest ids or keys; newest facts, drops and feedback items).
- Hostile input: a read stops after 10x the limit (`Utility.READ_CEILING_FACTOR`); a character record shares one
  recipe read budget across its professions.
- Orders: an unknown `closed` value counts as `done` (closedAt and closedBy kept). A claim with an unknown state is
  kept as an inert claim: no status, no claimer, no history line, but its time still counts in `Orders.Version`, so the
  newer client does not push the order again after every HELLO. Claims are read up to 500 and never cut below that,
  because every claim's time is part of the version. A chat, history, mail or pickup list longer than 120 is read (its
  last 120 entries) instead of dropped.
- Modules: `Core/Base/Utility.lua` (`IsToken`, `ReadTolerant`, `SKIP`), the sanitizers in `Core/Data/Access.lua`,
  `Offers.lua`, `Discovery.lua`, `Feedback.lua`, `Orders.lua`, `Store.lua`, `Reputation.lua`, `CraftCooldowns.lua`
  (each returns the clean record and a skipped count), `Core/Net/Sync.lua` (`notingSkips`: the trace note),
  `Core/View/Model.lua` (order history ignores unknown claim states).

## Localization
No new UI text. The trace note is developer text like the other trace lines.

## Limits and known issues
- Only helps from this build on: 2.5.3 and older still reject the whole record on an unknown value, so a later feature
  that adds a value must still wait until players have updated, or use a new optional field.
- Order limits are part of the order versions: raising the claim read limit above 500 or the 30 kept chat / history
  entries in a later minor would make older clients compute a lower version (push loop). Not tolerant by design.
- A hostile record past the read ceiling keeps what was read; which entries that is depends on the table order.
- Feedback items no longer have to form a gap-free list (the items that are there are read).

## Changelog line
- Tolerant record checks: a record or order is no longer dropped whole for one unknown value or too many entries.
