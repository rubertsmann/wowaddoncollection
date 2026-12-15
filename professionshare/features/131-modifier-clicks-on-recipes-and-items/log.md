# 131 Modifier clicks on recipes and items: log

Append only. Newest entry at the bottom. The last entry must say what to do next.
Format: `## <YYYY-MM-DD HH:MM> | <PLAN|DECISION|BUILD|TEST|VERIFY|DOC|DEVIATION|BLOCKED|DONE|NOTE> | <short title>` then Did / Result / Evidence / Next.

## 2026-12-15 17:25 | PLAN | Feature created
- Did: scaffolded `features/131-modifier-clicks-on-recipes-and-items/` from the templates
- Result: spec.md is empty
- Evidence: n/a
- Next: fill in spec.md (goal, requirements, design, tasks, cross-cutting checklist)

## 2026-12-15 17:25 | PLAN | Spec filled: surveyed recipe/item displays
- Did: surveyed every recipe/item display (S1-S9: Recipes tab rows, detail icon/title, reagent tree, Orders rows, Available tab, Order window, Mail compose, Lockbox panel, Cooldown grid); wrote requirements R1-R8, tasks T1-T8, review focus RF1-RF5 in spec.md
- Result: plan only, no code; client-frame rows of the pasted list (bags/mail/vendor/trade) recorded as non-goals
- Evidence: spec.md
- Next: user answers Q1/Q2 in spec.md; then T1 in-game probe of the chat/AH/DressUp APIs on 16001

## 2026-12-15 17:33 | DECISION | Defaults chosen by the user
- Did: user: "you decide on the behaviour use the default"; recorded in spec.md Decisions: all surfaces S1-S9, Shift on a player name = chat insert else /who, unreceived Shift clicks swallowed, modifiers via IsModifiedClick
- Result: open questions Q1/Q2 closed; Q3 (AH box on 16001) handled for both variants in code
- Evidence: spec.md Decisions
- Next: build

## 2026-12-15 17:33 | BUILD | T2-T7 modified clicks on every recipe/item/player display
- Did: new `Core/View/ClickAction.lua` (pure decision, WhoQuery, SearchText) + `tests/test_click_action.lua`; Api wrappers in `Core/Game/Api.lua` (ClickModifiers, ActiveChatBox, InsertIntoChat, AuctionSearchShown, FillAuctionSearch, IsEquippable, DressUp, SendWho); new `UI/ItemClicks.lua`; `UI/Table.lua` EnableModifiedClicks/ModifiedRowClick; wired `UI/Window.lua` (recipe rows, detail icon/title button, reagent lines, order rows, offers/keys/found rows, whisper() player names, tooltip hints), `UI/OrderWindow.lua` icon button, `UI/MailCompose.lua` lines, `UI/LockboxPanel.lua` buttons and slots, `UI/CooldownGrid.lua` tiles; deDE strings; both TOCs; tests/run.lua harness list
- Result: offline green; deployed to the dev copy
- Evidence: `luajit tests/run.lua` -> 640 passed, 0 failed; `deploy.py professionshare` -> "ProfessionShare-Dev: 91 files, 11 written, 0 removed"
- Next: user runs verify.md in-game checklist (game RESTART needed: TOC changed); then T1 api-findings note and T8 docs

## 2026-12-15 17:45 | DOC | T8 docs, release 2.10.0
- Did: doc.md, README (Shift / Ctrl clicks), CHANGELOG 2.10.0, docs/status.md, RELEASE_NOTES; released together with 132 on the user's request
- Result: status verifying; T1 (api-findings after the in-game check) still open
- Evidence: `luajit tests/run.lua` -> 647 passed, 0 failed
- Next: user runs the in-game checklist in verify.md (game restart: TOC changed); then T1 note in docs/api-findings.md
