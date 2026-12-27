# Changelog

## 1.26.0 (2026-12-27, protocol 2.6, schema 4, LibGuildSync MINOR 13)
- The raid Hyjal Summit is in the dungeon browser and the boss duels: 13 bosses with their own lines, each with a team of
  five of the raid's own creatures (21 kinds), and two new legendary moves, Unstable Dream (Nythus) and Dreamfall (The Wild
  King).
- Known limits: boss order from guides; the 21 team creatures have the type and model of a similar creature.

## 1.25.0 (2026-12-27, protocol 2.6, schema 4, LibGuildSync MINOR 13)
- The bosses of the nine new WoW Forever dungeons bring a team: up to five creatures of their dungeon, then the boss, as in
  the older dungeons. 111 creatures; most have the model of a similar creature until the client has seen the real one.
- The Shaper's Terrace: real models and types for ten of these creatures and the boss Tor'Rel.
- Onyxia's Lair is open in the dungeon browser and the boss duels: Onyxia with her own lines, four kinds of dragonkin at her
  side and a new legendary move, Deep Breath. The other raids stay locked.

## 1.24.0 (2026-12-26, protocol 2.6, schema 4, LibGuildSync MINOR 13)
- The nine dungeons new in WoW Forever are in the dungeon browser and the boss duels: Hall of Thanes, Ruins of Lordaeron,
  Excavation Site: Wetlands, City of Dalaran, The Drowned City, Krol'dok Stronghold, Alcaz Prison, Blackmaw Hold and The
  Shaper's Terrace. 67 bosses with their own lines; the last two of each dungeon teach a new legendary move (18 in total).
- Known limits: instance ids, boss order and levels come from guides and are not confirmed in the game. Magmatus, Lordaeron
  Captain, Highland Horror, Primeval Elemental, Deathless Marrow and Tor'Rel have a stand-in model and creature type. The
  other creatures of these dungeons are unknown, so the bosses fight alone.
- Book shop: the boss book of a legendary day is drawn from all boss moves. With the 56 there are now, the old draw would
  have offered only 8 of them.
- Tests: a file run alone has a server time; the new moves that wait for a moment have a case each.
- New file in the release: restart the game.

## 1.23.0 (2026-12-26, protocol 2.6, schema 4, LibGuildSync MINOR 13)
- Companion duels run in rounds: both sides choose at the same time and in secret, then the faster companion acts first.
  Every move is quick, normal or slow; a switch comes before items, items before moves, and Block always comes first. The
  window shows each companion's speed, who has chosen, and who acts first and why. If both let the time run out, nobody wins.
- The duel level ("DLvl") now counts speed too: beasts go up, undead and mechanicals go down.
  (Guild protocol 2.6: a duel choice is sent as a hash first. New file: restart the game.)
- The Shop moved to the innkeeper: a coin flap under the companion box flap opens it in its own window, with items and
  spellbooks. The window has five tabs now; what you own stays in the Inventory tab. New file: restart the game.
- Collection: a box icon takes the place of the "Caught" list. It opens your party anywhere, where you drag companions to
  change their order; a spyglass shows the companions in the box. Swapping and releasing stay at the innkeeper.
- The first companion of your party is your main companion: every game plays with it and it is shown first. A golden dot
  marks it in the companion box; drag another one to the first place to change it.
- Companion box: dropping a party member on another one now swaps the two, instead of moving the others up.
- New names: GuildGames is now **AzeCaught**, Survivor is **Companion Survivor** and Survivor Dash is **Companion
  Surfer**, in English and German. Companions, items, AzeCoin, boards, settings and key bindings stay, and `/gg` still
  works; `/azecaught` replaces `/guildgames`. The AddOns folder and the saved data keep the name GuildGames.
- Developer: the element orbs and the numbers around the Companion Survivor arena come from the TypeScript source too;
  `npm run all` in `survivor/` builds and checks everything.
- Developer: every open in-game check has a command that prepares it: `/ggd tests`, `/ggd next`, `docs/test-commands.md`.
- Wallet history: hovering a line shows its full text.
- Fixed: a used trap always says in the chat what it caught, also when its rope effect fails.
- First steps tour: a red arrow leads new players through the companion, every tab, every game and the window, with a
  short note at each stop. Later, new things get one tip each. Everyone can start it with `/gg tour` or in the options
  ("Show the tour"). The arrows for the first rope throw and the first arena fight now say what to do.
- Companion duels with players of other guilds, or without one: optional, asked once after the login. The crossed swords
  appear at players nearby who said yes too. Block list, an option to hide other players' creature nicknames, a list
  of past opponents, and 20 AzeCoin for the first win of the day. Boards and tasks stay in the guild. (LibGuildSync
  MINOR 13, own protocol 1.0; the guild protocol is unchanged.)
- Companion duels: the last two bosses of every dungeon each teach a legendary move of their own, such as Mograine's Avenge the Fallen,
  Whitemane's Resurrection (brings a fainted companion back once per duel) or Cookie's Stew (feeds whoever fights). Every
  other boss now fights with a common, rare or epic ability and gives its book. Books and moves you already have stay.
- Companion duels: moves that wait. Marks on an enemy, smoke and crystal traps, a poisoned blade, vines and fire jets on the
  enemy side, a stew or a worgen beast on yours. An icon with turns, uses or hits shows each of them.
- Companion duels: combo moves pay off at the right moment (all the bleeding at once, a second swing right after a hit). At
  its moment a move's card turns gold.
- 25 bosses of the open world have their own lines before and after a duel, and a fitting move.
- Developer: the nine dungeons new in WoW Forever (67 bosses, 18 new boss moves) are in the dev build until each is checked in
  the game. New file: restart the game. `tools/forever_dungeons.py` compares them with the client's own data.

## 1.22.0 (2026-12-24, protocol 2.5, schema 4, LibGuildSync MINOR 12)
- Survivor: every attack now has two paths. Fire bolt: Volcano / Ring. Cleave: Infinite / Knockout. Frost nova:
  Zero / Iced. Arcane missiles: Blast / Beam. Multi-shot: Rapid / Needle. Chain lightning: Tesla / Surge. Ice lance:
  Glacier / Bite. Smite: Banish / Scorch. Throwing knives: Big / Wind. Throwing axe: Dog / Bouncy. Starfall: Prickly /
  Highlight. Revenge gets Wrath / Retaliate.
- Survivor: shared building blocks behind the paths: statuses on monsters (burn, poison, star, mark, bleed, scorch,
  iced), damage shapes with a steady pulse, chains from monster to monster, target picks in a fixed order and friendly
  units in the arena. New monster motion kinds: a drag to a point, walls, whirlwinds and a slowing disc; stuns, slips
  and whirlwind catches take the same monster again only after a guard of a few seconds.
- Survivor: every split path deals 10% more damage (colossus: 11% per 100 health, highlight: 8.8% per level).
- Survivor: stronger displacement, about 30% more: cleave and its paths, earth quakes, phoenix, the void's pull, iced
  slips, the dog, whirlwinds and the bouncy axe's drag.
- Survivor: Fire bolt - Ring starts with all its bolts circling, and spent bolts come back twice as fast.
- Survivor: monsters that spawn after 12:00 are steadier: forces move them less, holds last shorter and walls are
  smaller for them, so builds that hold the pack off for good still end.

## 1.21.0 (2026-12-21, protocol 2.5, schema 4, LibGuildSync MINOR 12)
- Survivor: shared monster physics. Every push, pull, root and slow goes through one motion module with named force
  presets: knockbacks now slide (slow monsters are pushed less), fields pull or push for a while and end on undying
  and at run end.
- Survivor: Shadow bolt gets two paths: Imps (the bolt stops in the first monster, kills leave imps that run to the
  next monster and blow up, at most 6) and Void (every 10th bolt kill opens a black hole that pulls monsters in).
- Survivor: Thorns gets two paths: Venom (weaker thorns that poison; the poison jumps once on death) and Bramble
  (weaker thorns that reach a ring around the tower and root a monster once). The venom and bramble upgrades are gone.
