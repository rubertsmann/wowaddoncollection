# 092 Companion duels: invite at a guild member's nameplate: spec

- Status: done
- Created: 2026-12-09
- Target version: 1.5.0
- Owner: claude
- Links: [log](log.md) | [verify](verify.md) | [doc](doc.md)
- Depends on: 091.

## Goal
A duel button next to a targeted guild member's name (like the catch icon on creature nameplates), and an
accept/decline prompt for the invited member.

## Requirements
- R1: The button shows when my target is another player who is a guild member (roster), online, not in combat, I am
  not in combat, I am not in an instance or battleground (`IsInInstance`; a member I can target is where I am), the target is within range (`CheckInteractDistance(unit, 4)`,
  ~28 yd, the catch range; only called out of combat, re-checked every 0.5 s while the target is kept), the member's
  record says my exact version (`Arena.VersionOf(records, name)`), the member's record has `caught.rc >= 1` and my
  roster has at least one companion.
- R1b: When the target is a guild member but a duel can't start now (out of range, either player in combat,
  other version, no companions), the button is shown greyed; the tooltip names the reason. Not a guild member,
  in an instance or a duel already open: no button.
- R2: The button sits right of the name on the target's nameplate (`Api.NamePlateFor`); when friendly nameplates are
  off or the plate is not shown it sits at the target frame (`Api.TargetFrameAnchor`). It hides on target change or while a
  duel is open; range loss and combat grey it (R1b).
- R3: Click -> `DuelSession.Invite`; the button shows a pending state (30 s ring) and one chat line on a refusal:
  `version` "<name> runs another GuildGames version.", `busy` "<name> is busy.", `declined` "<name> declined the duel.",
  `expired` "<name> did not answer." (local, after 30 s).
- R4: The invited player gets a prompt (own small frame, top centre): "<name> challenges you to a companion duel",
  Accept / Decline, 30 s countdown, sound `Api.PlaySoundNamed({ "READY_CHECK" })` on show; Escape declines (frame in
  `UISpecialFrames`, its OnHide declines unless answered). Accept moves both to the team pick (093).
- R5: Option "Allow duel invites" (AzeCaught options, default on); off -> invites are declined with `declined`, no prompt.
- R6: Hover tooltip on the button: "Challenge <name> to a companion duel" (+ why it is grey when shown disabled:
  out of range).

- R7: Clean UI (`docs/ui-rules.md`). The button is a 20 px duel icon (crossed swords), 4 px right of the plate's name
  box, never over the name or the health bar; at the target frame it sits in a fixed free spot (not over portrait,
  name or level). A greyed button carries a 10 px badge bottom right instead of text: distance (out of range), red
  swords (combat), red "!" (version), empty cage (no companions); the sentence is in the tooltip. After a refusal the
  button shows a ✗ badge (declined, busy, version) or an hourglass (expired) for 3 s; the chat line (R3) stays as the
  log. The prompt (R4) is a fixed 220 x 64 frame: duel icon with the 30 s countdown ring, the inviter's name in a
  fixed one-line box (truncated), ✓ and ✗ icon buttons; "challenges you to a companion duel" is its tooltip.
  `DuelInvite.Layout()` and `DuelPrompt.Layout()` return the rects; the overlap test covers both (longest name).
## Non-goals
- Inviting from the guild roster or a dropdown (can come later, the session does not care where the invite starts).
- Cross-faction or non-guild duels.

## Design
- Files touched:
  - `Core/Minigames/DuelSession.lua` (changed): pure `DuelSession.CanInvite(facts)` -> "hidden" | "grey" | "ready" + reason.
  - `Core/Game/Api.lua` (changed): `Api.PlayerFacts(unit, meInCombat)` (player, canonical name, me, friendly, combat,
    connected, range only out of combat), `Api.UnitIsTarget(unit)`.
  - `Core/Game/Duels.lua` (changed): `Duels.LocalSeat()` (my seat; prompts go to handlers per need,
    `Duels.AddPromptHandler`), `Duels.Settings()` (`db.ui.duels.allow`), `Duels.localSeatFor` (nil when invites are off
    or nothing shows the prompt).
  - `UI/DuelInvite.lua` (new): the button, `DuelInvite.Layout()`, facts, anchoring (plate, else target frame), badges,
    pending ring, refusal badge and chat line; refresh on target/plate/combat events and every 0.5 s with a target.
  - `UI/DuelPrompt.lua` (new): the prompt, `DuelPrompt.Layout()`, accept/decline, Escape declines, closes when the invite ends.
  - `UI/AzeCaughtOptions.lua` (changed): "Companion duels" section, "Duel invites: on/off".
  - `UI/DuelDev.lua` (changed): uses `Duels.LocalSeat()` and a "*" prompt handler for its chat lines.
  - TOCs, `Locales/deDE.lua`, `tests/test_duel_session.lua` (CanInvite), `tests/test_load.lua` (layouts, prompt, button).
