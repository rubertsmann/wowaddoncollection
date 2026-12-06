# Review: tolerant record checks (feature 079, uncommitted, 2026-12-06)

Scope: `Core/Base/Utility.lua` (`IsToken`, `ReadTolerant`, `SKIP`), the sanitizers in `Core/Data/{Access,Offers,
Discovery,Feedback,Orders,Store,Reputation,CraftCooldowns}.lua`, `Core/Net/Sync.lua` (`notingSkips`),
`Core/View/Model.lua` (order history). Focus: network input, trust model, version compatibility, convergence.
Verified = offline suite (566 passed incl. a throw-away adversarial timing test) or read; nothing run in game.

## Checks

| Check | Result | How |
|---|---|---|
| Inbound gate | unchanged: no new message type, channel or path; sanitizers still run in `_onRecord` before the author check | read |
| Allow-list copy | kept: every sanitizer still builds a fresh table of known fields; an unknown entry is never stored (an inert claim stores only `state` (a token) and `t`) | read + `tests/test_forward_compat.lua` |
| Malformed still rejected (R4) | yes: types, ranges, unsafe strings (`IsToken` refuses `|`, spaces, >16 bytes), times, names | `test_forward_compat` RF4 cases, `test_hardening`, per-module tests |
| Hostile size (RF1) | bounded: 10x limit per map; a character shares one recipe budget; a sparse list with huge `#` reads at most 120 indices | 100 000-entry tests; 200 x 30 000 recipes checked in 0.01 s (throw-away test) |
| Deterministic cut (RF2) | yes below the ceiling: SortedKeys order or a strict comparator (at/t desc, key asc) | both-insertion-order tests |
| Order convergence (RF3, RF6) | `closed` fallback keeps `closedAt`, so `Orders.Version` equals the newer build's; tie rule unchanged; inert claims keep `t`; claims never cut below the 500 read | merge tests both orders |
| Re-serving a cut copy (RF5) | no: `LibGuildSync/Sync.lua:469` answers a pull only with `kind.myRecord` (own record) | read |
| Protocol / schema | unchanged (3.2 / 9); nothing sent changes. A relayed order whose unknown `closed` became `done` now reaches 2.5.3 peers as `done` (before: this build dropped it) | read |
| Display | no new peer text shown; inert claim hidden in history, status and claimers | read + RF6 test |
| Secrets / packaging | no new files shipped; `tests/test_forward_compat.lua` is under `tests` (ignored by packaging) | read |

## Findings

| # | Severity | Where | Finding | Fix |
|---|---|---|---|---|
| F1 | low (info) | `Core/Net/Sync.lua` `notingSkips` | The trace note is written before the library checks `record.name == sender`, so a record a peer may not author can still leave a note (named after `record.name`). Only the developer trace; the record itself is dropped. | Accept, or move the note into each kind's `store` (needs the count passed along). Accepted for now. |
| F2 | low | `Core/Base/Utility.lua` `ReadTolerant` | Past the read ceiling the kept part depends on `pairs` order, so two clients may keep different entries of a hostile record. Only for input no build sends. | Accepted (spec RF1: "the record keeps what it read"). |
| F3 | low (design limit) | `Core/Data/Orders.lua` | Order limits take part in `Orders.Version` / `ExtraVersion`: raising the claim read limit (500) or the 30 kept chat/history entries in a later minor would make older clients compute lower versions (push loop). | Documented in `docs/protocol.md` section 2 and doc.md; no code change. |
| F4 | info | `Core/Data/Feedback.lua` | Items no longer have to be a gap-free list (string keys still rejected). Harmless: items are re-sorted by unique `t`. | Documented in doc.md. |

No finding needs a change before release.

## Not verified
- In game with a 2.5.3 client and this build (verify.md in-game checklist).
