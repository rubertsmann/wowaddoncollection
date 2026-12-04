# 074 Opt-in data sharing and privacy settings: spec

- Status: verifying
- Created: 2026-12-04
- Target version: 2.4.0 (protocol and schema unchanged)
- Owner: claude
- Links: [log](log.md) | [verify](verify.md) | [doc](doc.md)

## Goal
Nothing of a player's goes to the guild until they chose to share. They can choose "only read", and while sharing they
can hold back single kinds of data in a new Privacy settings section.

## Requirements
- R1: Until the player has chosen, nothing of theirs is shared: HELLO announces no record of theirs (char rev 0, no
  optional revs), WANT for their name and WANTCAT are not answered, no DROP or DROPA is sent, and no HELLO.wsp is sent.
  They still pull and see the guild's data.
- R2: The first time the main window opens without a choice, a modal asks "share my data" or "only read". "Share" asks
  once more to confirm that shared data stays with the guild and cannot be deleted. The question comes back on the next
  open until it is answered.
- R3: "Only read" (or no choice yet) refuses with a chat line: placing an order, order actions (claim, withdraw, done,
  cancel), order chat, marking order mails or reagents, and dibs. ORDER/OMSG broadcasts are also blocked in
  Communication.
- R4: The settings page has a "Privacy" section after General: the main switch "Share my data with my guild" (turning
  it on asks for the same confirmation), plus switches for reputation, keys and attunements, craft cooldowns, found
  recipe places, recipe drops (moved here from the "Recipe drops" section) and developer diagnostics. All are on by
  default and greyed out while not sharing. Every change goes out with the next HELLO.
- R5: Turning sharing off stops new sends. Records guild members already hold stay with them (no purge), and the
  texts say so.
- R6: Messages the player writes to the developer (Feedback) are still sent while only reading, because the player
  asks for that. A bug report's diagnostics snapshot starts unticked unless "diagnostics" is shared.
- R7: Every outgoing message passes one last check (`Sync.PrivacyFilter`, in the send function), so sends scheduled
  before the player stopped sharing are held back too. While orders are not shared, OPUSH relays only orders the player
  takes no part in (`Orders.Involves`: requester, claim, closer, author of chat, history, mail or pickup).
- R8: While only reading, order mails and pickups are not recorded on the order (MailSender, MailReceiver), and the
  mail buttons (send, fill, done, finished) are refused with the chat line.

## Non-goals
- The HELLO order digests (odig/xdig/mdig/rdig) still cover every held order. With R3 and R8 a reader's orders do not
  change locally, so the digests show only what the guild already knows. Leaving the reader's orders out would make
  every peer push them back on each HELLO.
- HELLO.ver (the build tag) is always sent.
- No purge or delete message to peers (user: "once data is shared you cannot purge it").
- No per-character choice: one account-wide choice in `db.ui.privacy`.

## Design
- Files touched:
  - `Core/Data/Privacy.lua` (new, pure): Asked, Sharing, Get, Set, Shares.
  - `Core/Net/Sync.lua` (changed): environment `shares(kindName)`; every record kind's `myRecord` returns nil when not
    shared; WANTCAT is not answered without "char".
  - `Core/Net/Communication.lua` (changed): passes `shares`; windowSpells nil without "diagnostics"; BroadcastOrder,
    BroadcastOrderMessage, BroadcastDrop and AnswerDrop only while sharing.
  - `Core/Game/Drops.lua` (changed): the drop "share" setting counts only while sharing.
  - `UI/Alerts.lua` (changed): SetSharing, SetPrivacy, ConfirmSharing, AskSharingIfNeeded (StaticPopup dialogs), and
    the Privacy section.
  - `UI/Window.lua` (changed): UI.RequireSharing gate on request, order actions and dibs; the question on window OnShow.
  - `UI/OrderWindow.lua` (changed): the gate on mark mailed, mats complete and chat.
  - `Locales/deDE.lua`, `ProfessionShare.toc`, `tests/run.lua`, `tests/test_privacy.lua` (new), `tests/test_load.lua`.
