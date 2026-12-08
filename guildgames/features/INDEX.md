# Features

One row per feature. Status: planned, in-progress, verifying, done, abandoned. Workflow: .claude/skills/feature-workflow/SKILL.md

| ID | Feature | Status | Version | Commits | Folder |
|---|---|---|---|---|---|
| 014 | Guild game base (coin flip) | done | 0.6.0 in TalentShare, GuildGames 0.1.0 | - | [014-guild-game-base](014-guild-game-base/spec.md) |
| 018 | AZEcaught (catch and raise a companion) | done | GuildGames 0.2.0 (protocol 1.1, schema 2) | - | [018-azecaught](018-azecaught/spec.md) |
| 019 | Code structure like TalentShare | done | GuildGames 0.2.0 | 32953c8..b2fa241 | [019-code-structure-like-talentshare](019-code-structure-like-talentshare/spec.md) |
| 020 | Companion arena (async auto battles, training, wagers, side bets) | done | GuildGames 0.3.0 (protocol 1.2, schema 2), unreleased | - | [020-companion-arena](020-companion-arena/spec.md) |
| 021 | Comment audit and reduction (all addons) | done | none (tooling) | 14e9558..HEAD | [021-comment-audit-and-reduction](021-comment-audit-and-reduction/spec.md) |
| 030 | Compact pet view (minimal window: round pet, ring gauges, no text) | done | GuildGames 0.5.0 (protocol 1.2, schema 2) | e1b5237 | [030-compact-pet-view](030-compact-pet-view/spec.md) |
| 031 | Catch limits: dungeons (overlay + chat), 28 yd range, not tagged by others | done | GuildGames 0.6.0 (protocol 1.3, schema 2) | - | [031-catch-refused-in-dungeons](031-catch-refused-in-dungeons/spec.md) |
| 032 | Arena: watch to reveal the result, counter offers | abandoned (reworked by 038, 041) | GuildGames 0.6.0 (protocol 1.3, schema 2) | - | [032-arena-watch-to-reveal-and-counter-offers](032-arena-watch-to-reveal-and-counter-offers/spec.md) |
| 033 | Fighter block in the Companion view (training icons, clickable need bars) | done | GuildGames 0.7.0 (protocol 1.3, schema 2) | - | [033-fighter-block-in-the-companion-view-training-icons-clickable-need-bars](033-fighter-block-in-the-companion-view-training-icons-clickable-need-bars/spec.md) |
| 034 | Shop and inventory: catch items (Delicious Meat, Magic Traps) | done (trap report -> bug B001) | GuildGames 0.8.0 (protocol 1.3, schema 2) | - | [034-shop-and-inventory-catch-items-delicious-meat-magic-trap](034-shop-and-inventory-catch-items-delicious-meat-magic-trap/spec.md) |
| 035 | Pet runner game (Companion Dash) and pet in Survivor | done | GuildGames 0.9.0 (protocol 1.4, schema 2) | - | [035-pet-runner-game-and-pet-in-survivor](035-pet-runner-game-and-pet-in-survivor/spec.md) |
| 036 | Item batch: catch charms, care items, arena buffs, minigame items | done | GuildGames 0.10.0 (protocol 1.5, schema 2) | - | [036-item-batch-catch-charms-care-items-arena-buffs-minigame-items](036-item-batch-catch-charms-care-items-arena-buffs-minigame-items/spec.md) |
| 037 | Companion roster (every catch its own companion, one active, frozen needs) | done | GuildGames 0.11.0 (protocol 1.6, schema 3) | - | [037-companion-roster-every-catch-its-own-companion-one-active-frozen-needs](037-companion-roster-every-catch-its-own-companion-one-active-frozen-needs/spec.md) |
| 038 | Team arena fights (3 vs 3, defender picks in a dialog, same version required) | done | GuildGames 0.11.0 (protocol 1.6, schema 3) | - | [038-team-arena-fights-3-vs-3-defender-picks-in-a-dialog-same-version-required](038-team-arena-fights-3-vs-3-defender-picks-in-a-dialog-same-version-required/spec.md) |
| 039 | Rope needs a fight instead of range (no blocked calls in combat), icon hides on death and after a failed throw | done | GuildGames 0.11.1 (protocol 1.6, schema 3) | - | [039-rope-needs-a-fight-instead-of-range-no-blocked-calls-in-combat-icon-hides-on-death-and-after-a-failed-throw](039-rope-needs-a-fight-instead-of-range-no-blocked-calls-in-combat-icon-hides-on-death-and-after-a-failed-throw/spec.md) |
| 040 | Roster move survives early journal lines, restore codes for lost companions | done | GuildGames 0.11.2, command dev-only in 0.11.3 (protocol 1.6, schema 3) | ed8fff1, 2c3631b | [040-roster-move-survives-early-journal-lines-restore-codes-for-lost-companions](040-roster-move-survives-early-journal-lines-restore-codes-for-lost-companions/spec.md) |
| 041 | Fight requests in the Fights view (member dropdown, own wagers, pooled guild bets) | done | GuildGames 0.12.0 (protocol 1.7, schema 3) | - | [041-fight-requests-in-the-fights-view-member-dropdown-own-wagers-pooled-guild-bets](041-fight-requests-in-the-fights-view-member-dropdown-own-wagers-pooled-guild-bets/spec.md) |
| 042 | Companion nicknames and catch origin (nickname per companion, shown in fights with the species on hover; where and when caught, local) | done | GuildGames 0.12.0 (protocol 1.7, schema 3) | - | [042-companion-nicknames](042-companion-nicknames/spec.md) |
| 043 | Survivor and Companion Dash polish (models fit their box, target dropdown, icon start, framed stats) | done (big creature cut-off -> bug B002) | GuildGames 0.13.0 (protocol 1.8, schema 3) | - | [043-survivor-and-dash-polish](043-survivor-and-dash-polish/spec.md) |
| 051 | Daily casino win cap and smaller Survivor payouts | done | GuildGames 0.14.0 (protocol 1.9, schema 3) | - | [051-daily-casino-win-cap-and-smaller-survivor-payouts](051-daily-casino-win-cap-and-smaller-survivor-payouts/spec.md) |
| 052 | Member builds button (live build and record version, one viewer) | done | GuildGames 0.14.0 (protocol 1.9, schema 3) | - | [052-member-builds-button-live-build-and-record-version-one-viewer](052-member-builds-button-live-build-and-record-version-one-viewer/spec.md) |
| 053 | Sleeping interrupts a running training | done | GuildGames 0.15.0 (protocol 1.9, schema 3) | - | [053-sleeping-interrupts-a-running-training](053-sleeping-interrupts-a-running-training/spec.md) |
| 056 | Survivor Dash (lane runner from behind) | verifying (in-game check next) | 0.17.0 (protocol 1.10; released 2026-11-29) | - | [056-survivor-dash-lane-runner-from-behind](056-survivor-dash-lane-runner-from-behind/spec.md) |
| 057 | Shared model view | done | GuildGames 0.16.1 (protocol 1.9, schema 3) | fb087df | [057-shared-model-view](057-shared-model-view/spec.md) |
| 058 | Final Trap | done | GuildGames 0.18.0 (protocol 1.10, schema 3) | 862c52d | [058-final-trap](058-final-trap/spec.md) |
| 059 | TLevel in team setup and caught list | verifying (in-game check next) | 1.0.0 (UI only) | - | [059-tlevel-in-team-setup-and-caught-list](059-tlevel-in-team-setup-and-caught-list/spec.md) |
| 060 | Saved data per character | done | GuildGames 0.19.0 (protocol 1.10, schema 4) | e6865a5 | [060-saved-data-per-character](060-saved-data-per-character/spec.md) |
| 066 | Guild-only sync | verifying | 1.0.0 (protocol 2.0, hard cut; released 2026-12-03) | - | [066-guild-only-sync](066-guild-only-sync/spec.md) |
| 071 | AzeCoin and guild game boards | verifying | 1.1.0 | - | [071-azecoin-and-guild-game-boards](071-azecoin-and-guild-game-boards/spec.md) |
| 076 | Window stays open across reloads and loading screens | verifying | 1.2.0 (UI only) | 272b14b | [076-window-stays-open-across-reloads-and-loading-screens](076-window-stays-open-across-reloads-and-loading-screens/spec.md) |
| 077 | Gentler Survivor frenzy (and gentler late Dash runs) | verifying | 1.2.0 (balance only) | f5e1a4e | [077-gentler-survivor-frenzy](077-gentler-survivor-frenzy/spec.md) |
| 078 | World event challenges (weekly tasks and active challenge) | verifying | 1.3.0 (protocol 2.2, schema unchanged; validation continues on live) | 8ae50e8 | [078-world-event-challenges-weekly-tasks-and-active-challenge](078-world-event-challenges-weekly-tasks-and-active-challenge/spec.md) |
| 080 | Challenge probe evaluation and cleanup | done | 1.3.0 (dev-only probe removed) | 8ae50e8 | [080-challenge-probe-evaluation-and-cleanup](080-challenge-probe-evaluation-and-cleanup/spec.md) |
| 083 | Challenges in-game validation and release gate | done | 1.3.0 (dev-only helpers, release gate test) | 8ae50e8 | [083-challenges-in-game-validation-and-release-gate](083-challenges-in-game-validation-and-release-gate/spec.md) |
| 086 | Endtrap (catch in dungeons) | in-progress (dungeon data run next) | next minor (items local) | - | [086-endtrap-catch-in-dungeons](086-endtrap-catch-in-dungeons/spec.md) |
| 087 | Catch chance by kill speed | verifying (in-game pass, commit next) | - | - | [087-catch-chance-by-kill-speed](087-catch-chance-by-kill-speed/spec.md) |
| 088 | Perfect circle weekly task | verifying (25 yd recheck in game) | next minor (pool shift from 2026-W53) | - | [088-perfect-circle-weekly-task](088-perfect-circle-weekly-task/spec.md) |
