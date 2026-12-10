# Companion duels: invite at a guild member's nameplate

Status: draft (with 093-094 for players) | Since version: 1.5.0 (planned) | Spec: [spec](spec.md) | Verification: [verify](verify.md)

## What it does
Target a guild member near you and a crossed-swords icon appears right of their nameplate (or right of the target
frame when friendly nameplates are off). Click it to challenge them to a companion duel; they get a small prompt at
the top of the screen with a sound and 30 seconds to accept or decline.

## How to use
- UI: target a guild member, click the duel icon. Greyed icon: a badge says why (offline, combat, out of range, other
  version, no companions); the tooltip has the sentence. The invited player clicks ✓ or ✗ (Escape declines).
- Options: Options > AddOns > GuildGames AZEcaught > Companion duels: "Duel invites: on/off" (off declines every invite).
- Dev build: `/ggd duel loop in` shows the prompt for a bot's invite.

## How it works
- Data (SavedVariables): `db.ui.duels.allow` (account-wide, absent = on).
- Messages: none new (091's `DUEL inv`/`acc`/`dec`).
- Modules: `DuelSession.CanInvite` (pure rules), `Api.PlayerFacts` (client reads; range only out of combat),
  `UI/DuelInvite.lua` (button), `UI/DuelPrompt.lua` (prompt), `Duels.LocalSeat` / `Duels.AddPromptHandler` (my seat's
  prompts go to the screen that handles the need).

## Localization
Tooltips, the prompt's tooltip, refusal lines and the option labels are in deDE. The inviter's name is escaped.

## Limits and known issues
- After ✓ the team pick has no window yet (093); the dev build picks in chat (`/ggd duel pick`), the live build would
  time out after 90 s. Duels ship to players with 093/094.
- The button cannot measure the nameplate, so it sits right of the plate frame, not exactly 4 px from the name text.
- No inviting inside instances or battlegrounds.

## Changelog line
- With 094.
