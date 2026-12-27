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
| 086 | Endtrap (catch in dungeons) | abandoned (shelved: no creature identity in instances; probe kept) | - | - | [086-endtrap-catch-in-dungeons](086-endtrap-catch-in-dungeons/spec.md) |
| 087 | Catch chance by kill speed | done | 1.4.0 | abd5b1e | [087-catch-chance-by-kill-speed](087-catch-chance-by-kill-speed/spec.md) |
| 088 | Perfect circle weekly task | done | 1.4.0 | abd5b1e | [088-perfect-circle-weekly-task](088-perfect-circle-weekly-task/spec.md) |
| 090 | Companion duels: rules engine and modular moves | done (in-game with 094) | 1.5.0 | f242ae3 | [090-companion-duels-rules-engine-and-modular-moves](090-companion-duels-rules-engine-and-modular-moves/spec.md) |
| 091 | Companion duels: live turn protocol | done (in-game: watch; rest accepted) | 1.5.0 (protocol 2.3) | f242ae3 | [091-companion-duels-live-turn-protocol](091-companion-duels-live-turn-protocol/spec.md) |
| 092 | Companion duels: invite at a guild member's nameplate | done (in-game: prompt via loop; rest accepted) | 1.5.0 | f242ae3 | [092-companion-duels-invite-at-a-guild-member-s-nameplate](092-companion-duels-invite-at-a-guild-member-s-nameplate/spec.md) |
| 093 | Companion duels: team pick of up to six | done (in-game QA run; P6 accepted) | 1.5.0 | f242ae3 | [093-companion-duels-team-pick-of-up-to-six](093-companion-duels-team-pick-of-up-to-six/spec.md) |
| 094 | Companion duels: battle view | done (in-game QA run; two-member duel accepted open) | 1.5.0 | f242ae3 | [094-companion-duels-battle-view](094-companion-duels-battle-view/spec.md) |
| 095 | Companion duels: battle items | done (in-game QA run) | 1.5.0 | f242ae3 | [095-companion-duels-battle-items](095-companion-duels-battle-items/spec.md) |
| 096 | Companion duels: 100 abilities catalog | done (in-game QA run; mirror balance accepted open) | 1.5.0 | f242ae3 | [096-companion-duels-100-abilities-catalog](096-companion-duels-100-abilities-catalog/spec.md) |
| 097 | Companion duels: spellbooks from weekly tasks | done (in-game QA run; 6-7 accepted open) | 1.5.0 | f242ae3 | [097-companion-duels-spellbooks-from-weekly-tasks](097-companion-duels-spellbooks-from-weekly-tasks/spec.md) |
| 098 | Companion duels: daily rotating spellbook shop | done (in-game QA run; 4-5 accepted open) | 1.5.0 | f242ae3 | [098-companion-duels-daily-rotating-spellbook-shop](098-companion-duels-daily-rotating-spellbook-shop/spec.md) |
| 100 | Creature library | done (in-game QA run) | 1.5.0 | f242ae3 | [100-creature-library](100-creature-library/spec.md) |
| 101 | NPC duels from the dialog window | done (in-game QA run 2026-12-10: "looks fine and works fine") | 1.5.0 | f242ae3 | [101-npc-duels-from-the-dialog-window](101-npc-duels-from-the-dialog-window/spec.md) |
| 102 | Creature library collection from the guild | verifying (in-game 1-3 pass; guild collection after the release open) | 1.5.0 (protocol 2.4) | f242ae3 | [102-creature-library-collection-from-the-guild](102-creature-library-collection-from-the-guild/spec.md) |
| 103 | Duel level and rarity scaling | done | 1.6.0 | 9683441 | [103-duel-level-and-rarity-scaling](103-duel-level-and-rarity-scaling/spec.md) |
| 104 | Boss NPC duels | verifying | 1.6.0 | 31501f8 | [104-boss-npc-duels](104-boss-npc-duels/spec.md) |
| 105 | NPC duel icon at the nameplate | done | 1.6.0 | abae427 | [105-npc-duel-icon-at-the-nameplate](105-npc-duel-icon-at-the-nameplate/spec.md) |
| 106 | NPC duel dialogue | done | 1.6.0 | abae427 | [106-npc-duel-dialogue](106-npc-duel-dialogue/spec.md) |
| 107 | Innkeeper detection probe | done | - | abae427 | [107-innkeeper-detection-probe](107-innkeeper-detection-probe/spec.md) |
| 108 | Companion wounds between duels | done | 1.6.0 | abae427 | [108-companion-wounds-between-duels](108-companion-wounds-between-duels/spec.md) |
| 109 | Innkeeper healing | verifying | 1.6.0 | abae427 | [109-innkeeper-healing](109-innkeeper-healing/spec.md) |
| 110 | Several active companions | done | 1.6.0 | 0e8a50a | [110-several-active-companions](110-several-active-companions/spec.md) |
| 111 | Window stays open on map and death | verifying | 1.6.0 | 0e8a50a | [111-window-stays-open-on-map-and-death](111-window-stays-open-on-map-and-death/spec.md) |
| 112 | Healing items outside duels | done | 1.6.0 | abae427 | [112-healing-items-outside-duels](112-healing-items-outside-duels/spec.md) |
| 113 | Sleeping bed trinket | verifying | 1.7.0 | - | [113-sleeping-bed-trinket](113-sleeping-bed-trinket/spec.md) |
| 114 | Dungeon detection and encounter database | verifying | - | - | [114-dungeon-duels-at-the-meeting-stone](114-dungeon-duels-at-the-meeting-stone/spec.md) |
| 115 | Dungeon bubble | done | - | 31ce923 | [115-dungeon-bubble-and-boss-ring](115-dungeon-bubble-and-boss-ring/spec.md) |
| 116 | Dungeon boss duels in order | verifying | - | - | [116-dungeon-boss-duels-in-order](116-dungeon-boss-duels-in-order/spec.md) |
| 117 | Catch a dungeon boss after the win | verifying | - | - | [117-catch-a-dungeon-boss-after-the-win](117-catch-a-dungeon-boss-after-the-win/spec.md) |
| 118 | Dungeon boss moves | verifying | - | - | [118-ability-books-from-dungeon-boss-abilities](118-ability-books-from-dungeon-boss-abilities/spec.md) |
| 119 | Shipped dungeon boss data | done | - | 31ce923 | [119-shipped-dungeon-boss-data](119-shipped-dungeon-boss-data/spec.md) |
| 120 | Dungeon boss ring | verifying | - | - | [120-dungeon-boss-ring](120-dungeon-boss-ring/spec.md) |
| 121 | Dungeon boss dialogue | done | - | 866a21a | [121-dungeon-boss-dialogue](121-dungeon-boss-dialogue/spec.md) |
| 122 | Boss books: drop, shop slot and flavor | verifying | - | - | [122-boss-books-drop-shop-slot-and-flavor](122-boss-books-drop-shop-slot-and-flavor/spec.md) |
| 123 | Spellbook shop with 8 offers | verifying | - | - | [123-spellbook-shop-with-8-offers](123-spellbook-shop-with-8-offers/spec.md) |
| 124 | Dungeon browser | done (in-game QA run) | 1.10.0 | e20d417 | [124-dungeon-browser](124-dungeon-browser/spec.md) |
| 126 | Companion box and party of six | verifying | 1.11.0 | - | [126-companion-box-and-party-of-six](126-companion-box-and-party-of-six/spec.md) |
| 127 | Auto-consume care items and energy drink | verifying | 1.12.0 | 7a4962b | [127-auto-consume-care-items-and-energy-drink](127-auto-consume-care-items-and-energy-drink/spec.md) |
| 128 | Heart Medallion item | verifying | 1.13.0 | c8107ab | [128-heart-medallion-item](128-heart-medallion-item/spec.md) |
| 129 | Kiss challenge with medallion reward | verifying | 1.13.0 | c8107ab | [129-kiss-challenge-with-medallion-reward](129-kiss-challenge-with-medallion-reward/spec.md) |
| 130 | Hearts history | verifying | 1.13.0 | c8107ab | [130-hearts-history](130-hearts-history/spec.md) |
| 138 | Survivor passive build abilities | verifying | - | - | [138-survivor-passive-build-abilities](138-survivor-passive-build-abilities/spec.md) |
| 139 | Challenge Start buttons follow the run state | verifying | - | - | [139-challenge-start-buttons-follow-the-run-state](139-challenge-start-buttons-follow-the-run-state/spec.md) |
| 140 | Pause duels while a player fights | verifying | - | - | [140-pause-duels-while-a-player-fights](140-pause-duels-while-a-player-fights/spec.md) |
| 141 | Scrollable options panel | verifying | - | - | [141-scrollable-options-panel](141-scrollable-options-panel/spec.md) |
| 142 | Pet view never closes option | verifying | - | - | [142-pet-view-never-closes-option](142-pet-view-never-closes-option/spec.md) |
| 143 | Player duels inside dungeons | verifying | - | - | [143-player-duels-inside-dungeons](143-player-duels-inside-dungeons/spec.md) |
| 144 | Ability view without the spellbooks header | verifying | - | - | [144-ability-view-without-the-spellbooks-header](144-ability-view-without-the-spellbooks-header/spec.md) |
| 145 | Survivor endless runs past nine minutes | verifying | - | - | [145-survivor-endless-runs-past-nine-minutes](145-survivor-endless-runs-past-nine-minutes/spec.md) |
| 146 | Survivor Dash obstacles drawn in time | verifying | - | - | [146-survivor-dash-obstacles-drawn-in-time](146-survivor-dash-obstacles-drawn-in-time/spec.md) |
| 147 | Challenge task text fits its row | verifying | - | - | [147-challenge-task-text-fits-its-row](147-challenge-task-text-fits-its-row/spec.md) |
| 148 | Guild companions page text fits | verifying | - | - | [148-guild-companions-page-text-fits](148-guild-companions-page-text-fits/spec.md) |
| 149 | Ten more weekly challenges | in-progress | - | - | [149-ten-more-weekly-challenges](149-ten-more-weekly-challenges/spec.md) |
| 150 | Greater Healing Draught battle item | verifying | - | - | [150-greater-healing-draught-battle-item](150-greater-healing-draught-battle-item/spec.md) |
| 151 | Phoenix Feather battle item | verifying | - | - | [151-phoenix-feather-battle-item](151-phoenix-feather-battle-item/spec.md) |
| 152 | Rallying Horn battle item | verifying | - | - | [152-rallying-horn-battle-item](152-rallying-horn-battle-item/spec.md) |
| 153 | Stoneskin Flask battle item | verifying | - | - | [153-stoneskin-flask-battle-item](153-stoneskin-flask-battle-item/spec.md) |
| 154 | Throwing Caltrops battle item | verifying | - | - | [154-throwing-caltrops-battle-item](154-throwing-caltrops-battle-item/spec.md) |
| 155 | Purifying Salts battle item | verifying | - | - | [155-purifying-salts-battle-item](155-purifying-salts-battle-item/spec.md) |
| 156 | Field Surgeons Satchel trinket | verifying | - | - | [156-field-surgeons-satchel-trinket](156-field-surgeons-satchel-trinket/spec.md) |
| 157 | Heart Locket trinket | verifying | - | - | [157-heart-locket-trinket](157-heart-locket-trinket/spec.md) |
| 158 | Campfire Kit rest item | verifying | - | - | [158-campfire-kit-rest-item](158-campfire-kit-rest-item/spec.md) |
| 159 | Mystery Tome item | verifying | - | - | [159-mystery-tome-item](159-mystery-tome-item/spec.md) |
| 160 | Mirror Shard battle item | verifying | - | - | [160-mirror-shard-battle-item](160-mirror-shard-battle-item/spec.md) |
| 161 | Survivor endless only with linear payout | verifying | - | - | [161-survivor-endless-only-with-linear-payout](161-survivor-endless-only-with-linear-payout/spec.md) |
| 162 | Challenge dance with 10 NPCs | verifying | - | - | [162-challenge-dance-with-10-npcs](162-challenge-dance-with-10-npcs/spec.md) |
| 163 | Challenge big game kills | verifying | - | - | [163-challenge-big-game-kills](163-challenge-big-game-kills/spec.md) |
| 164 | Challenge giant slayer | verifying | - | - | [164-challenge-giant-slayer](164-challenge-giant-slayer/spec.md) |
| 165 | Challenge tourist zones | verifying | - | - | [165-challenge-tourist-zones](165-challenge-tourist-zones/spec.md) |
| 166 | Challenge swim 500 yards | verifying | - | - | [166-challenge-swim-500-yards](166-challenge-swim-500-yards/spec.md) |
| 167 | Challenge catch 20 fish | verifying | - | - | [167-challenge-catch-20-fish](167-challenge-catch-20-fish/spec.md) |
| 168 | Challenge close call kills | verifying | - | - | [168-challenge-close-call-kills](168-challenge-close-call-kills/spec.md) |
| 169 | Challenge untouchable kill streak | verifying | - | - | [169-challenge-untouchable-kill-streak](169-challenge-untouchable-kill-streak/spec.md) |
| 170 | Challenge duel champion | verifying | - | - | [170-challenge-duel-champion](170-challenge-duel-champion/spec.md) |
| 171 | Challenge bunny hop run | verifying | - | - | [171-challenge-bunny-hop-run](171-challenge-bunny-hop-run/spec.md) |
| 172 | Challenge kill 20 level 1 enemies | verifying | - | - | [172-challenge-kill-20-level-1-enemies](172-challenge-kill-20-level-1-enemies/spec.md) |
| 174 | Survivor compact level-up cards | done | 1.14.0 | 290fb65 | [174-survivor-compact-level-up-cards](174-survivor-compact-level-up-cards/spec.md) |
| 179 | Change log window | done | 1.15.0 | f970642 | [179-change-log-window](179-change-log-window/spec.md) |
| 180 | Games tab cleanups | done | 1.16.0 | - | [180-games-tab-cleanups](180-games-tab-cleanups/spec.md) |
| 181 | Survivor skills page: proposed items store | verifying | 1.16.0 | - | [181-survivor-life-paths-and-proposed-items](181-survivor-life-paths-and-proposed-items/spec.md) |
| 182 | Survivor life paths and elemental afflictions | verifying | 1.16.0 | - | [182-survivor-life-paths-and-elemental-afflictions](182-survivor-life-paths-and-elemental-afflictions/spec.md) |
| 183 | Survivor starts with a pick | verifying | 1.16.0 | - | [183-survivor-starts-with-a-pick](183-survivor-starts-with-a-pick/spec.md) |
| 184 | Boss book reveal after the catch | verifying | 1.16.0 | - | [184-boss-book-reveal-after-the-catch](184-boss-book-reveal-after-the-catch/spec.md) |
| 185 | Survivor upgrades reach more abilities | verifying | 1.16.0 | - | [185-survivor-upgrades-reach-more-abilities](185-survivor-upgrades-reach-more-abilities/spec.md) |
| 186 | Survivor TypeScript single source with web and addon export | verifying | 1.17.0 (partial) | - | [186-survivor-typescript-single-source-with-web-and-addon-export](186-survivor-typescript-single-source-with-web-and-addon-export/spec.md) |
| 187 | Vortex element orbs (game + skills page) | done | 1.17.0 | - | [187-skills-page-vortex-icons](187-skills-page-vortex-icons/spec.md) |
| 188 | Survivor path menu for every ability | done | 1.18.0 | - | [188-survivor-path-menu-for-every-ability](188-survivor-path-menu-for-every-ability/spec.md) |
| 189 | Survivor paths for ten abilities | verifying | 1.18.0, 1.21.0, 1.22.0 | - | [189-survivor-paths-for-ten-abilities](189-survivor-paths-for-ten-abilities/spec.md) |
| 190 | Survivor shared menus and cards for game and web | verifying | 1.19.0 | - | [190-survivor-shared-menus-and-cards-for-game-and-web](190-survivor-shared-menus-and-cards-for-game-and-web/spec.md) |
| 191 | Survivor live relation map in game and web | done | 1.20.0 | - | [191-survivor-live-relation-map-in-game-and-web](191-survivor-live-relation-map-in-game-and-web/spec.md) |
| 192 | Survivor shared physics for monsters | verifying | 1.21.0 | - | [192-survivor-shared-physics-for-monsters](192-survivor-shared-physics-for-monsters/spec.md) |
| 193 | Survivor shared effect building blocks | verifying | 1.22.0 | - | [193-survivor-shared-effect-building-blocks](193-survivor-shared-effect-building-blocks/spec.md) |
| 195 | Boss signature moves | verifying | 1.23.0 | 55115db | [195-boss-signature-moves](195-boss-signature-moves/spec.md) |
| 196 | Duel rounds by speed | verifying | 1.23.0 | 55115db | [196-duel-rounds-by-speed](196-duel-rounds-by-speed/spec.md) |
| 197 | Boss moves that prepare and combine | verifying | 1.23.0 | 55115db | [197-boss-moves-that-prepare-and-combine](197-boss-moves-that-prepare-and-combine/spec.md) |
| 198 | Duels with other guilds | verifying | 1.23.0 | 55115db | [198-duels-with-other-guilds](198-duels-with-other-guilds/spec.md) |
| 199 | First steps tour with the helper arrow | verifying | 1.23.0 | 55115db | [199-first-steps-tour-with-the-helper-arrow](199-first-steps-tour-with-the-helper-arrow/spec.md) |
| 200 | Rename to AzeCaught Companion Surfer and Companion Survivor | verifying | 1.23.0 | 55115db | [200-rename-to-azecaught-companion-surfer-and-companion-survivor](200-rename-to-azecaught-companion-surfer-and-companion-survivor/spec.md) |
| 201 | New Forever dungeons and boss dialogue | verifying | 1.23.0, 1.24.0 (dungeons, unchecked), 1.25.0 (teams, Onyxia, unchecked), 1.26.0 (Hyjal Summit) | 55115db, 15dccdd, 2e217e7, 7deb96c | [201-new-forever-dungeons-and-boss-dialogue](201-new-forever-dungeons-and-boss-dialogue/spec.md) |
| 202 | Party order from the library | verifying | 1.23.0 | 55115db | [202-party-order-from-the-library](202-party-order-from-the-library/spec.md) |
| 203 | Shop at the innkeeper | verifying | 1.23.0 | 55115db | [203-shop-at-the-innkeeper](203-shop-at-the-innkeeper/spec.md) |
| 204 | Test commands for every open check | verifying | 1.23.0 | 55115db | [204-test-commands-for-every-open-check](204-test-commands-for-every-open-check/spec.md) |
| 205 | Main companion is the first in the party | verifying | 1.23.0 | 55115db | [205-main-companion-is-the-first-in-the-party](205-main-companion-is-the-first-in-the-party/spec.md) |
