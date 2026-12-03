# 067 Whisper cleanup run: spec

- Status: verifying
- Created: 2026-12-01
- Target version: the first ProfessionShare and GuildGames releases after both guild-only cuts (no protocol change)
- Owner: claude
- Links: [log](log.md) | [verify](verify.md) | [doc](doc.md) | after: `features/065-guild-only-sync-and-sync-status-button`, `guildgames/features/066-guild-only-sync`

## Goal
After both addons sync only on the guild channel, one full pass removes every leftover of the addon-side whisper sync
from ProfessionShare and GuildGames (code, tests, dev tools, diagnostics, docs), while the whisper logic itself stays in
LibGuildSync for other users of the library.

## Scope
| Area | In | Out (kept) |
|---|---|---|
| ProfessionShare and GuildGames `Core/`, `UI/`, `Locales/` | sync-whisper code, comments, strings, trace/debug labels | the player's own chat whispers (Whisper buttons), mail recipient names |
| Tests of both addons | tests of whisper behaviour that no longer exists in the addon | library tests |
| Dev tools (`UI/DevProbe.lua`, Triggers, fake data) | fake WHISPER entries, whisper scenarios | |
| Diagnostics (`Core/Debug/Diagnostics.lua`, `/ps comm`) | "whisper address for me" rows, whisper counters | name checks still used by the guild channel |
| Docs: `docs/protocol.md`, `docs/status.md`, README, `review/*.md` of both addons | WHISPER sections become history ("until protocol 2.x / 1.x") | old CHANGELOG and RELEASE_NOTES sections (history stays) |
| `libguildsync/` | only docs: README/CHANGELOG say which addons use `guildOnly` | whisper code, tests and the offline-notice filter stay |

## Requirements
- R1: Inventory first: a list of every hit for `WHISPER`, `whisper`, `WhisperTarget`, `RecipientOffline`,
  `RecordUnderAskedName`, `AskNames`, `peerRealm`, `via` in both addons outside `Libs/`, each marked remove / keep (with
  reason), written to log.md before anything is deleted.
- R2: Every "remove" hit is gone; every "keep" hit is a player chat whisper or a mail recipient and says so in its code
  name (e.g. `Utility.WhisperTarget` renamed to `Utility.ChatTarget` if it only formats names for chat and mail).
- R3: The source tests of 065 and 066 (`test_no_sync_whispers.lua`) also cover comments and locale strings, and run in
  both suites.
- R4: Dead code that only served the whisper path (helpers, options, settings, saved fields) is removed; saved fields
  that disappear are dropped by a schema step only if they exist in saved data (otherwise no schema change).
- R5: Docs describe the guild-only protocol as current; whisper behaviour appears only as history with its version range.
- R6: Both suites, the library suite and the comment audit (`tools/comment-audit.lua`) pass; packaged zips contain no
  removed file.
- R7: No behaviour change: a before/after run of the 065 traffic simulation gives identical numbers.

## Non-goals
- No change to LibGuildSync's whisper code or tests.
- No protocol or schema change unless R4 finds a stored whisper-only field.
- No other refactors (unrelated dead code is listed in log.md as a NOTE, not removed).

## Tasks
- [x] T1 (S): inventory (R1) in log.md, reviewed by the user before deleting.
- [x] T2 (M): ProfessionShare removals and renames (R2, R4). Verify: suite green, source test.
- [x] T3 (M): GuildGames removals and renames (R2, R4). Verify: suite green, source test.
- [x] T4 (S): source tests extended to comments and locale strings (R3). Verify: offline.
- [x] T5 (M): docs of both addons and the library README (R5). Verify: read; grep shows WHISPER only in history sections.
- [x] T6 (S): before/after traffic simulation, comment audit, both zips built and checked (R6, R7). Verify: offline.

## Review Focus (failure modes a happy-path test would miss)
1. RF1: a removed helper still used by a player-facing feature (Whisper button, mail compose) -> caught by the inventory's keep list and test_load. Pinned by: T1, T2.
2. RF2: a renamed helper called from the other addon or a dev tool -> suites of both addons and the dev TOC load test. Pinned by: T2, T3.
3. RF3: docs still telling players or developers that sync uses whispers -> grep in T5.

## Cross-cutting checklist (answer every line; "n/a: reason" is fine)
- [x] Protocol: unchanged (cleanup after the cuts).
- [x] Stored data: unchanged (no whisper-only saved field found).
- [x] Trust model: unchanged.
- [x] Localization: n/a, no string removed (every whisper string is a player chat whisper).
- [x] Load order: n/a, no shipped file removed or added.
- [x] Packaging: no shipped file added or removed; zips are built at the next release (package.ps1 is never run on unreleased work).
- [x] Tests: source tests extended; whisper-only test branches removed.
- [x] Docs: protocol.md, review notes, library README (status.md and both READMEs had nothing left).

## Decisions (user answers and design choices, newest last)
- 2026-12-01: a separate full cleanup run after the guild-only switch (user).
- 2026-12-01: the whisper logic stays in the shared library, it is removed fully from the addon code (user).
- 2026-12-01: the player's own chat whispers and mail recipient names are not sync and stay (claude, to confirm in T1).
- 2026-12-03: The user said "continue with the next task" after the T1 list; taken as the go on remove / rename / keep.
- 2026-12-03: No release of its own: no player-visible change, it ships with the next release of each addon (claude).

## Open questions
- none