- Data shape change: local option `db.ui.duels.allow` (boolean, absent = on), normalized by `Duels.Settings()`. No schema bump.
- Message shape change: none (uses 091).

## Tasks
- [x] T1 (S): `DuelSession.CanInvite(facts)` -> `true` or reason. Verify: test "can invite" table (each fact off once).
- [x] T2 (M): `Api.PlayerFacts`; range read guarded out of combat. Verify: READ-ONLY + in-game step 1.
- [x] T3 (M): the button on the nameplate with the target-frame fallback; hide rules. Verify: in-game steps 1-3.
- [x] T4 (M): the accept prompt with countdown and Escape. Verify: in-game step 4 (`/ggd duel loop in`: the loopback bot invites me; 091 R12).
- [x] T5 (S): option + store default + locale. Verify: test_store_and_locale passes; in-game step 5.
- [x] T6 (S): layouts + overlap test, badges, prompt icons; icon paths in verify.md. Verify: test_load "duel invite and prompt do not overlap"; in-game screenshots with friendly plates on and off, scale 1.0 and smallest.

## Review Focus
1. RF1: friendly nameplates off (default for many players) -> the target-frame button still works. Pinned by: T3
2. RF2: entering combat while the button is shown -> hidden at once, no range call in combat (blocked by the client). Pinned by: T2/T3
3. RF3: target is a guild member on the opposite faction / in a party in an instance -> no button. Pinned by: T1
4. RF4: a nameplate frame reused for another unit -> the button follows the unit, never left on a stranger's plate. Pinned by: T3
5. RF5: prompt open and the inviter cancels/disconnects -> prompt closes with "expired". Pinned by: T4

## Cross-cutting checklist
- [x] UI layout: `docs/ui-rules.md` (no overlap: layout rects + overlap test per state; icons first, text in tooltips).
- [x] Protocol: none beyond 091.
- [x] Stored data: optional local option key, no schema bump; sanitize on load.
- [x] Trust model: the inviter's name is escaped in the prompt (`Model`).
- [x] Localization: prompt and tooltip texts in deDE.
- [x] Load order: UI/DuelInvite.lua and UI/DuelPrompt.lua after ChallengeBanner (they need Events, Duels, DuelSession, UIHelpers).
- [x] Packaging: n/a.
- [x] Tests: CanInvite table test.
- [x] Docs: doc.md; README (how to start a duel) and CHANGELOG with 094 (nothing playable before the battle view).

## Decisions
- 2026-12-09: button next to the name on the targeted member's nameplate (user); target-frame fallback because friendly plates are often off (design).
- 2026-12-09: no duels inside instances/battlegrounds (default; plate and range reads are restricted there).
- 2026-12-09: user: invite range 28 yd (the catch range).

- 2026-12-09: user (UI questions): out of range / in combat: the button is shown greyed with the reason in the tooltip.
- 2026-12-09: user (UI questions): the invite prompt is a top-centre popup with a sound.
- 2026-12-10: one option key `caught.duelAllow` (the design listed two); version and companion count read from the
  member's record; range re-check every 0.5 s; refusal texts and the prompt sound fixed (R1, R3, R4).
- 2026-12-10: user: clean UI is a priority: nothing may overlap, not even a little; icons first, text in tooltips (`docs/ui-rules.md`). Invite button badges and an icon prompt (R7).

- 2026-12-10: the option is account-wide `db.ui.duels.allow` (like the other options pages' settings), not the
  per-character `caught.duelAllow`; the button lives in `UI/DuelInvite.lua` (a frame, and Events loads last of
  Core/Game); the button anchors LEFT to the plate's (or target frame's) RIGHT + 4 px, since a plate cannot be measured.
- 2026-12-10: in combat the button greys (R1b, user) rather than hiding (RF2 wording); RF2's real point, no range read in
  combat, holds.

## Open questions
- none (answered 2026-12-09)