- Survivor: Barrier gets two paths: Bulwark (smaller shield that refills fast and blocks the breaking hit whole) and
  Retribution (reflects 25% of what it absorbs, explodes on break, refills later). The bulwark and retribution
  upgrades are gone; the map's "Shield" and "Strike back" families are merged.

## 1.20.0 (2026-12-21, protocol 2.5, schema 4, LibGuildSync MINOR 12)
- Survivor: a "Who affects what" map button in every pick menu opens the relation map over the arena: owned abilities
  lit with level and element, links between them in the source's colour with moving dots, a flash when an ability
  strikes, names on hover. Path bubbles get the links of the upgrades they add; an upgrade a path drops shows red.
  Closes with its X, Escape, the button or a pick. New file UI/SurvivorMap.lua: restart the game after updating.
- Survivor: families, synergies and path links moved into the TypeScript source; the skills page's Relations tab and
  live map draw the same graph as the game, and the live map no longer pauses the Play tab. The Lua/JS parity walk
  also compares the map state at every pick.

## 1.19.0 (2026-12-20, protocol 2.5, schema 4, LibGuildSync MINOR 12)
- Survivor: every menu (first pick, level-up, element, path) shows the same picture cards in the game and on the
  skills page: name, icon in a group-coloured ring, level pips; the text sits in one box above the cards (hover or
  focus), no card tooltip. The timer and the bomb hide while a menu is open; 6+ cards take two rows.
- Survivor: the menus are built once in the TypeScript source for both builds, and a test walks 20 seeds per bot in
  both to prove they show the same menus; the release build refuses a stale generated Survivor.lua.

## 1.18.0 (2026-12-20, protocol 2.5, schema 4, LibGuildSync MINOR 12)
- Survivor: split paths get their own menu at levels 9, 17, 25, ... (taking turns with the element menu): pick an
  owned ability, then one of its two paths; the ability is then shown as "Ability - Path". Heartwood, colossus,
  phoenix and eternal are now paths of vitality and undying instead of upgrade cards. No ability left: the menu says
  "Choose a path" / "No abilities with a path left" over a red X, holds the run for a moment and goes on by itself.
- Survivor: Fireball gets two paths: Napalm (explosions leave burning ground) and Flamesnake (a wavy flame to the
  arena edge that leaves a short trail of fire, no explosion).
- Survivor: the path menu deals in: the ability tiles rise out of the tower one after another, the path cards fly out
  of the picked ability along golden fork lines.
- Skills page: a path tree per ability with each path's own upgrade links; path bubbles under their ability on the
  live map.

## 1.17.0 (2026-12-20, protocol 2.5, schema 4, LibGuildSync MINOR 12)
- Survivor: the element pick shows round element orbs instead of cards. They spiral out of the tower into a row,
  swing and glow when they land, lift on hover and show their name only on hover (the tooltip keeps the full text).
- Survivor: the rules are now built from one TypeScript source that also runs the skills page's Play tab in the
  browser; the addon's Survivor.lua is generated from it and plays recorded runs exactly like before. The stake and
  payout code moved to SurvivorBetting.lua (new file: restart the game after updating).

## 1.16.0 (2026-12-20, protocol 2.5, schema 4, LibGuildSync MINOR 12)
- Guild sync (LibGuildSync MINOR 12): in combat in a dungeon or raid, messages wait and go out after the fight instead
  of being refused and logged as errors; a duel message older than 5 minutes is dropped instead of sent late.
- Dungeon bosses: the catch now gives the boss's book (no longer the first win). After the catch the book grows out
  of the rope in a holy aura; click it to take it, with a big "You received" and the book's name. The book is in
  your bags from the catch on, also if you close the window early.
- Coin flip and slots have no daily win limit any more: a win always pays in full (high risk, high reward).
  Survivor and Survivor Dash keep their 500 AzeCoin a day.
- Coin flip: no more Heads, Tails and Flip buttons. Click your portrait or the crown under the coin to bet on that
  side and flip; click the coin to flip again on the same side.
- Slots: the Spin button is gone; the lever's knob spins (it glows on hover).
- Survivor: the run no longer shows the payout percent; the start icon sits on the stake line.
- Survivor: the first monsters are frail: through tower level 5 most level-1 attacks kill a spider with one hit;
  the first big rise comes after level 5.
- Survivor: no more fire bolt to start with. The run opens with the cards and waits for your first pick; until the
  tower owns an attack, at least one card is an attack.
- Survivor upgrades reach more: volley adds a jump to chain lightning and a strike to smite and starfall; reach
  widens thorns; haste refills the barrier sooner and faster and lowers the damage revenge needs.
- Survivor: elements. At tower level 5 and every 8 levels the run pauses for 3 element cards (fire, frost, storm,
  shadow, earth, arcane); the picked one goes on an attack or on thorns, deflect or revenge for the rest of the run.
- Survivor: vitality grows with the tower level; undying is safe for longer and fills the overgrowth shield;
  overgrowth holds 10% of maximum health a level; the bramble ring reaches 10 px and roots a monster once. New split
  upgrades: heartwood or colossus after vitality, phoenix or eternal after undying.
- Survivor Dash and Companion Dash: a start icon instead of the Start button (it gives up a running run; Companion
  Dash can now be given up too), and the best distance and board places on two lines so nothing overlaps.

## 1.15.0 (2026-12-18, protocol 2.5, schema 4, LibGuildSync MINOR 11)
- Change log in game: a gold "?" in the window's bottom row (left of the resize grip) opens a window with every
  version from 0.1.0 on, newest first, each with its date and a few short player lines. The maintainer's creature
  library button got its own place in the bottom row, so it no longer sits on the AzeCoin bar.

## 1.14.0 (2026-12-18, protocol 2.5, schema 4, LibGuildSync MINOR 11)
- Survivor level-up: five compact cards to pick from (fewer when fewer abilities can still level), each with only the
  ability's icon, its name and its group's icon; hover a card for its group, level or free slots and what it does.
  The wider choice makes runs stronger: the best play now wins back a little more than it stakes on average.
- Survivor Dash: obstacles load before they come into view, so none pops in late or misses a part; one whose
  model is not ready yet shows its flat stand-in instead of an empty spot.
- Survivor: every run is endless and pays by the time survived: x1.05 at 1:00 rising linearly to x1.5 at 10:00 (in
  whole percent steps), then the run goes on for the guild board. The fixed bets (1:00 to 3:00) are gone; cash out at
  any time from 1:00. A 3:00 run now pays x1.15 instead of the old 3:00 bet's x1.4, a 10:00 run x1.5 instead of x1.3.
- Survivor abilities come in three groups of at most five each: attacks, upgrades (offered only while the tower owns
  something they upgrade) and passive effects. Ten new abilities for a defensive tower: venom spikes, bramble ring,
  siphon, bulwark, retribution, overgrowth, revenge, last stand, frost aura and undying. A tower holds 5 attacks
  (was 6); when nothing can level, the card is a plain heal.
- New duel items: **Phoenix Feather** (90 AzeCoin, revives at 60%, also outside a duel), **Rallying Horn** and
  **Stoneskin Flask** (30 each, attack or defense +2 stages), **Throwing Caltrops** (25, a power-40 hit),
  **Purifying Salts** (25, removes damage over time, silence, taunt and lowered stats) and **Mirror Shard** (80, uses
  the opponent's last move against it). Both duel players need this version.
- New trinkets: **Field Surgeon's Satchel** (700, wounds heal twice as fast) and **Heart Locket** (900, keeps the
  first heart each companion would lose to neglect per day).
- New items: **Campfire Kit** (100, the innkeeper's rest for the party, anywhere) and **Mystery Tome** (200, becomes
  a random common, rare or epic spellbook).
- New duel item: **Greater Healing Draught** (50 AzeCoin) heals 65% in a companion duel, or a wounded companion
  by 65% from the Abilities view's Items tab.
