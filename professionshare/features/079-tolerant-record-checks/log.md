# 079 Tolerant record checks: log

Append only. Newest entry at the bottom. The last entry must say what to do next.
Format: `## <YYYY-MM-DD HH:MM> | <PLAN|DECISION|BUILD|TEST|VERIFY|DOC|DEVIATION|BLOCKED|DONE|NOTE> | <short title>` then Did / Result / Evidence / Next.

## 2026-12-06 10:26 | PLAN | Feature created
- Did: scaffolded `features/079-tolerant-record-checks/` from the templates
- Result: spec.md is empty
- Evidence: n/a
- Next: fill in spec.md (goal, requirements, design, tasks, cross-cutting checklist)

## 2026-12-06 10:27 | PLAN | Spec written, implementation not started
- Did: filled spec.md (goal, R1-R7, Background table of strict checks with file:line, tasks T1-T12, RF1-RF5) and verify.md rows
- Result: plan only; the user asked to write the feature down, not to build it
- Evidence: audit of the sanitizers in Core/Data (Access, Offers, Discovery, Feedback, Orders, Store, Reputation, CraftCooldowns)
- Next: user review of the plan and the two open questions (unknown order `closed` value, GuildGames scope); then T1

## 2026-12-06 10:40 | DECISION | GuildGames out of scope
- Did: recorded the user's answer in spec.md Decisions and Non-goals; removed the open question
- Result: scope is ProfessionShare only
- Evidence: user: "shouldnt get the same treatement"
- Next: decide the open question on an unknown order `closed` value (T1); then T2 tests

## 2026-12-06 10:45 | DECISION | Unknown order `closed` value counts as done
- Did: R3 and Decisions updated; T1 ticked; added RF6 (a skipped claim would change `Orders.Version` and cause a push loop) to spec.md and verify.md
- Result: no open questions left; plan complete
- Evidence: user: "count as done"; `Orders.lua:87-91` (version sums closedAt and claim times), `Orders.lua:339-350` (closed merge rule)
- Next: T2 (tests first in tests/test_forward_compat.lua) when the user asks to implement

## 2026-12-06 20:07 | TEST | T2 tests first
- Did: new `tests/test_forward_compat.lua` (18 tests: unknown values, deterministic cuts, malformed, RF1-RF6, R5, R7)
- Result: 17 of 18 failed on the old code (the RF4 malformed case already passed), as intended
- Evidence: baseline `luajit tests/run.lua` -> "547 passed, 0 failed"; with the new file -> "548 passed, 17 failed"
- Next: T3-T8 sanitizers

## 2026-12-06 20:15 | BUILD | T3-T8, T10 tolerant sanitizers
- Did: `Utility.IsToken` / `ReadTolerant` / `SKIP` (`Core/Base/Utility.lua`); Access, Offers, Discovery, Feedback, Orders,
  Store, Reputation, CraftCooldowns sanitizers return (clean, skippedCount); order history hides unknown claim states
  (`Core/View/Model.lua`). Persisted paths (T10) use the same sanitizers via `SanitizeMap`, no extra code
- Result: first try used `false` as the skip signal, which dropped `att[k] = false` (caught by `tests/test_access.lua`);
  switched to the `Utility.SKIP` sentinel. 10 older tests pinned "reject whole record" and were updated to the new rule
  (malformed cases kept): test_access, test_offers, test_feedback, test_craft_cooldowns, test_reputation,
  test_recipe_discovery, test_recipe_drop_sources, test_order_chat, test_order_mail, test_hardening
- Evidence: `luajit tests/run.lua` -> "563 passed, 2 failed" (R7 not built, one offers assertion), then fixed
- Next: T9 trace note

## 2026-12-06 20:16 | DEVIATION | Order claims and entry lists
- Did: claims are read up to 500 and kept (not cut at 50): `Orders.Version` sums every claim's `t`, so a cut would make
  an older client hold a lower version and be pushed the order after every HELLO (same failure as RF6). Entry lists
  over 120 read their last 120 entries (sent oldest first) instead of the first. spec.md Design and Decisions updated
- Result: no push loop from cuts; limits that take part in order versions documented as not raisable in a minor
- Evidence: `tests/test_forward_compat.lua` "orders keep more than 50 claims", "a chat list longer than 120 is read"
- Next: T9

## 2026-12-06 20:17 | BUILD | T9 trace note, T11 docs
- Did: `notingSkips` wrapper in `Core/Net/Sync.lua` for all seven record kinds (one `sys` note "<kind>: skipped entries
  this build does not read" with "<name>: N skipped"); `docs/protocol.md` section 2 rule + notes in 6, 12, 13, 18, 22,
  23; CHANGELOG Unreleased; doc.md. README unchanged (its trust model does not claim "one bad entry rejects")
- Result: suite green
- Evidence: `luajit tests/run.lua` -> "565 passed, 0 failed"
- Next: T12 review

## 2026-12-06 20:20 | VERIFY | T12 review-professionshare
- Did: review of the change, written to `review/tolerant-record-checks.md`; adversarial timing run (200 professions x
  30 000 recipes, sparse list with a huge border) in a throw-away test file, removed afterwards
- Result: 4 low/info findings (F1-F4), none blocking; RF5 confirmed read-only (`LibGuildSync/Sync.lua:469` answers
  only with the own record)
- Evidence: "char: 0.01s kept true", "sparse list: 0.000s msgs 1"; suite "565 passed, 0 failed"
- Next: user: in-game check with this build and a 2.5.3 client (verify.md checklist); then commit / release when asked

## 2026-12-06 20:23 | VERIFY | First in-game load (dev copy)
- Did: user ran /psd comm and /reload with the -Dev copy (linked to the repo, so this build); read the saved trace from disk
- Result: this build loads and starts syncing (sys "sync started ... v2.5.3-dev protocol 3.2", HELLO and ORDER sent),
  no problem entries in the trace. It received nothing: the dev copy uses prefix PShareDev, so it never talks to 2.5.3
  clients (they use PShare). The two-client check (this build <-> 2.5.3) is NOT done yet
- Evidence: SavedVariables/ProfessionShare-Dev.lua trace (26 entries, 20:22, all out/sys); ProfessionShare.lua (live
  2.5.3) trace shows normal guild traffic on PShare
- Next: user: confirm no Lua error popup; then run this build under the live prefix on one client (test zip from
  build.py --allow-dirty --out <scratch>, installed as ProfessionShare, or a second member) next to a 2.5.3 client

## 2026-12-06 20:25 | NOTE | Released as 2.5.4 at the user's request
- Did: version 2.5.4 (TOC, Init fallback, CHANGELOG, RELEASE_NOTES); dev copy re-deployed (2.5.4-dev)
- Result: released before the two-client in-game check (verify.md checklist still open); status stays verifying
- Evidence: user: "clean commit release"; `luajit tests/run.lua` -> "565 passed, 0 failed"
- Next: user: 2.5.4 next to a 2.5.3 client: `/ps comm` shows both, records sync both ways, no Lua error
