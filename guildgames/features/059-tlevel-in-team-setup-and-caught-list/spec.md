# 059 TLevel in team setup and caught list: spec

- Status: verifying
- Created: 2026-11-29
- Target version: next GuildGames release
- Owner: claude
- Links: [log](log.md) | [verify](verify.md) | [doc](doc.md)

## Goal
Show each companion's TLevel (NPC level + rarity + hearts) where the player picks a team and in the caught list, instead of the ability and the plain NPC level.

## Requirements
- R1: Team setup roster rows (`UI/TeamDialog.lua` fillRosterRow) show `Lv<arena level> TLevel <n> atk/def/spd/vit`; the ability name is no longer in the row.
- R2: Caught list rows (Companion view, section "caught") show `A<arena level>` then the training icon and the TLevel, instead of the NPC level.
- R3: The TLevel is `AzeCaught.CompanionLevel(companion)`, the same value as the ranking and the guild panel.

## Non-goals
- The fight cards (`TeamDialog` card info line and `CardText`) keep the ability: it matters in the fight preview.
- The "seen" section keeps the NPC level (seen NPCs have no hearts).
- Tooltips unchanged (they already show level, rarity, hearts).

## Design
- Files touched: `Core/View/Model.lua` (changed: roster row gets `tlevel`), `UI/AzeCaughtPanel.lua` (changed: row text, `tlevel` inline icon), `UI/TeamDialog.lua` (changed: roster row text via `FitText`).
- Data shape change: none (Fighter `tl` exists since protocol 1.8; `tlevel` is a view-row field only).
- Message shape change: none.

## Tasks
- [x] T1 (S): `Model.BuildRosterRows` adds `tlevel`. Verify: test_nickname "roster rows: ..." asserts it.
- [x] T2 (S): caught row shows the TLevel. Verify: in game.
- [x] T3 (S): team roster row shows the TLevel instead of the ability, text fitted to the 130 px column. Verify: in game.

## Review Focus
1. RF1: long localized label ("TStufe") plus four 2-3 digit stats in a 130 px column -> text shrinks (FitText, min 0.8) instead of being cut. Pinned by: T3, in game.
2. RF2: caught row column is 60 px: `A12 [icon]35` must fit. Pinned by: T2, in game.

## Cross-cutting checklist
- [x] Protocol: unchanged (display only, `tl` already sent).
- [x] Stored data: unchanged.
- [x] Trust model: n/a, own companions only.
- [x] Localization: reuses `Text["TLevel"]` and `Text["Lv"]` (deDE present).
- [x] Load order: n/a, no new file.
- [x] Packaging: n/a.
- [x] Tests: assertion added to `tests/test_nickname.lua`.
- [x] Docs: CHANGELOG, doc.md.

## Decisions
- 2026-11-29: "team setup" = the roster list the player picks from; the fight cards keep the ability (scope kept to what was asked). Number-only TLevel with the training icon in the caught row, because the column is 60 px.

## Open questions
- Should the fight cards also show the TLevel instead of the ability? (needs: user)
