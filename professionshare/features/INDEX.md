# Features

One row per feature. Status: planned, in-progress, verifying, done, abandoned. Workflow: .claude/skills/feature-workflow/SKILL.md
"verifying" = built and proven OFFLINE, in-game checklist in the feature's `verify.md` still open. Releases: v0.3.0, v0.3.1, v0.3.2 (tags on GitHub); 0.2.0 was never released alone.

| ID | Feature | Status | Version | Commits | Folder |
|---|---|---|---|---|---|
| 001 | Dev live coexistence | done (obsolete) | 0.3.0 (build flag: 0.3.1) | ede5a33, 91b5f67 | [001-dev-live-coexistence](001-dev-live-coexistence/spec.md) |
| 002 | Localization layer | done | 0.3.0 | abdb5c3, 9ad54bd | [002-localization-layer](002-localization-layer/spec.md) |
| 003 | Auto profession scan | abandoned (see 005) | - | 6e660a1, 34049a3, 38b7798 (removed in fca0b5a) | [003-auto-profession-scan](003-auto-profession-scan/spec.md) |
| 004 | Clean command | done (obsolete) | 0.3.0 | b9534c6 | [004-clean-command](004-clean-command/spec.md) |
| 005 | Profession scan buttons | done (obsolete) | 0.3.0 | fca0b5a, be8b731, c9e7a52, 475765f | [005-profession-scan-buttons](005-profession-scan-buttons/spec.md) |
| 006 | Hardening and version compatibility | done | 0.3.0 (protocol 2.0, schema 2), fixes 0.3.1, 0.3.2 | fc21757, 9b76d90, d43333b, 91b5f67, 5261868 | [006-hardening-and-version-compatibility](006-hardening-and-version-compatibility/spec.md) |
| 007 | Recipe items board | done | 0.4.0 (protocol 2.1, schema 3) | 61eff86 | [007-recipe-items-board](007-recipe-items-board/spec.md) |
| 008 | Sync diagnostics and name/retry fixes | done | 0.4.2 (protocol 2.2, schema 3) | - | [008-sync-diagnostics](008-sync-diagnostics/spec.md) |
| 009 | Craft and whisper from lists | done | 0.5.0 (UI only) | - | [009-craft-and-whisper-from-lists](009-craft-and-whisper-from-lists/spec.md) |
| 010 | Order notifications | done | 0.5.0 (UI + local settings) | - | [010-order-notifications](010-order-notifications/spec.md) |
| 011 | Item categories and text search | done | 0.5.0 (UI + local cache) | - | [011-item-categories-and-text-search](011-item-categories-and-text-search/spec.md) |
| 012 | Helper consolidation | done | next (internal refactor) | - | [012-helper-consolidation](012-helper-consolidation/spec.md) |
| 013 | Naming types and logging overhaul | done | next (internal refactor) | - | [013-naming-types-and-logging-overhaul](013-naming-types-and-logging-overhaul/spec.md) |
| 014 | Guild game base (coin flip) | moved to GuildGames by 015 (tracked in `guildgames/features/014-guild-game-base`) | 0.6.0 (protocol 2.3, schema 4) | - | [014-guild-game-base](014-guild-game-base/spec.md) |
| 015 | Games extraction and shared sync library | done | 0.7.0 (protocol 2.3, schema 5); GuildGames 0.1.0; LibGuildSync-1.0 minor 1 | d9e0ea0 | [015-games-extraction-and-shared-sync-library](015-games-extraction-and-shared-sync-library/spec.md) |
| 016 | Recipe table columns and resizable window | done | 0.7.0 (UI + local settings) | d9e0ea0 | [016-recipe-table-columns-and-resizable-window](016-recipe-table-columns-and-resizable-window/spec.md) |
| 017 | Enchant effect text | done | 0.7.2, fix 0.7.3 (UI only) | 91a9da0 | [017-enchant-effect-text](017-enchant-effect-text/spec.md) |
| 022 | Misc items tab with keys | done (portrait icon -> 054) | 1.2.0 (protocol 2.4, schema 6) | release commit 1.2.0 | [022-misc-items-tab-with-keys](022-misc-items-tab-with-keys/spec.md) |
| 023 | Send backlog and offline whispers | done | ProfessionShare 1.2.1, GuildGames 0.4.1, LibGuildSync MINOR 5 | release commit | [023-send-backlog-and-offline-whispers](023-send-backlog-and-offline-whispers/spec.md) |
| 024 | Feedback tab and hidden debug tab | done | 1.3.0 (protocol 2.5, schema 7) | release commit 1.3.0 | [024-feedback-tab-and-hidden-debug-tab](024-feedback-tab-and-hidden-debug-tab/spec.md) |
| 025 | Reputation list with faction hints | done | 1.4.0 unreleased (protocol 2.6, schema 8) | feat commit (reputation list) | [025-reputation-list-with-faction-hints](025-reputation-list-with-faction-hints/spec.md) |
| 026 | Debug fake data menu and recipe probe | done | 1.4.0 unreleased (dev tools; protocol and schema unchanged) | feat commit (recipe drops) | [026-debug-fake-data-menu-and-recipe-probe](026-debug-fake-data-menu-and-recipe-probe/spec.md) |
| 027 | Recipe drop alerts | done | 1.4.0 unreleased (protocol 2.7, schema 8) | feat commit (recipe drops) | [027-recipe-drop-alerts](027-recipe-drop-alerts/spec.md) |
| 028 | Craft cooldowns grid | done (UX report -> bug B003) | 1.4.0 unreleased (protocol 2.8, schema 9) | - | [028-craft-cooldowns-grid](028-craft-cooldowns-grid/spec.md) |
| 029 | Grouped settings page | done | 1.4.0 unreleased (UI + local settings) | feat commit (recipe drops) | [029-grouped-settings-page](029-grouped-settings-page/spec.md) |
| 044 | Auctionator buy list from orders | done | 1.5.0 (UI + local setting; protocol and schema unchanged) | release commit 1.5.0 | [044-auctionator-buy-list-from-orders](044-auctionator-buy-list-from-orders/spec.md) |
| 045 | Mail order items | done | 1.5.0 (UI + local data `mailQueue`; protocol and schema unchanged) | release commit 1.5.0 | [045-mail-order-items](045-mail-order-items/spec.md) |
| 046 | Order row actions and mailbox queue list | done | 1.5.0 (UI + local settings; protocol and schema unchanged) | release commit 1.5.0 | [046-order-row-actions-and-mailbox-queue-list](046-order-row-actions-and-mailbox-queue-list/spec.md) |
| 047 | Notification scope dropdown and profession level scope | done | 1.6.0 (UI + local setting) | release commit 1.6.0 | [047-notification-scope-dropdown-and-profession-level-scope](047-notification-scope-dropdown-and-profession-level-scope/spec.md) |
| 048 | Order detail window with chat and history | done | 1.6.0 (protocol 2.9, schema unchanged) | release commit 1.6.0 | [048-order-detail-window-with-chat-and-history](048-order-detail-window-with-chat-and-history/spec.md) |
| 049 | Order mail status and history | done | 1.7.0 (protocol 2.10, schema unchanged) | release commit 1.7.0 | [049-order-mail-status-and-history](049-order-mail-status-and-history/spec.md) |
| 050 | Mail tag and pickup tracking | done | 1.8.0 (protocol 2.11, schema unchanged) | release commit 1.8.0 | [050-mail-tag-and-pickup-tracking](050-mail-tag-and-pickup-tracking/spec.md) |
| 054 | Party and raid portrait key icon | planned | - | - | [054-party-and-raid-portrait-key-icon](054-party-and-raid-portrait-key-icon/spec.md) |
| 055 | Click path gaps | verifying | 1.9.0 (UI only; mail actions of its order window action row removed again by 061) | - | [055-click-path-gaps](055-click-path-gaps/spec.md) |
| 061 | Mailbox order panel | verifying | 1.9.0 (UI + local data; protocol and schema unchanged) | - | [061-mailbox-order-panel](061-mailbox-order-panel/spec.md) |
| 062 | Reagent tree in mail compose | verifying | 1.10.0 (UI only; protocol and schema unchanged) | - | [062-reagent-tree-in-mail-compose](062-reagent-tree-in-mail-compose/spec.md) |
| 063 | Mail panel inline compose and scroll lists | verifying | 1.10.0 (UI only) | - | [063-mail-panel-inline-compose-and-scroll-lists](063-mail-panel-inline-compose-and-scroll-lists/spec.md) |
| 064 | Auctionator prices in mail compose | verifying | 1.10.0 (UI only, optional Auctionator) | - | [064-auctionator-prices-in-mail-compose](064-auctionator-prices-in-mail-compose/spec.md) |
| 065 | Guild-only sync and sync status button | verifying | 2.0.0 (protocol 3.0, hard cut; released 2026-12-03) | - | [065-guild-only-sync-and-sync-status-button](065-guild-only-sync-and-sync-status-button/spec.md) |
| 067 | Whisper cleanup run | verifying | after 065 and guildgames 066 (no protocol change) | - | [067-whisper-cleanup-run](067-whisper-cleanup-run/spec.md) |
| 068 | Reagent cost tree in the Recipes tab | verifying | 2.0.0 (UI only; protocol and schema unchanged) | - | [068-reagent-cost-tree-in-the-recipes-tab](068-reagent-cost-tree-in-the-recipes-tab/spec.md) |
| 069 | Recipe discovery | done | 2.1.0 (protocol 3.1, schema unchanged; rest accepted by the user, see verify.md) | 6e37f39 | [069-recipe-discovery](069-recipe-discovery/spec.md) |
| 070 | Recipe sources in the detail panel and drop sources | verifying | 2.2.0 (protocol 3.2, schema unchanged; in-game rows open, released on request) | - | [070-recipe-sources-in-the-detail-panel-and-drop-sources](070-recipe-sources-in-the-detail-panel-and-drop-sources/spec.md) |
| 072 | Guild profession levels table | done | 2.3.0 (UI only; protocol and schema unchanged) | - | [072-guild-profession-levels-table](072-guild-profession-levels-table/spec.md) |
| 073 | Trainers table | done | 2.3.0 (UI only; protocol and schema unchanged; bug B012 fixed before release) | - | [073-trainers-table](073-trainers-table/spec.md) |
| 074 | Opt-in data sharing and privacy settings | verifying | 2.4.0 (protocol and schema unchanged; in-game rows partly open) | - | [074-opt-in-data-sharing-and-privacy-settings](074-opt-in-data-sharing-and-privacy-settings/spec.md) |
| 075 | Craft cost and flip columns | verifying | 2.5.0 (UI only; protocol and schema unchanged) | - | [075-craft-cost-and-flip-columns](075-craft-cost-and-flip-columns/spec.md) |
| 079 | Tolerant record checks | verifying | 2.5.4 (protocol 3.2 and schema unchanged; receive side only; two-client check open) | - | [079-tolerant-record-checks](079-tolerant-record-checks/spec.md) |
| 084 | Lockbox sending to rogues | verifying | 2.6.0 (protocol 3.3 additive, schema 10) | - | [084-lockbox-sending-to-rogues](084-lockbox-sending-to-rogues/spec.md) |
| 089 | Lockboxes: unlock and send back | verifying | 2.7.0 (protocol 3.3 and schema 10 unchanged; replaces 084 opening; in-game checks open) | - | [089-lockboxes-unlock-and-send-back](089-lockboxes-unlock-and-send-back/spec.md) |
| 099 | Lockboxes at the mailbox off by default (order mails separate) | verifying | 2.8.0 (UI only; protocol and schema unchanged) | - | [099-mailbox-panel-off-by-default](099-mailbox-panel-off-by-default/spec.md) |
| 125 | Player filter in the Recipes tab | verifying | 2.9.0 (UI only; protocol and schema unchanged; in-game check open) | cfcaa59 | [125-player-filter-in-the-recipes-tab](125-player-filter-in-the-recipes-tab/spec.md) |
| 131 | Modifier clicks on recipes and items | verifying | 2.10.0 (UI only; protocol and schema unchanged; in-game checks open) | f059914 | [131-modifier-clicks-on-recipes-and-items](131-modifier-clicks-on-recipes-and-items/spec.md) |
| 132 | Buy list from the recipe overview | verifying | 2.10.0 (UI + local setting; protocol and schema unchanged; in-game checks open) | f059914 | [132-buy-list-from-the-recipe-overview](132-buy-list-from-the-recipe-overview/spec.md) |
| 133 | Window side flaps with icons | done | 2.11.0 (UI only; protocol and schema unchanged; user sign-off in game) | 4207548 | [133-window-side-flaps-with-icons](133-window-side-flaps-with-icons/spec.md) |
| 134 | Change log history window | done | 2.11.0 (UI only; protocol and schema unchanged; user sign-off in game) | 4207548 | [134-change-log-history-window](134-change-log-history-window/spec.md) |
| 135 | Profession buttons below the recipe table | done | 2.11.0 (UI only; protocol and schema unchanged; user sign-off in game) | 4207548 | [135-profession-buttons-below-the-recipe-table](135-profession-buttons-below-the-recipe-table/spec.md) |
| 136 | Recipes filter bar: search first, profession multiselect | done | 2.11.0 (UI only; protocol and schema unchanged; user sign-off in game) | 4207548 | [136-recipes-filter-bar-search-first-profession-multiselect](136-recipes-filter-bar-search-first-profession-multiselect/spec.md) |
| 137 | Request icon in the recipe detail panel | done | 2.11.0 (UI only; protocol and schema unchanged; user sign-off in game) | 4207548 | [137-request-icon-in-the-recipe-detail-panel](137-request-icon-in-the-recipe-detail-panel/spec.md) |
| 173 | Special quests (pre-BiS quest lines) | verifying | 2.12.0 beta (protocol 3.4 additive, schema 11) | 40234aa | [173-special-quests-pre-bis-quest-lines](173-special-quests-pre-bis-quest-lines/spec.md) |
| 175 | Item sources: drops, trainers and vendors | verifying | 2.13.0 (protocol 3.5 additive, schema 12) | b095b41 | [175-item-sources-drops-trainers-and-vendors](175-item-sources-drops-trainers-and-vendors/spec.md) |
| 176 | Quest data check against the game | verifying | 2.14.0 (schema 13 additive, protocol unchanged; real quest screens open) | 2059823 | [176-quest-data-check-against-the-game](176-quest-data-check-against-the-game/spec.md) |
| 177 | Quest places on the map and manual done tick | verifying | 2.15.0 | b03c2fd | [177-quest-places-on-the-map-and-manual-done-tick](177-quest-places-on-the-map-and-manual-done-tick/spec.md) |
| 178 | Quest item loot places on the map | verifying | 2.16.0 | fee0888 | [178-quest-item-loot-places-on-the-map](178-quest-item-loot-places-on-the-map/spec.md) |
| 194 | Tracking switch for loot and quest records | verifying | unreleased (protocol and schema unchanged) | - | [194-tracking-switch-for-loot-and-quest-records](194-tracking-switch-for-loot-and-quest-records/spec.md) |