- Data shape change: optional `db.ui.privacy = { share = bool, rep/access/cds/found/diagnostics = bool }`; schema
  unchanged (db.ui is local and free-form).
- Message shape change: none. A member who does not share sends HELLO with rev 0, as a new member without data does.
- Pure logic lives in: Privacy, Sync.

## Tasks
- [x] T1 (S): Privacy module. Verify: test_privacy "nothing is shared before the choice ..."
- [x] T2 (M): Sync and Communication gates. Verify: test_privacy sync tests
- [x] T3 (M): question dialogs, Privacy section, order and dibs gates. Verify: test_load (refused withdraw, SetSharing) + in game
- [x] T4 (S): deDE strings. Verify: test_locale_files
- [x] T5 (S): docs. Verify: read
- [x] T6 (M): send-path audit fixes (subagent audit): last check on send, OPUSH without my orders, mail and pickup
  gates, bug report attachment. Verify: test_privacy, test_mail_sender, test_mail_pickup

## Review Focus (failure modes a happy-path test would miss)
1. RF1: a direct WANT for my name or a WANTCAT while not sharing -> no SNAP or CATALOG. Pinned by: test_privacy
2. RF2: sharing turned on later -> peers pull the record; turned off again -> peers keep it. Pinned by: test_privacy
3. RF3: one kind off (rep) -> no rrev in HELLO, no REP, the char record still shared. Pinned by: test_privacy
4. RF4: a broken stored switch value -> default; unknown keys or non-booleans refused. Pinned by: test_privacy
5. RF5: an order action in "only read" changes nothing locally. Pinned by: test_load
6. RF6: a SNAP scheduled while sharing, sharing stopped before it leaves -> not sent. Pinned by: test_privacy
7. RF7: a reader holding its own and another member's order meets a newcomer -> only the other's order is pushed. Pinned by: test_privacy
8. RF8: a mail sent or picked up while only reading -> the order is unchanged. Pinned by: test_mail_sender, test_mail_pickup

## Cross-cutting checklist (answer every line; "n/a: reason" is fine)
- [x] Protocol: unchanged. Rev 0 and missing optional revs are valid HELLOs already.
- [x] Stored data: `Store.SCHEMA` unchanged; optional local `db.ui.privacy`.
- [x] Trust model: nothing new received. Less is sent.
- [x] Localization: labels through `addon.Text`, all in deDE.
- [x] Load order: `Core/Data/Privacy.lua` after RecipeDrops and before Sync/Communication/Drops/UI, which use it at
  call time.
- [x] Packaging: under `Core/`, shipped by the allow-list; the dev TOC was regenerated (deploy.ps1).
- [x] Tests: `tests/test_privacy.lua` (RF1-RF4), `tests/test_load.lua` (RF5).
- [x] Docs: README, CHANGELOG, docs/status.md, doc.md.

## Decisions (user answers and design choices, newest last)
- 2026-12-04: opt-in. Nothing is shared until the player chooses; existing installs count as "not chosen" (user's
  request: "make datasharing opt in").
- 2026-12-04: a Privacy section in the settings, after General (user: "add it under privacy grouping").
- 2026-12-04: extra switches: per-kind data (rep, access, cds, found), recipe-drop sharing moved into Privacy, developer
  diagnostics (user's answer to the privacy settings question).
- 2026-12-04: "only read" blocks orders, order chat, order mails and dibs (user's answer).
- 2026-12-04: the question is a StaticPopup with "Share my data" / "Only read". "Share" opens a second confirmation
  ("cannot be deleted"), which is the "then display a modal" step. Escape does not close the question.
- 2026-12-04: feedback to the developer stays possible while only reading (explicit, and only the developer keeps it).
- 2026-12-04: account-wide choice in db.ui (one SavedVariables per account).
- 2026-12-04: after the send-path audit: a last check on every send; order digests stay complete (see Non-goals); the
  user asked to "check that first and then implement".

## Open questions
- Existing users stop sharing after the update until they open the window and answer. Should the question also come at
  login? (needs: user)