- Survivor: at most 120 monsters are alive at once and every one of them is drawn, so the tower is no longer hit by
  monsters you cannot see; more wait at the edge until a place frees up. After 6:00 monsters grow x1.05 a minute
  instead of x1.25, so strong builds last about 13 minutes instead of about 9:30. Payouts and everything up to 6:00
  are unchanged; runs on the current guild board from before the update were shorter.
- Abilities view: the spellbook count moved from the text next to the tabs into the Books tab's tooltip.
- Companion duels between guild members work inside 5-player dungeons, at any distance there (raids, battlegrounds
  and arenas stay closed; the open world keeps the 28-yard rule). A duel message the client holds back in a dungeon
  fight goes out after it, and a group member's fight pauses (or ends) the duel on your side too, so it never ends
  as "left". LibGuildSync MINOR 11.
- Minimal view option "Always open" (off by default): closing the full window by Escape or its x brings the
  minimal view back, so a companion view always stays on screen; `/gg` and the minimap button still hide both.
- Options page scrolls (bar and mouse wheel), so every section, the new duel options included, can be reached at any
  UI scale.
- Companion duels pause while a player is in combat instead of ending: the timers stand, a Paused box says who
  fights, and the duel goes on when both are out of combat (5 minutes paused in total end it without a winner).
  Options > Companion duels: "In combat: pause duel" (default) or "end duel"; the inviter's choice counts for both
  and shows as a pause icon on the invite. Protocol 2.5 (additive).
- Challenges panel: the Start buttons show the run's real state: "3, 2, 1" from the click, Running (the time left
  ticks), Done, or Solo only while grouped (the reason in the tooltip); the circle row's button reads Stop during an
  attempt and stops it.
- Challenges panel: every text keeps to its own box (a long name shrinks, then ends in "..."; the full text is in
  the tooltip); the circle Start, the check mark and the spellbook icon no longer overlap.
- Arena > Guild: TLevel and hearts are icons with numbers ("1.2k" for large ones); owner, companion name and the
  winner line keep to their boxes; the preview name and badges no longer touch the list.
- New: weekly task **Dance with 10 NPCs** (a plain `/dance` on a targeted NPC, each NPC once a week): pays 30 AzeCoin
  and a common spellbook. Not in the rotation yet (unscheduled; a later release gives it a start week).
- New: weekly task **Big game: kill 15** (dragonkin, giants and elementals that fought you): pays 50 AzeCoin. Not in the rotation yet (unscheduled; a later release gives it a start week).
- New: weekly task **Giant slayer: 5 kills** (enemies at least 3 levels above you that fought you; a skull "??"
  counts): pays 60 AzeCoin and an epic spellbook. Not in the rotation yet (unscheduled; a later release gives it a start week).
- New: weekly task **Tourist: walk in 6 zones** (at least 100 yards on foot in each zone; flying and taxis do not
  count): pays 40 AzeCoin and a rare spellbook. Not in the rotation yet (unscheduled; a later release gives it a start week).
- New: weekly task **Swim 500 yards** (swimming, not mounted): pays 30 AzeCoin. Not in the rotation yet (unscheduled; a later release gives it a start week).
- New: weekly task **Beat 10 NPCs in duels** (win a companion duel against a different NPC; a dungeon boss counts):
  pays 40 AzeCoin and a common spellbook. Not in the rotation yet (unscheduled; a later release gives it a start week).
- New: weekly task **Kill 20 level 1 enemies** (level 1 enemies that fought you): pays 30 AzeCoin. Not in the rotation yet (unscheduled; a later release gives it a start week).
- New: weekly task **Catch 20 fish** (each fishing catch you loot): pays 40 AzeCoin. Not in the rotation yet (unscheduled; a later release gives it a start week).
- New: weekly task **Close call: 5 kills** (kill an enemy that fought you while your health is below 25%): pays 50
  AzeCoin and a rare spellbook. Not in the rotation yet (unscheduled; a later release gives it a start week).
- New: best-of task **Longest kill streak** (kills in a row without dying; joining a group ends the streak): the
  week's top 3 win 90 / 60 / 40 AzeCoin. Not in the rotation yet (unscheduled; a later release gives it a start week).
- New: active run **Bunny hop** (jump as often as you can in 5 minutes; a jump counts after 3 yards on foot since the
  last counted one): the week's top 3 win 225 / 150 / 90 AzeCoin. Not in the rotation yet (unscheduled; a later release gives it a start week).

## 1.13.0 (2026-12-15, protocol 2.4, schema 4, LibGuildSync MINOR 10)
- New: **Heart Medallion** (care, 200 AzeCoin, at most 2 bought per day): gives your companion 1 heart.
- New: special weekly task **Kiss 15 NPCs** (`/kiss` on a targeted NPC, each NPC once a week), from 2026-12-16 00:00 UTC
  in every week as a fifth task, outside the rotation (the rotation of the other 4 is unchanged): pays 25 Heart Medallions.
- New: **heart history**: click a companion's heart to see why its hearts went up or down (the last 50 changes).
- Changed: the Abilities view's **Healing** tab is now **Items**: Feast, Squeaky Toy, Energy Drink, Heart Medallion,
  Healing Draught and Smelling Salts as icons with their count; a click uses one on the companion shown.

## 1.12.0 (2026-12-14, protocol 2.4, schema 4, LibGuildSync MINOR 10)
- New: care items use themselves: when a need of an active, awake companion is about to turn critical, an owned Feast,
  Squeaky Toy or Energy Drink that fills it is used on it (chat line and care burst), before streaks or hearts are lost.
- New: **Energy Drink** (care, 1 AzeCoin): fills a companion's energy.
- Changed: care items stack to 100 (was 99).

## 1.11.0 (2026-12-13, protocol 2.4, schema 4, LibGuildSync MINOR 10)
- New: **party of six and companion box**: you carry up to 6 companions; every other catch waits in the companion box,
  which opens from a second tab at an innkeeper. Drag and drop on a 3D portrait ring adds, swaps, reorders and stores
  companions; the gate in the ring's centre or right-click > Release lets one go (with a confirm). Boxed companions are
  frozen. A new catch joins the party while it has room, else the box. Existing resting companions are in the box.
- Changed: duels skip the team pick: the whole party fights in party order (fainted ones stay out of NPC duels).
- Changed: the innkeeper's healing also fills water, food, petting and energy to 100 % (party only).
- Changed: the spellbook shop offers 10 books a day with every rarity every day (5 common, 2 rare, 2 epic, 1
  legendary); about one day in seven a dungeon boss's book takes the second epic slot.
- Changed: the duel base moves are weaker, so learned abilities pay off: Attack power 40 -> 28, Block lets half of
  the next hit through (was a quarter). Abilities are unchanged. Duels may last 150 turns (was 100).
- Changed: every companion hover shows the full info (levels stacked, abilities, needs in one icon row with minutes);
  no history and no DLvl explanation there.
- Changed: the Collection > Caught list is read-only (no Activate, Rest, Release or Rename buttons); party rows are
  gold, box rows carry a box icon.

## 1.10.0 (2026-12-12, protocol 2.4, schema 4, LibGuildSync MINOR 10)
- New: **dungeon browser**: a full-screen map of every dungeon (AZEcaught > collection, the dungeon button after
  Duels): one icon per dungeon with your beaten and caught bosses; a click shows its boss ring with each boss's
  results and boss move, without starting anything. The raids show as locked, not supported yet.
- Fix: the catch animation shrinks the boss into the rope in the middle of the window; it drifted to the top left.

## 1.9.0 (2026-12-11, protocol 2.4, schema 4, LibGuildSync MINOR 10)
- New: **catch a dungeon boss**: the first win against a dungeon boss catches it. Once the duel view closes, a window
  shows the boss and a glowing rope; a click throws it (the rope flies, the boss shrinks into it, a gold
  celebration) and the boss joins your companions as a boss, with its dungeon as its origin. Closing the window keeps
  the catch: the boss ring shows the boss with a rope until it is caught. Bosses beaten in 1.8.0 can be caught too.
- New: **boss moves**: every dungeon boss (172) has its own legendary duel move named after it ("Oggleflint's
  Onslaught"): 17 kinds with the boss's element, learnable by the boss's creature type, each with its spellbook. A
  dungeon boss fights with its own move; its boost is now +3 arena levels (was +5), about the same difficulty. Boss
  moves are not in the shop's rarity slots or random NPC teams.
- Changed: buying a spellbook plays sparkles in its rarity colour on the book (a ring for a legendary).
- New: **boss books**: the first win against a dungeon boss drops the book of its boss move; on a legendary shop day
  the second legendary slot (slot 8) offers a boss book, slot 4 keeps the catalog's legendaries. Boss moves and books
  say where they came from ("Learned from Oggleflint in Ragefire Chasm.").
- Changed: the boss ring's portraits answer a click on their whole face (the model no longer takes the click).
- Changed: a won duel celebrates with a gold shockwave and confetti.
- Dev: `/ggd dungeon state | ring | talk | beat | catch | reset | moves | book` to check the boss progress, dialogue,
  catch and boss moves anywhere; `/ggd caught setup` leaves the boss books out; the meeting stone code and
  `/ggd dungeon stone` are removed (the dungeon bubble replaced them).

## 1.8.0 (2026-12-11, protocol 2.4, schema 4, LibGuildSync MINOR 10)
- New: **dungeon bubble**: inside a Classic dungeon a glowing, draggable bubble shows the dungeon and its bosses in
  fighting order (shipped boss data for 19 dungeons). Its click opens the **boss ring**: the bosses as round portraits
  on a ring (beaten, next, locked). A click on the next boss opens a short boss dialogue, then a **boss duel** against the boss and its dungeon's
  creatures; bosses open one after another, a first win pays coins and the trophy.
- Changed: the creature library knows 525 creatures (was 200), from the guild's collected creatures (data version 2).
  NPC teams are rolled again from the larger library. The generator now keeps every creature of the previous library.
- Changed: the spellbook shop offers 8 books a day (two rows of common, common, rare, epic; on a legendary day both
  epic slots are legendary), in compact one-line rows.

## 1.7.0 (2026-12-11, protocol 2.4, schema 4, LibGuildSync MINOR 10)
- New: **Sleeping Bed** (700 AzeCoin), the first **trinket**: worn in its own Inventory slot, it puts an active
  companion to sleep when its energy turns critical (no hearts; never during a training or a duel).

## 1.6.0 (2026-12-11, protocol 2.4, schema 4, LibGuildSync MINOR 10)
- Fixed: the window stays open when the world map, the game menu or a flight map opens, or when you die (Escape still
  closes it); the duel battle view stays open when the world map opens.
- New: **several active companions**: up to 6 companions can be active at once (Collection > Caught: Activate / Rest).
  Each one has its own needs, hearts, training and death. The Companion view shows them as a carousel (arrows and
  dots); the minimal view as one circle with arrows or as one circle each (Options). A red badge warns when a companion
  you are not looking at needs care. The guild sees your strongest active companion.
- New: **wounds between NPC duels**: a companion keeps the health it ends an NPC duel with and starts the next one with
  it. It recovers 25% per hour while all its needs are ok; at 0 it faints and cannot fight NPCs until healed. Health
  shows in the pet view (a ring), the Companion view, the Abilities view, the collection and team lists and the tooltip.
  Guild duels and the arena are not affected.
- New: **healing items outside duels**: Healing Draught and Smelling Salts also heal a wounded companion (35%) or get a
  fainted one up (25%) outside a duel, from the new Healing tab of the Abilities view, next to the spellbooks.
- New: **innkeepers heal your companions**: at an innkeeper's dialog a green rest tab shows on its right edge. The
  innkeeper talks about your companions and heals and revives them for free; each one gets up in the portrait in turn.
- New: **NPC duel dialogue**: a click on the NPC duel icon opens a small dialogue window where the NPC introduces
  itself (a boss names the team you will face), then you reply to fight or leave. Lady Sylvanas Windrunner and
  Archimonde have their own lines and comment on the result in chat; every other NPC uses a dialogue of its tier.
  English only for now.
- Changed: **NPC duels start at the NPC's nameplate**: target an NPC you cannot attack and the crossed-swords icon shows
  right of its nameplate (or the target frame), like for a guild member, greyed when too far away (about 28 yards) or
  in combat. The button on dialog windows is gone. The icon can be turned off (Options > Companion duels, or
  `/gg caught duelicon on|off`).
- Changed: one **duel level** ("DLvl") wherever you judge a fighter: the duel plate, the NPC duel icon, the team picker,
  the Abilities tab, the roster row and the creature's info panel. It comes from attack and defense, so it includes
  rarity, training, arena level, hearts and buffs; the tooltips still name the arena level and the TLevel.
- Changed: rarity gives only a slight bonus to combat stats: elite x1.05, rare x1.1, rare elite x1.2, world boss x1.3
  (was x1.5 / x1.4 / x1.8 / x3). A world boss no longer one-shots a normal creature of its level. Duels and arena
  fights need the same version, so 1.5.0 clients are refused.
- New: **boss NPC duels**: an elite, rare or world boss NPC fights with elite creatures (elite: at least half the team,
  rare and boss: all) boosted by +1 / +2 / +4 arena levels. A world boss always fields six and fights last in its own team as
  itself (its look, type and abilities of its class). An NPC whose level shows "??" fights at the highest level
  gathered for it (a world boss at least 63), no longer at your level + 10. The first win against a world boss pays
  double AzeCoin and its **boss trophy** (inventory, a mark in the Collection's Duels list, and the new **trophy
  shelf** in the Collection: beaten bosses in colour, found ones greyed). Rematches stay free.
- Changed: meeting an NPC (targeting it in range) teaches the creature library its type, sex, power and class; a "??" level is kept as a
  lower bound, not as a real level (the guild collection carries it as `hl`, additive).

## 1.5.0 (2026-12-10, protocol 2.4, schema 4, LibGuildSync MINOR 10)
- New: **Companion duels**: invite a guild member at their name (crossed swords), both pick 1 to 6 companions, then a
  turn-based fight in its own window (Fight with four moves, Switch, Give up; animated moves with particles; victory
  or defeat for 5 s). Free, no stats change. Needs the same version on both sides (protocol 2.3, new `DUEL` messages;
  for a member on another version the button is greyed). Options: duel invites on/off, battle effects full or reduced.
- New: **Duel items** in the Shop: Healing Draught (20 AzeCoin, heals 35%) and Smelling Salts (40, revives a fainted
  companion at 25% on the bench), used from the duel's Items menu, at most 3 per fight.
- New: **Duel abilities** in the engine: 100 abilities over 8 elements and 4 rarities (cooldowns, misses, strengths and
  weaknesses by creature type, damage and healing over time, stun, sleep, shields, counters, arena fields); a
  companion fights with 4 moves.
- New: **Spellbooks** and the AZEcaught tab **Abilities**: a companion's 4 move cards, click one to replace it with a
  spellbook (compare old and new, then Learn; the old move and the book are gone). 6 weekly goal tasks pay a spellbook
  (common, rare or epic; the same for everyone that week). The Companion view shows the 4 moves.
- New: **NPC duels**: a duel button on every NPC dialog window (gossip, quest, vendor, trainer). The NPC fields a
  team of library creatures seeded by its id, zone and level (the same for everyone); the first win pays XP and AzeCoin
  once; wins and losses are counted. AZEcaught > Collection > Duels lists every NPC you fought (won : lost, where it
  stands with a "Show on map" pin, and both teams of the last duel).
- New: the addon's maintainer can ask every online member's client for the creatures it knows, for the next creature
  library (protocol 2.4, additive). Answering says so in chat and can be turned off in the options.
- New: **Creature library** (groundwork for NPC duels): the creatures NPC teams are drawn from, built from real
  player data; every creature you meet is noted account-wide for the next library.
- New: **Spellbook shop**: Shop > Spellbooks offers 4 books a day for the whole guild (2 common, 1 rare, 1 epic or, about
  one day in seven, a legendary with a gold star on the Shop tab), 100 / 300 / 800 / 2000 AzeCoin, each once per day.
- Fix: the Abilities view no longer says "creature type unknown" for a companion whose creature type is only in the
  seen list (B019).
- Changed: weekly task and active run podiums pay 50% more: 90 / 60 / 40 and 225 / 150 / 90 AzeCoin.

## 1.4.0 (2026-12-08, protocol 2.2, schema 4, LibGuildSync MINOR 10)
- New: weekly task **Perfect circle** (best-of, 60 / 40 / 25): start it from its row, walk out from the marked spot,
  then walk a loop of at least 25 yards radius around it on foot with a live display of your radius and deviation; the roundest circle of the week
  wins. Appended to the weekly pool, so the weeks from 2026-W53 on change: W53 is now Perfect circle, spiders or
  scorpids, beasts, multikill (was spiders or scorpids, beasts, multikill, talk to NPCs); 2026-W50 to W52 are unchanged.
- Changed: the catch chance now depends on how fast the enemy dies after the rope is thrown (90% within 1 second,
  falling to 20% at the end of the 3 seconds) instead of its health, which the game hides: every throw rolled at 20%
  before. Fast finishers (burst and crit builds) catch more often. The rope ring stays plain until the throw and then
  shows the chance falling while the rope is out; a slipped catch says how long the kill took.
- Changed: **Steady Hand** now makes the best moment last 1.5 seconds after the throw instead of 1 second (it had no
  effect while the health was hidden).
- Fixed: the catch line named the creature "?" ("You caught ?!"); it now uses the name seen at the throw or in your
  collection.

## 1.3.0 (2026-12-06, protocol 2.2, schema 4, LibGuildSync MINOR 10)
- New: **Challenges** (world events), the seventh game. Each week 4 tasks out in the world (kill counts with creature
  filters, distinct NPCs talked to, yards on foot; goal tasks pay up to 60 AzeCoin once at their target and keep
  counting, and after the week the top 3 of everyone who reached the target get 60 / 40 / 25 on top; best-of tasks pay
  the week's top 3) and one active 5-minute run (start once a week, top 3 win 150 / 100 / 60). Only solo play counts. Progress
  syncs to the guild (protocol 2.2, optional `challenges` section; 2.1 members ignore it). Completions show a banner and
  a sound; a line in guild chat (out of combat) is optional and off by default; three toggles on the options page. While a
  multikill counts, "Multikill x3" with a draining countdown shows how long the next kill has to keep it going; a broken chain fades out.
- The AzeCoin balance and its wallet moved from the header to a new bar at the bottom of the window (300 x 420 now).
- Developer tooling only: builds and the dev install now use the shared Python pipeline (`tools/pipeline/build.py`,
  `tools/pipeline/deploy.py`, settings in `tools/pipeline.json`); `tools/package.ps1` and `tools/deploy.ps1` are gone. The
  dev install is a copy (re-run deploy, or `--watch`, before `/reload`). The "TOC is out of date" message names the new command.

## 1.2.1 (2026-12-05, protocol 2.1, schema 4, LibGuildSync MINOR 10)
- Fixed (B015): the fight dropdown no longer greys out a guild member as "other version" when they already run your version but their synced data from before the update has not arrived yet. It now uses the version their client announces this session first, then their synced data. A waiting challenge is only void for "other version" once the other player answered (no early refund from old data). Accepting and betting still compare the synced data, which every client sees the same.
- A sync announcement the game blocks (lockdown in combat or instances) is sent again 30 s later instead of being lost, so others learn about your changes and your version sooner (LibGuildSync MINOR 9 -> 10).

## 1.2.0 (2026-12-05, protocol 2.1, schema 4, LibGuildSync MINOR 9)
- Gentler long runs (feature 077, balance only, payouts unchanged): Survivor monsters grow x1.25 a minute after 6:00 instead of x2.5 (unchanged up to 6:00, where the endless payout stops rising); Survivor Dash obstacles come closer more slowly after 2000 m (unchanged up to the longest staked distance); Companion Dash reaches its top speed after 2 minutes instead of 1. The guild boards now separate long runs better.
- The full window stays open across loading screens, /reload and logout: open before, it opens again once the world has loaded; closed by you, it stays closed (feature 076, UI only).

## 1.1.1 (2026-12-04, protocol 2.1, schema 4, LibGuildSync MINOR 9)
- Fixed (B014): no more Lua error "a secret string value" from the guild sync library when a system chat line arrives in combat or an instance; the unused handling of "No player named ... is currently playing" is gone (LibGuildSync MINOR 8 -> 9).

## 1.1.0 (2026-12-04, protocol 2.1, schema 4, LibGuildSync MINOR 8)
- AzeCoin and guild boards (feature 071, protocol 2.1 additive, schema 4): gold is replaced by **AzeCoin**, one whole number (no silver or copper); old balances count 1 gold = 1 AzeCoin. Every game has a guild board (Companion Dash and Survivor Dash: longest run, Survivor: longest survival, coin flip: longest win streak, slots: highest multiplier, TLevel), each for today and this week; places 1-3 get 60/40/25 AzeCoin a day and 300/200/120 a week, free plays count. The Companion Dash 1g per 100 m, the Survivor Dash coins and the weekly TLevel payout are gone (the boards pay instead). Each staked game has its own daily win limit of 500 AzeCoin. Shop prices are a quarter of the old gold price (Final Trap 2500). Arena fights stake the lower of the two wagers; whoever offered more gets the rest back.
- On screen amounts show the number with a coin icon; tooltips and chat lines write "AzeCoin". The pool hover shows each game's daily limit as won/limit (e.g. 120/500).
- Wallet history: a click on the money pool lists the last bookings (catches, care, shop, training, arena, board rewards, limit cuts) and each game's recent plays, newest first.
- Removed the old casino leaderboards (net per week / all time) and the last-week winner line; the guild boards replace them. German times are shorter ("4 Tg." instead of "vor 4 Tg.").
- Whisper cleanup (ProfessionShare feature 067, no behaviour change): the sync trace no longer prints `via=`; the source test also checks comments and locale strings.

## 1.0.0 (2026-12-03, protocol 2.0, schema 4, LibGuildSync MINOR 8)
- Guild-only sync (feature 066): every message goes on the guild channel, nothing is whispered and a whisper is rejected (LibGuildSync `guildOnly`). Protocol 2.0, a hard cut: 0.x and 1.0 members do not sync with each other and both see the update notice. Records and saved data are unchanged (schema 4). An arena stake open at the cut comes back after the challenge expires (48 h) and an accept that turns up later still counts once (test).
- LibGuildSync MINOR 6 -> 8: the guild-only option (above), and the "No player named ... is currently playing" chat notice after addon whispers goes to the debug log (B010 of ProfessionShare, MINOR 7).
- Team setup and the caught list show each companion's TLevel (feature 059): the team roster rows show it instead of the ability, the caught rows instead of the NPC level.

## 0.19.0 (2026-11-29, protocol 1.10, schema 4, LibGuildSync MINOR 6)
- Every character now has its own GuildGames data (feature 060): money pool, items, companions, arena fights, the Final Trap gift, the weekly payout and both Dash games. Before, the shop, food and items were shared by the whole account while casino results counted per character, so gold seemed to vanish or appear when you switched characters (B008). The rope icon, reminder and verbose settings stay shared by the account. After the update, the first character you log in takes over the data saved so far; your other characters start fresh with 20g. An open arena fight or a pending stake stays with the character that made it. Saved data schema 4.
- Fixed: open arena challenges, answers, bets and counter offers (and their paid wagers) could all be wiped by a /reload after switching characters (B009).
- Your other characters' game records are no longer deleted when you play a character in another guild (they hold those characters' casino results), and they are not shown on that guild's boards. `/gg clean` keeps them too.

## 0.18.1 (2026-11-29, protocol 1.10, schema 3, LibGuildSync MINOR 6)
- Fixed: the AZEcaught options page (rope icon and minimal view settings) no longer opens with empty labels and values until you click something (B007).

## 0.18.0 (2026-11-29, protocol 1.10, schema 3, LibGuildSync MINOR 6)
- Fixed: a Magic Trap can no longer catch the same enemy a second time a minute after the first catch (B005). Only the catch items button reached the trap, and it already hid itself for that enemy, so this could not happen in play.
- Every Magic Trap's text now says it never catches a world boss (before, only the Rare Magic Trap said so).
- New item: the Final Trap (feature 058), 9999g, one owned at most. It catches any enemy at once, world bosses too, also one that is not fighting you; never an NPC of your own faction, never in dungeons or raids. `/gg gift` gives one Final Trap, once per account (new optional saved field `caught.gifts`, schema unchanged).
- Fixed: the "only hostile NPCs can be caught" check never applied (B006). The client answers `nil` for a unit you cannot attack and that was read as "unknown"; friendly NPCs are now refused for throws and traps, which matters for the Final Trap (no fight needed).

## 0.17.0 (2026-11-29, protocol 1.10, schema 3, LibGuildSync MINOR 6)
- New game: Survivor Dash (feature 056), a three-lane runner seen from behind with your companion: switch lanes, jump, roll, run up ramps onto train roofs, dodge oncoming trains; one course per server day for the whole guild. Coins pay 10s each into the money pool, up to its own 50g a day; an optional bet on 500/1000/2000 m pays 110/125/150% (pending while the run is open, lost on a /reload; wins count against the daily win limit). New optional record sections `lanes` (distances, own guild board) and `dash` (the staked runs); peers on 1.9 drop both and keep the record.
- Survivor Dash obstacles are original game models fitted into their hitboxes (Deeprun Tram cars as the train, wooden stairs as the ramp, an inn bench as the low barrier, a Zul'Gurub force field or else an iron gate between two gateposts as the high barrier), one ModelScene per piece sorted by depth; a model that is not drawn falls back to the flat textures. Dev: `/ggd lane props|scenes|flat` to review them.

## 0.16.1 (2026-11-28, protocol 1.9, schema 3, LibGuildSync MINOR 6)
- Every 3D creature model (the companion view and the pet view, the collection and guild previews, the arena replay, the team dialog, Companion Dash, the Survivor tower) is now drawn by one shared model view (`UI/ModelView.lua`, feature 057). They keep their sizes, cameras, poses, emotes, turning and zooming. Small differences: a model that finishes loading late keeps its current pose and facing (an arena fighter no longer drops its ready stance or stands up while dead), an arena move a creature has no animation for plays its closest fallback, and the window scale refresh now also re-frames the AZEcaught views. `UI/CompanionModel.lua` and the AZEcaught panel's own model code are gone.

## 0.16.0 (2026-11-28, protocol 1.9, schema 3, LibGuildSync MINOR 6)
- Fixed: a companion no longer switches between its male and female look (or other looks of the same NPC) from one view to the next. A new catch keeps the look of the very creature you caught, and companions caught before get one look the first time they are loaded and keep it. The look is saved and sent to the guild in the existing display field (no protocol change). The Caught list and its preview show each companion's own look.
- The companion tooltip in the collection shows its gender (male / female), as the game told it for a creature seen with that look; the info panel over the preview shows the companion's gender too, not the NPC's. A collection entry remembers the gender of each look it was seen with (new optional field `sx`, schema unchanged).

## 0.15.1 (2026-11-28, protocol 1.9, schema 3, LibGuildSync MINOR 6)
- Fix: Companion Dash no longer makes the client block a protected function when you are attacked while it is open ("blocked ... blamed this addon" in the log). Its keyboard calls are skipped in combat, and a fight start hands every key back to the game, so a run can no longer swallow keys in a fight.

## 0.15.0 (2026-11-28, protocol 1.9, schema 3, LibGuildSync MINOR 6)
- Survivor and Companion Dash no longer draw the pulsing hitbox markers (the ring and orange fill around the Survivor tower, the pulsing gold square glow behind it, the boxes around the runner and the monsters); `UIHelpers.CreateHitbox` / `Shimmer` are gone.
- Putting the companion to sleep stops its running training (no refund), like switching companions; the Sleep tooltip warns while a training runs (feature 053).
- Daily win limit display (feature 051): the limit line above the games is gone; hovering the pool amount explains the limit in detail (won today, cut today, left, reset time, why), and a "!" next to each stake warns when a win would be cut, the stake is above the pool, or it is free play.

## 0.14.0 (2026-11-28, protocol 1.9, schema 3, LibGuildSync MINOR 6)
- Daily win limit and smaller Survivor payouts (feature 051, protocol 1.9): coin flip, slots and Survivor together raise the money pool by at most 500g net per UTC day (the record keeps the real result, the part above the limit is a `cap` ledger entry; play goes on, a win just pays nothing more). Stake 0 is free play in all three. Survivor pays 105/110/120/140% (1:00/1:30/2:00/3:00), endless 105% at 1:00 plus 5% per minute up to 130%; new runs are stored in the record field `tower` (peers on 1.8 drop it and keep the record), the old `survivor` field stays as history in the pool without a leaderboard. From 4:00 monsters grow 2.5x stronger per minute, so no run lasts past 8:00. Coin and slots wait while a Survivor stake is pending. `/gg caught wallet` shows the limit.
- Maintainer-only (i) button at the bottom left of the window (feature 052): its tooltip lists each guild member's live build (HELLO) next to the version their synced record carries, stale records in orange. Fix: at login the own arena section (which carries the version fights compare) is written again when it is missing or from an older build; before, it was only written by arena actions, so members who updated or never used the arena counted as "another version" for everybody.

## 0.13.0 (2026-11-27, protocol 1.8, schema 3, LibGuildSync MINOR 6)
- Survivor and Companion Dash polish (feature 043): game models are no longer cut off (their frames have room around the creature) and are framed again when the window is scaled or shown; the companion seen from above in Survivor is framed by its own size; pulsing outlines show the real hitboxes (the Survivor tower's ring, the Companion Dash runner and monsters). Survivor's target buttons (which overlapped) are one dropdown, and Start is an icon (charge to start, red X to give up, coin to cash out; the word is in the tooltip). Companion Dash's stats and last result sit in a framed box.
- Arena > Guild: hovering a member's row or the companion model shows the same info panel as Collection > Caught (level, rarity, type, combat stats, needs, traits), with the companion's TLevel and hearts on top. The ranking value (NPC level + rarity + hearts) is now called TLevel (training level) everywhere: the guild list, its badge, the companion view and "last week's best"; plain "Level" is only the NPC level. Hovering a fighter in a fight card (Fights page and team picker) also shows its TLevel from when the team was sent (new optional `tl` on each fighter; older teams show none). Your own history with that NPC is shown only if you met it.

## 0.12.0 (2026-11-27, protocol 1.7, schema 3, LibGuildSync MINOR 6)
- Arena fight requests move to the Fights page: a dropdown of the guild members (another version, fewer than 3 companions, in a fight or offline: greyed out with the reason on hover), "Fight!" opens the team picker with your wager, Send plays a swords clash. The fight icon in the Guild view is gone (feature 041).
- Each fighter sets their own wager (at least 1g); the accepting player picks their team and wager in the same picker. Counter offers are gone.
- Side bets go into one pot per fight: the winning side (fighter plus bettors) gets its stakes back plus the losing side's total, split by share; the losing side loses everything. No more fixed odds.
- A decided fight nobody watched settles by itself 1 hour after the fight time (was 24 hours).
- Companion nicknames (feature 042): every companion can be named once, with up to 24 characters. In Collection > Caught, select it and press Rename, then type the name and press the tick (the cross cancels). Clicking the active companion's name or `/gg caught name <text>` does the same. The nickname shows everywhere, and guild members see it in the guild list and in fights, with the species on hover. Each companion also remembers when and where it was caught (zone from the map id, shown in the client's language; only you see it). Companions caught earlier have no record. The fight history keeps NPC ids and nicknames instead of name text.
- Dev build: icons and `/ggd arena` commands for fake events (dummy accept/decline, fake bettors, a late bet, greyed members, expire, reveal, clear).

## 0.11.3 (2026-11-26, protocol 1.6, schema 3, LibGuildSync MINOR 6)
- `/gg caught restore` is gone from the player build (a public code format made it an easy way to forge trained companions); it lives on as the dev command `/ggd caught restore <code>` (feature 040).

## 0.11.2 (2026-11-26, protocol 1.6, schema 3, LibGuildSync MINOR 6)
- Fix: updating from 0.10.x or older no longer loses every catch and the active companion. 0.11.0 and 0.11.1 lost them when a guild member's outdated arena or companion section was dropped during the same load (feature 040).
- `/gg caught restore <code>`: brings back a companion lost to that bug from a restore code built out of a pre-update backup (once per character).

## 0.11.1 (2026-11-26, protocol 1.6, schema 3, LibGuildSync MINOR 6)
- Fix: the game no longer blocks GuildGames in combat ("reserved for the Blizzard UI"). The rope's 28 yard range check used a function the client forbids in combat; the rope and the traps now need the enemy to be fighting you instead (feature 039).
- The rope icon is greyed out while the enemy is not fighting you, and hides on a dead enemy and after a failed throw (it came back after a minute before).

## 0.11.0 (2026-11-25, protocol 1.6, schema 3, LibGuildSync MINOR 6)
- Companion roster (feature 037): every catch is its own companion with its own needs, hearts, arena XP and training; one is active, resting ones are frozen; switching is free (a running training is cancelled); Release lets one go. No more running away on a switch.
- Team arena fights (feature 038): every fight is 3 against 3 in the picked order; the round winner carries its health and effects into the next round; the defender sees the challenger's team in full and picks three in a dialog (also for counter offers); XP per companion that entered plus per knockout; arena buffs work on the whole team, one charge per fight; the dummy fields a team. Their team shows as a carousel (portrait with model, stats, arrows).
- Same-version gate: the arena section carries the addon version; challenges, accepts and counter offers need the same version on both sides; a fight between different versions is void and refunded.
- Protocol 1.6 (arena entries carry a team `t` instead of a fighter `f`, the section carries `ver`); schema 3 (`caught.roster`, `activeID`, `nextID`; progress per companion `ar`); open one-against-one challenges are void and their stakes refunded once.
- Dev: `/ggd caught setup` fills the roster up to three test companions.

## 0.10.0 (2026-11-25, protocol 1.5, schema 2, LibGuildSync MINOR 6)
- Item batch (feature 036), 13 new shop items in four new groups:
  - Charms: Lucky Charm, Steady Hand, Second Chance and Rare Lure, worn in one charm slot.
  - Care: Feast, Squeaky Toy and Care Elixir.
  - Arena buffs: War Paint, Bark Skin and Swift Tonic, built into the published fighter's stats.
  - Games: Dash Shield, Head Start and Survivor Bomb (stake at most 250g).
- Protocol 1.5, additive: the fighter's `bf` (buff ids), the runner `bi` and recent `it`, and the survivor play `it` (item marks). 1.4 peers drop them and compute the same fights.
- Saved data gains `caught.equipped` and `caught.arenaBuffs`; schema stays 2.

## 0.9.1 (2026-11-25, protocol 1.4, schema 2, LibGuildSync MINOR 6)
- The Arena, Shop and Inventory tabs of AZEcaught open only once a companion is chosen (your next catch becomes it).
- Pets and monsters show as icons while their model is not drawn (the UI simulator draws no models).

## 0.9.0 (2026-11-25, protocol 1.4, schema 2, LibGuildSync MINOR 6)
- Companion Dash (feature 035): a runner game. Your companion jumps over and ducks under monsters from your collection in
  front of a parallax landscape; mouse (top half jump, bottom half duck) or Space / arrow keys; the speed ramps up and one
  hit ends the run. 1g per 100 m, at most 50g a day. Guild board of best distances: new optional record section
  `runner = { b, n, weeks, recent }`, protocol 1.4 (additive; 1.3 peers drop it). Saved data gains `runner` (schema stays 2).
- Survivor: the companion stands in the tower's place (from above when the client allows the model camera) and attacks
  whenever a weapon fires; the tower icon stays without a companion. The arena is a grass field seen from above and
  clips projectiles and monsters at its edge.
- Dev: `/gg caught model` reports the model's animations and camera calls and shows the top view for 15 s.

## 0.8.0 (2026-11-25, protocol 1.3, schema 2, LibGuildSync MINOR 6)
- Shop and Inventory tabs in AZEcaught (feature 034): Delicious Meat (50g, every catch roll succeeds for 20 s, a clock
  shows the time left) and Magic Traps (500g normal, 1000g elite, 1500g rare: catch at once without a fight). A bag
  next to the target's rope icon opens a row of the owned catch items. Option "At the target frame": icons next to the
  target frame instead of on nameplates. Saved data gains `caught.items` and `caught.boosts` (schema stays 2); nothing new is sent.
- The AZEcaught tabs are icons (name on hover); AZEcaught is the first button of the game switch.
- Dev: `/ggd caught setup [items|boost]` sets a test start state in one command.
- Project skill `guildgames-new-item` (monorepo `.claude/skills`) for adding items; the catalog guard test checks every entry.

## 0.7.0 (2026-11-25, protocol 1.3, schema 2, LibGuildSync MINOR 6)
- The fighter moved into the Companion view (feature 033): arena level, W/L and XP under the name, the four stat icons
  with their points (10/25) below the need bars, a click trains. Arena > Fighter is gone (Arena: Guild, Fights).
- The need bars are the care buttons: a click on Food, Water, Petting or Energy feeds, waters, pets or sleeps/wakes
  (the four care icons are gone).
- Minimal view: a training button under the pet opens the four stat icons; a click trains, the time shows on the icon,
  a click elsewhere closes them.

## 0.6.0 (2026-11-25, protocol 1.3, schema 2, LibGuildSync MINOR 6)
- `/gg catch` (and the throw binding and rope icon) inside a dungeon or raid now says, in the red line at the top of
  the screen and in chat, that catching does not work there (feature 031).
- The rope is refused at an enemy someone else tagged and at one farther than 28 yards (when the client tells the
  distance; otherwise the throw is allowed as before).
- Arena (feature 032): watch to see the result. A decided fight says "your fight is decided, watch it"; the result,
  the wager, W/L, XP and side bets are settled only after the replay (or by themselves 24 h later).
- Arena: counter offers. The challenged player can answer with another wager (paid at once); the challenger accepts
  (pays or gets back the difference, the fight starts) or declines (both wagers come back). Protocol 1.3 (additive: a
  1.2 peer sees a countered challenge as unanswered).

## 0.5.0 (2026-11-24, protocol 1.2, schema 2, LibGuildSync MINOR 6)
- New minimal view (feature 030): only the companion, round care gauges that fill clockwise, a heart icon, no text.
  `/gg` opens it by default; the top-left icon switches to the full window and back. Options: start view, opacity,
  size, lock, hide in combat (`db.ui.petView`, no schema change). Dev: `/ggd caught hearts <n>`.
- An awake companion plays a random animation it has (roar, dance, laugh, wave, attack, ...) every 90-240 s in the
  minimal view and the companion panel. Dev: `/ggd caught emote` plays one now.

## 0.4.2 (2026-11-23, protocol 1.2, schema 2, LibGuildSync MINOR 6)
- The minimap button is also listed in the addon compartment where the client has one, so GuildGames stays reachable
  when Leatrix Plus or another collector hides minimap buttons (LibGuildSync MINOR 6).

## 0.4.1 (2026-11-23, protocol 1.2, schema 2, LibGuildSync MINOR 5)
- Fix: no addon whispers to members who went offline ("no player named ... is online"); a newer games record to the
  same member replaces one still waiting in the send queue (LibGuildSync MINOR 5, ProfessionShare feature 023).

## 0.4.0 (2026-11-23, protocol 1.2, schema 2, LibGuildSync MINOR 4)
- The minimap button is now a standard LibDataBroker-1.1 launcher shown by LibDBIcon-1.0 (LibGuildSync MINOR 4,
  `Widgets.CreateMinimapButton`), so button collectors (Leatrix Plus "Combine addon buttons", Minimap Button Bag,
  ElvUI, ...) and data displays (Titan Panel, ChocolateBar) find it. CallbackHandler-1.0, LibDataBroker-1.1 and
  LibDBIcon-1.0 are embedded under `Libs/` and loaded before LibGuildSync. Drag with the LEFT mouse button now.
  The position lives in `db.ui.minimapIcon` (LibDBIcon's table); the old `minimapAngle` is not carried over, so the
  button starts at its default spot (185 degrees, dev 165). The counter badge stays.
- Tooltip hint is now "Click: open window. Drag: move."
- Code comments checked against the code across the addon and the library (feature 021, comment audit run by the tests).
- AzeCaught: the steps of the companion tick and the seen-list eviction are named functions (refactor, no behaviour
  change); an unused combat-log constant was dropped from the Catcher.

## 0.3.1 (2026-11-22, protocol 1.2, schema 2, LibGuildSync MINOR 3)
- Fix: the minimap button was drawn inside the minimap; it now sits on the ring outside it, like other addons'
  buttons (LibGuildSync MINOR 3).
- Fix (LibGuildSync MINOR 3): a request from a member whose client still reports realm names ("Name-Realm") was
  ignored as a name mismatch, so that member never received the record; such names now fold to the realm-free name.
- Every HELLO carries the addon version and library MINOR (`ver`, optional field, no protocol change); `/gg comm`
  lists each member's version.

## 0.3.0 (2026-11-21, protocol 1.2, schema 2)
- AZEcaught arena (protocol 1.2): challenge guild members' companions to hands-off auto battles with an optional
  wager; the challenged player accepts or declines; the guild bets on the winner for 5 minutes at odds from the win
  chance; train Attack/Defense/Speed/Vitality, gain arena levels, keep wins and losses, and watch every fight as a replay.
  The Guild list is now a page of the Arena (Guild, Fighter, Fights); a fight icon on another member's pet there opens a
  step-by-step challenge window (matchup, wager, confirm).
  One fight at a time per player; a waiting challenge can be stopped (stake back); Accept/Decline/Stop sit in the Fights list.
- Accept/decline and yes/no buttons are tick and X icons (the word shows in the tooltip).
- Arena replay: the companions attack, flinch when hit and fall dead at 0 health.
- AZEcaught: the Seen tab keeps a history per NPC: how often you met it, how many you killed, caught x of y throws,
  first and last seen (stored with the collection; older entries start at "seen once").
- AZEcaught: the Seen stats are icon badges with small animations (fade in, count up, a pulse and "+1" when a number rises).
- AZEcaught: a catch becomes your companion at once when you have none, so the guild sees it right away.
- The dev build has its own key binding (no "Binding AZECAUGHT_THROW was attempted to be loaded more than once" with live and dev installed).

## 0.2.0 (2026-11-20, protocol 1.1, schema 2)
- Code reorganised like TalentShare (folders by role, shared helpers, naming lints); durations in the companion panel and
  minimap tooltip now read "2h" instead of "2h 0m" (feature 019).
- New game **AZEcaught** (feature 018): catch hostile NPCs and raise one as a companion.
  - Every NPC you fight is added to your collection. Below 35% health a rope icon shows on its nameplate; throw it (icon,
    the "AZEcaught: throw rope" key binding or `/gg catch`) and kill the NPC within 3 s for a chance to catch it (the first catch always succeeds). The chance
    rises from 20% at 35% health to 90% at 10% health; elite, rare, rare elite and boss NPCs subtract 5/10/15/25 points.
    The riskier the catch, the bigger the reward. Kill too slowly and the rope snaps (the icon breaks apart); an escape
    sends rope fragments flying off the target.
  - One caught NPC is your companion, shown as a 3D model. It gets hungry (every 2 h), thirsty (every 1 h), wants petting
    (every 2 h) and sleep (1 h every 4 h), counted in play time only. Food (50s) and water (25s) are paid from the money
    pool; petting and sleep are free. Caring in time earns hearts and a care streak (at most one step per hour), neglect costs them (down into the negatives); two hours
    without food or water and it dies. Switching away from a companion with negative hearts makes it run away.
  - The collection: Caught (no limit) and Seen (every enemy fought, highest level); switching asks first ("stats will be
    reset"). The model always shows the whole body (scroll to zoom). Hovering the model shows everything known about the NPC; its needs and thresholds come from its stats
    (creature type, power type, rarity).
  - The rope icon is round and sits above the nameplate; its ring turns from red to green with the chance and pulses
    at the best moment (with a short ping), turns into a net while the rope is out and shakes just before it
    snaps, a red arrow points at it until your first throw, and it can be
    moved, resized or turned off (Options > AddOns, `/gg caught icon`), and each enemy takes one throw. A throw winds
    up on your character and a moment later the lasso closes on the target itself (on its nameplate; above you when
    the target has none). The care buttons
    are icons, greyed out while not usable, with a short cooldown.
  - A Guild view ranks every member's companion (NPC level + rarity + hearts); the weekly place pays 500g / 300g / 150g /
    25g into the pool. The minimap button shows a badge when a need is due (`/gg notify off` turns it off).
  - Diagnostics: `/gg caught state|log|wallet|chance|collection|verbose|notify|export|probe`, an AZEcaught journal of its
    own (400 lines), warnings and errors also in `/gg debug`.
- **Money pool:** one balance for every game: 20g to start, plus your casino results, catch rewards and weekly payouts,
  minus food and water. **A stake can no longer be higher than the balance** (all games). The balance is shown next to
  the game switch.

## 0.1.0 (2026-11-18)
- The coin flip and the slot machine from TalentShare 0.6.0 are now their own addon, with the same rules, animations and
  leaderboards. They have their own saved data (`GuildGamesDB`), their own prefix (`GGames`) and protocol 1.0, and use the
  shared LibGuildSync-1.0 library. Results from TalentShare 0.6.0 are not imported (fresh start).
- The window is a light overlay: no border and a faint backdrop that only darkens while the mouse is over it.
  Clicks on its empty parts reach the game. The buttons and boxes are flat.
- The guild leaderboard is a sidebar that slides out from the window (arrow button in the header, closed by default).
  Its top three are marked gold, silver and bronze. Hover over a row to see won and lost.
- New effects:
  - coin flip: the coin hovers and rocks while idle and leaves a sparkle trail in the air. A win adds a shockwave,
    sparkles and a rising "+gold"; a loss adds a dust puff and a sinking "-gold".
  - slot machine: each reel flashes when it stops, and every win adds sparkles and a rising payout. Big wins also get
    a shockwave and a gold flash.
  - window: fades in and out; the game panels fade and the leaderboard rows slide in.
- New game **Survivor**: a tower fights waves of monsters, and you bet on how long it survives (1:00 x2, 1:30 x3, 2:00 x5,
  3:00 x10). Every level-up offers three items: weapons (fire bolt, cleave, frost nova) and passives (might, haste,
  armor, vitality, regeneration). It has its own leaderboard and feed. A run left open by a /reload or logout counts as lost.
  **Endless** mode: no end time, every minute doubles the payout (up to x64), cash out at any time.
  10 more ranged weapons: arcane missiles, shadow bolt, multi-shot, chain lightning, fireball, ice lance, smite,
  throwing knives, throwing axe and starfall. A tower holds at most 6 weapons.
  7 more upgrades: volley (+1 projectile), penetration (+1 pierce), reach (+15% area), thorns, deflect (reflects
  damage), barrier (a recharging shield, drawn as a bubble) and leech (kills heal).
- The game switch shows icons (the name is the tooltip).
- Window handles: drag the bottom-left one to move the window, drag the bottom-right grip to scale it (double-click
  resets the size). The window remembers its position and size.
