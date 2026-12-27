# AzeCaught

Catch creatures and raise them as companions, with a coin flip, a slot machine, the tower defence Companion Survivor and the runners Companion Dash and Companion Surfer for your guild, each with its own guild board (today and this week, the top 3 win AzeCoin) and the
latest plays. **For fun only:** the currency is **AzeCoin**, one whole number; the addon never reads, checks or moves
real gold. Stakes are bookkeeping.

WoW Forever (interface 16001). The games started in TalentShare 0.6.0 and moved here with TalentShare 0.7.0. The addon was called GuildGames before: the folder, the
saved data (`GuildGamesDB`) and the zip keep that name, so an update keeps everything.

## Use
- `/gg` opens the window. The buttons at the top left choose the game: AzeCaught (your companion) first, then the coin flip, slots, Companion Survivor, Companion Dash, Companion Surfer and Challenges. They are locked while a game animates.
- **Minimal view:** `/gg` and the minimap button open, by default, a small view with only your AzeCaught companion and
  no text. The round pet sits in the middle, with four round care buttons around its lower half: feed, water, pet and
  sleep. The ring around each button fills clockwise with that need (half a ring = 50%) and is green, yellow or red by
  zone. A click does the care action. The small button at 6 o'clock under the pet opens the training: the four stat
  icons (Attack, Defense, Speed, Vitality); a click on one starts that training, its icon shows the time left and the
  others are greyed out; a click anywhere else closes them. The heart at the top right pulses on a gain and turns dark below 0. The icon at
  the top left switches to the full window and back, at the same screen spot. Hover anything for the details. Options
  > AddOns > AzeCaught set the start view (minimal or full), the opacity (20-100%, full while hovered), the
  size (50-200%), a position lock, hiding in combat (on by default), **always open** (off by default: on, closing
  the full window by Escape or its x brings the minimal view back; only `/gg` and the minimap button hide it) and the layout for several active companions:
  **carousel** (one circle, arrows in its bottom corners with a red badge when another companion needs care; the default)
  or **one circle each** (every circle moved on its own and keeps its spot). The view stays open across reloads, and so does the full window: open before a loading screen, /reload or logout, it opens again once the world has loaded. Every few
  minutes an awake companion does something on its own: a roar, a dance, a wave, a swing, whatever its model can do.
- **Coin flip:** enter a stake in AzeCoin (1 to 100 000), then click a face under the coin: your portrait (heads)
  or the crown (tails) picks that side and flips at once; a click on the coin flips again on the same side. A win
  nets the stake and a loss costs it, with no daily limit. The guild board counts your longest win streak.
- **Slot machine:** 3 reels x 3 rows with 5 paylines (the rows and both diagonals). Three equal symbols on a line pay
  3x to 75x the stake, and lines add up (about 94% return). Click the lever's red knob to spin (Enter in the stake box
  works too); there is no daily limit on wins. Hover the machine to see the paytable. The guild board counts the highest multiplier you hit on one spin.
- **Companion Survivor:** a tower in the middle of the arena fights monsters that walk in from the edges. Every run is endless and
  pays by the time survived: nothing before 1:00, then x1.05 at 1:00 rising linearly (+5% a minute, in whole percent
  steps) to x1.5 at 10:00, where the payout stops rising. The run goes on after 10:00 for the guild board. **Cash out**
  (the Give up button once 1:00 is reached) takes the percent reached at any time; if the tower falls, the percent
  reached is still paid; before 1:00 the stake is lost. The timer turns gold once 1:00 is reached; the run
  shows no percent, the result shows what was paid. The start icon sits on the stake line.
  The stake and the percent reached are kept in the saved data, so a /reload or logout mid-run pays what was reached.
  Closing the window pauses the run.
  The tower starts empty: the run opens with the first cards (at least one of them an attack, and so on until the tower
  owns one) and waits for the pick. Every level-up pauses the run and offers up to five abilities (fewer when fewer can
  still level) in three groups, at most five of each. Every menu uses the same picture cards (also on the skills page):
  the name, the icon in a ring of its group's colour and level pips. Hover or focus a card and the text box above the
  cards shows the group, "New! 3/5" (the group slot a new ability fills) or its next level, and what it does. The
  timer and the bomb hide while a menu is open; six or more cards take two rows and hide the HUD rows under them:
  - **Attacks** (13): fire bolt, cleave (melee), frost nova, and the ranged arcane missiles (homing), shadow bolt
    (piercing), multi-shot (arrow fan), chain lightning, fireball (explodes), ice lance (pierces and slows), smite and
    starfall (strike from above), throwing knives (spiral) and throwing axe (flies out and comes back).
  - **Upgrades** (15) make owned abilities better and are offered only while the tower owns something they upgrade:
    might (+20% damage), haste (faster attacks and barrier, revenge needs less damage), volley (+1 missile, chain
    jump or strike for every ranged attack), penetration (+1 pierce), reach (+15% area, thorns included), venom spikes
    (thorns and deflect poison attackers), bramble ring (thorns reach monsters before they touch), siphon (thorns,
    deflect and venom damage heals), bulwark (a bigger barrier that refills sooner and faster), retribution (a
    breaking barrier explodes), overgrowth (healing at full health becomes a green shield of up to 10% of maximum
    health a level; also offered with undying).
  - **Passive effects** (11) act on their own: armor, vitality (+25 maximum health, and 1 more for every tower level
    reached), regeneration, thorns (damage to monsters touching the
    tower), deflect (turns damage away and hits the attacker with 3x of it), barrier (a shield that refills after 3 s),
    leech (kills heal), revenge (every 30 damage taken strikes back around the tower), last stand (below 40% health:
    less damage, more healing), frost aura (monsters near the tower are slower) and undying (once per run the tower
    rises again, 2 / 2.5 / 3 s without damage and with a full overgrowth shield). The bramble ring reaches 10 px a level
    and roots a monster entering it once.
  **Elements and paths:** at tower level 5 and every 8 levels after (13, 21, ...), after that level's cards, the run pauses for
  the element menu: 3 element cards (fire, frost, storm, shadow, earth, arcane), then a card for every owned attack and
  for thorns, deflect and revenge that has no element yet (Back returns to the same 3 elements). The picked ability
  carries the element for the rest of the run: fire burns, frost slows, storm arcs to another monster, shadow heals the
  tower, earth makes kills quake, arcane adds reach (hover a card for what it does to that ability). Its HUD icon wears
  a ring in the element colour. An ability is never offered its own element (no fire fireball). A prompt level with no
  free ability is kept (one at most) until a new attack or thorns, deflect or revenge is taken.
  Between them, at levels 9, 17, 25, ..., the path menu: "Choose a path" shows a card for every owned ability that
  has paths and none taken yet (any level); a card shows that ability's two paths, Back returns to the abilities. A path
  is a sidegrade that changes how the ability plays, kept for the rest of the run; from then on the ability is named
  "Ability - Path" (hover text, HUD icon). Every attack has two paths, and so do vitality, thorns, barrier, revenge and
  undying; the path's hover text gives its numbers, and the skills page lists them all per level. Examples: fire bolt -
  volcano (bolt kills raise volcanoes that spit fireballs) or fire bolt - ring (the bolts circle the tower instead of
  flying); cleave - infinite (a blade runs a lying 8 round the tower) or cleave - knockout (blocks sweep the circle and
  knock monsters far back); vitality - heartwood or colossus; undying - phoenix or eternal.
  A path level with no such ability shows "No abilities with a path left" over a red X and goes on by itself.
  When nothing can level any more, the card is a plain heal (+25 health).
  While the tower is young the monsters are frail: through tower level 5 a spider has about half its health, so most
  level-1 attacks kill it with one hit; from level 6 they quickly catch up with the time.
  From 12:00 every new monster is steadier: knockback, pulls, roots, stuns and walls move or hold it less and less, so
  a build that holds the pack off still ends in the long run.
  From 4:00 the monsters grow much stronger every minute (x2.5); from 6:00 only x1.05 a minute, so long runs still tell
  players apart on the guild board, and every run still ends (the best builds last about 13 minutes). At most 120
  monsters are alive at once, and every one of them is drawn; more wait at the edge until a place frees up.
  With a companion, your companion stands in the tower's place and attacks whenever a weapon fires. The guild board
  counts the longest time your tower survived (the game has no waves).
- **Companion Dash:** your companion runs through a scrolling landscape; the monsters you have found or caught come at
  it. Click the top half of the play area to jump (hold for a higher jump), hold the bottom half to duck under flying
  monsters (Space / Up and Down work too). The speed keeps rising for two minutes; one hit ends the run. The start icon below starts a run and
  gives it up while it runs (the distance reached counts). No stake and no pay per run: the guild board counts your longest run (today and this week) and shows the recent runs. Needs an active
  companion.
- **Companion Surfer:** your companion runs away from the camera on a three-lane track. A/D (or Left/Right) switch lanes,
  W (Up, Space) jumps over low barriers, S (Down) rolls under high ones (in the air: falls fast, then rolls); clicks in
  the left or right third switch lanes, the middle jumps (top half) or rolls (bottom half). Standing trains block a
  lane: switch lanes, or run up the ramp in front of one onto its roof (jump from roof to roof). From 500 m trains also
  come towards you. A head-on hit ends the run; hitting a train from the side is a stumble: you bounce back and slow
  down, and Hogger chases you for 8 s: a second stumble in that time ends the run. Coins are counted but pay nothing; the
  guild board counts your longest run. Optional bet: pick a target
  (500 m 110%, 1000 m 125%, 2000 m 150%) and a stake; reaching it pays when the run ends, falling short, giving up or a
  /reload loses the stake (wins count against the daily win limit). The start / give up icon sits on the stake line;
  below it your best distance and your places on today's and this week's board, on two lines. Everybody runs the same course on a server day.
  The guild board shows the best distances and the recent runs. Needs an active companion.
- **First steps tour:** a red arrow leads new players through every part of the addon with a short note at each stop. Next
  and Back open the places, the cross ends it. Later, things that show up for the first time get one tip each. Start it
  again with `/gg tour` or in Options > AddOns > AzeCaught ("Show the tour"); `/gg tour off` ends it.
- **AzeCaught:** catch NPCs and raise one as a companion.
  - Every hostile NPC you fight lands in your **collection**. When one is below 35% health, a rope icon shows on its
    nameplate. Throw the rope (click the icon, bind "AzeCaught: throw rope" in the key bindings, or `/gg catch` in a
    macro) and kill it within 3 seconds for a chance to catch it. Your very first catch always succeeds. One throw per
    enemy. Catching does not work in dungeons and raids: a throw there says so on screen and in chat. The enemy must be your
    own kill (not tagged by someone else) and fighting you: until it does, the icon is greyed out. After a failed throw or the enemy's death the icon goes away. The icon's ring stays plain until you throw, then fades from green to red as the chance falls (its tooltip names the best chance); until your first
    throw a red arrow points at it. Kill too slowly and the rope snaps. Move, resize or hide the icon in Options >
    AddOns > AzeCaught (or `/gg caught icon on|off|x|y|size|reset`). There, **At the target frame** puts the
    rope icon and the catch items next to the target frame, for your target only, instead of on the nameplates
    (`/gg caught icon target on|off`).
  - **Shop** (the coin flap at an innkeeper's dialog) and **Inventory** tab: buy items with the money pool, see and use what
    you own. The Shop closes with the dialog, in combat and in a duel. Catch items:
    **Delicious Meat** (13 AzeCoin: every catch roll succeeds for 20 seconds, everywhere; a small clock shows the seconds
    left), **Magic Trap** (125: catches a normal enemy at once, at any health, without a fight), **Elite Magic Trap**
    (250: normal or elite) and **Rare Magic Trap** (375: normal, elite, rare or rare elite); none of these catches a
    world boss. The **Final Trap** (2500 AzeCoin, one owned at most) catches any enemy, world bosses too, also one that is not
    fighting you, but never an NPC of your own faction. `/gg gift` gives one Final Trap, once per character.
    - **Charms** (75 AzeCoin each, owned once): one charm slot in the Inventory (Equip / Take off, free). **Lucky Charm**
      (catch rewards +10%), **Steady Hand** (the best moment lasts 1.5 seconds after the throw instead of 1 second), **Second Chance** (when the
      rope slips off because the enemy died too late, you can throw once more at it), **Rare Lure** (elite and rare catches pay +25%).
    - **Care** (1 AzeCoin each, up to 100 of each): **Feast** (hunger and thirst to full), **Squeaky Toy** (affection to
      full), **Energy Drink** (energy to full), **Care Elixir** (hunger, thirst and affection don't drop for 4 hours).
      Feast, Squeaky Toy and Energy Drink use themselves: when a need of an active, awake companion is about to turn
      critical, an owned item that fills it is used on it (a chat line says so), so no streak breaks and no heart is lost.
      **Heart Medallion** (200 AzeCoin, at most 2 bought per UTC day; rewarded ones don't count): Use gives the shown
      companion 1 heart (also asleep; it counts for the TLevel like a heart from care).
      **Campfire Kit** (100 AzeCoin): Use rests the party anywhere like at an inn (wounds healed, fainted ones up, all
      needs full); refused during a duel or when the party is already rested. Never used on its own.
      A click on a companion's heart (the AzeCaught panel or the pet view) opens its **heart history**: the last 50
      changes with time, reason (fed, watered, petted, neglect, Heart Medallion ...), +/- and the hearts after it;
      neglect losses in a row share one line ("x3"). Kept per companion, never sent to the guild.
    - **Trinkets** (owned once, one trinket slot in the Inventory beside the charm slot: Put on / Take off): **Sleeping
      Bed** (700 AzeCoin: an active companion whose energy turns critical goes to sleep on its own, without hearts; never
      during a training or a duel; a companion you wake stays awake until its energy was out of critical once),
      **Field Surgeon's Satchel** (700: wounds of the party heal at 50% per hour instead of 25%) and **Heart Locket**
      (900: the first heart each companion would lose to neglect per UTC day is kept; the heart history shows it with 0).
    - **Arena**: **War Paint** (63 AzeCoin: attack +10% for 3 fights), **Bark Skin** (63: health +10% for 3 fights), **Swift
      Tonic** (25: speed +25% for one fight). A fight is used when your fighter is sent (a request or an accept); the
      buff icons show next to the fighter for everyone.
    - **Duel items** (used from the Items menu of a companion duel, at most 3 per fight, each uses your turn; items come before moves):
      **Healing Draught** (20 AzeCoin: heals the active companion by 35% of its health; not at full health),
      **Greater Healing Draught** (50: the same with 65%, for long boss duels),
      **Smelling Salts** (40: a fainted companion of your team gets up with 25% and waits on the bench; you pick it
      from round portraits), **Phoenix Feather** (90: the same with 60%), **Rallying Horn** (30: attack +2 stages),
      **Stoneskin Flask** (30: defense +2 stages), **Throwing Caltrops** (25: a physical power-40 hit that never misses),
      **Purifying Salts** (25: removes burn, poison, bleed, decay, silence and taunt and undoes lowered stats) and
      **Mirror Shard** (80: your companion uses the opponent's last move with its own strength; not a move that charges
      first, not twice in a row). An item is only used up when the duel took it. The draughts, the salts and the feather
      also work outside a duel, from the
      **Items** tab of the Abilities view (next to the spellbooks): a click heals the companion shown by 35% / 65% or gets a
      fainted one up with 25% / 60%; a greyed icon says why not (none owned, full health, not fainted, a duel runs). The same tab also
      uses the care items and the Heart Medallion on the companion shown.
    - **Games**: **Dash Shield** (3 AzeCoin: the next Companion Dash run survives one hit) and **Head Start** (1: the next run
      starts at 200 m; those 200 m do not count on the guild board), armed with the two buttons beside the start icon; **Survivor Bomb**
      (25: a button during a Companion Survivor run with a stake of at most 250 AzeCoin, clears every monster on the screen, once per
      run). Runs that used an item carry a bag icon on the boards and in the feeds.
    Catches with items pay the normal reward (a trap: that of a best-moment catch). While you own catch items, a small
    bag sits next to your target's rope icon (also at full health): click it for a row of your catch items, click one
    to use it (a trap on the target), click anywhere else to close it. A refused trap is kept.
  - The chance depends on how fast the enemy dies after the throw: 90% within 1 second, falling evenly to 20% at the end
    of the 3 seconds (the health does not count); elite, rare, rare elite and boss NPCs subtract 5, 10, 15 and 25 points. A catch pays a reward into the money pool (whole AzeCoin): the riskier the catch, the more.
  - The collection has two sections: **Seen** (every enemy you fought with its highest level and how often you met it,
    the 100 seen most recently) and **Duels** (the NPCs and players you dueled). The preview and the hover panel show
    the history: seen, killed, caught x/y, first and last seen. The **box icon** before them opens your party anywhere
    (see Companion box below).
  - Hover the model to see everything known about the NPC. Its needs come from its stats: e.g. beasts are hungrier,
    undead and mechanical companions never get thirsty, rage users and rare NPCs get needy sooner.
  - Every catch is its own companion in your **roster** (no limit; duplicates count). You carry a **party of up to 6**; every other companion waits in the **companion box** (see below).
    A new catch joins the party while it has room, else it goes into the box (the catch message says so). Every party member
    lives on its own: needs, hearts, streaks, XP, its own training and death. Resting companions are frozen: no
    needs, no death. The Companion view shows the active ones as a carousel: arrows beside the model and one dot per
    companion (gold = shown, red pulsing = needs care, a click shows it). Care, care items and training act on the
    companion shown or clicked. The first one of the party is your **main companion**: the games (Companion Dash, Companion
    Surfer, Companion Survivor) play with it, it starts a duel, and it is shown after the login. The duels use the whole party. The guild sees your
    strongest active companion (highest TLevel).
    Every companion can be given a nickname **once** (up to 24 characters): right-click it in the companion box and
    choose **Rename**, type the name and press the tick (the cross cancels). The same works by clicking the shown
    companion's name or with `/gg caught name <text>`. Guild members see the nickname in the guild list and in fights, with
    the species on hover. Hover over the name (or its portrait in the companion box) to see where and when it was caught (companions caught
    before 0.12.0 have no record of it). In play time only, the active one needs water every hour, food every 2 hours,
    petting every 2 hours and 1 hour of sleep every 4 hours; the bars show the thresholds.
  - **Companion** view: a click on a need bar cares for it (Food bar feeds, Water waters, Petting pets, Energy puts it
    to sleep or wakes it; hover for the price). Under the name: the arena level, wins/losses and an XP bar (hover for
    the stats and the ability). Below the bars: the four stat icons with their trained points (e.g. 10/25); a click
    trains that stat.
  - Food and water cost 1 AzeCoin each from the pool; petting and sleep are free. Care in time earns hearts (red heart counter) and a care streak (at most +1 per hour);
    a critical need costs a heart every 10 minutes, into the negatives. Two hours without food or water and it dies.
  - **Guild** view: everyone's companion, ranked by its **TLevel** (training level = NPC level + rarity + hearts; each row
    shows it and the hearts as icons with numbers, large ones short as "1.2k"). The highest
    TLevel of the day and of the week is the sixth guild board (see Guild boards). The minimap button shows a badge when a need is due; `/gg notify off` turns reminders off.
  - **Arena:** every fight is **3 against 3**. Request a fight on the **Fights** page: pick a guild member in the
    dropdown (members on another version, with fewer than 3 companions, in a fight or offline are greyed out; hover
    says why), then **Fight!** opens the team picker: your three companions in fighting order and your wager (at least
    1 AzeCoin). Send takes the wager and crossed swords clash. The other player accepts in the same picker: your team in a
    carousel (stats, ability, buffs), their three and **their own wager** (any amount from 1 AzeCoin); or
    they decline. **Both fighters stake the lower of the two wagers:** if you offer 100 and they answer 50, both stake
    50 and your other 50 come back to your pool as soon as your client sees the accept (once). The first of each side fight; the winner stays in with its health and running effects and meets
    the next one; the side without fighters left loses. Every companion that entered gains XP (more per opponent it
    beat). Both players need the **same AzeCaught version**, otherwise requests and accepts are refused. 5 minutes
    after the accept the fight is decided on its own (no input: stats, arena level, training, hearts, needs and the
    creature type's ability decide). In those 5 minutes the rest of the guild can bet on either side (one bet each).
    **The pot:** each fighter's wager is the first stake on their own side, every bet joins its side; the winning side
    gets its stakes back plus the losing side's whole total, split by each stake's share. The losing side loses
    everything. Train Attack, Defense, Speed or Vitality in the Companion view or the minimal view's training button
    (1 AzeCoin per started 8 trained points, energy and 10 minutes of play time per point) and gain XP and arena levels. The Arena view has the Guild
    and Fights pages. A decided fight shows "watch!": its result, the pot and the bets are paid only after you watched
    the replay in the Arena view (`/gg arena`), or on their own an hour after the fight.
- **Companion duels:** target a guild member near you and click the crossed swords next to their name (both need
  the same AzeCaught version, and both need a companion; not in combat, not in a raid, battleground or arena). In a
  5-player dungeon the distance does not matter: anyone in the dungeon can be invited. They get a prompt (Accept /
  Decline, 30 s). Each side's whole party fights, in party order, with no pick step (the other side's team stays
  hidden, only how many there are). The fight has its own window: the opponent's companion top right, yours from
  behind bottom left, each with health, team dots and an icon row (block, attack and defense stages). Every round both
  sides choose at the same time and in secret (60 s, the ring turns red in the last 10 s), then the faster companion acts
  first: a switch comes before items, items before moves that always act first (Block), those before all others; quick
  moves count with 1.5 times the speed, slow ones with 0.7 times. A companion that faints before its turn loses it. Your choices: **Fight** opens your companion's four moves (first Attack, Block,
  Defense Up, Attack Up; a greyed one says why in its tooltip), **Switch** sends in another companion, **Items** uses a battle item (at most 3 per fight,
  each uses your turn), **Give up** asks first. Every move plays with poses, particles and floating numbers. A fainted companion is replaced from the switch
  list. The end shows Victory, Defeat, Draw or Duel cancelled for 5 s. Duels cost nothing and change no stats; leaving
  or running out of time loses the duel (if neither side chose, nobody wins). Combat pauses them by default: while either player fights, the timers stand, a
  Paused box names who is in combat, and the duel goes on when both are out of it (5 minutes paused in total end it
  without a winner). The inviter's choice counts for both (a pause icon on the invite); against NPCs your own does.
  Options > AddOns > AzeCaught > Companion duels: invites on/off, battle effects full or reduced, in combat
  pause or end the duel.
- **Duels with other guilds:** optional, asked once after the login (options: Companion duels). The crossed swords then
  also appear at nearby players of another guild, or without one, who said yes too. Same rules as guild duels. The
  invite shows their guild and has a Block button; blocked players are listed in the options. The first win of the day
  pays 20 AzeCoin (a surrender does not). The Arena view keeps a list of these opponents. Everything else stays in the guild.
- **Duel level ("DLvl"):** every fight context (duel plate, NPC duel icon, team picker, Abilities tab, roster row,
  a creature's info panel) shows one level for a fighter's strength: the level of an untrained normal creature with
  the same strength (attack and defense count twice, speed once), so rarity, training, arena level, hearts and buffs are all in it. Rarity adds only a
  little (elite x1.05, rare x1.1, rare elite x1.2, world boss x1.3 on the combat stats). The arena level and the TLevel
  stay in the tooltips.
- **Abilities and spellbooks:** 100 duel abilities over 8 elements and 4 rarities (cooldowns, misses, strengths and
  weaknesses by creature type, damage and healing over time, stun, sleep, shields, counters, arena fields). A
  companion knows 4 moves. The AzeCaught tab **Abilities** (book icon, next to Companion) shows one companion at a
  time (arrows through your roster) with its type, weakness and resistance, its 4 move cards and your spellbooks.
  Click a card to replace that move: choose a spellbook, compare old and new (green and red arrows), **Learn**; the
  old move and the book are gone for good. Some creature types learn abilities others cannot. Books come from weekly
  tasks (below), the Shop's **Spellbooks** section (at an innkeeper) and the **Mystery Tome** (200 AzeCoin in the Shop's item list: Use
  turns it into a random book, 75% common, 20% rare, 5% epic), and are not giftable; no teaching during a duel.
- **NPC duels:** target an NPC you cannot attack and click the crossed swords right of its nameplate (or the target
  frame), like for a guild member; greyed with a badge when too far away (about 28 yards) or in combat. Turn the icon
  off in Options > AddOns > AzeCaught > Companion duels or with `/gg caught duelicon on|off`. Its team is the same every time and for everyone (seeded by the NPC, its zone and level). The first win
  pays your team XP and 5 + level / 4 AzeCoin, once per NPC; the tooltip shows its team and your record.
- **NPC duel dialogue:** the click opens a small dialogue window first: the NPC introduces itself (a boss names the team
  you will face), page by page with the arrow; on the last page reply "Let's fight!" to start the duel or leave
  (Escape, the X, or entering combat also leave). Some NPCs have their own lines (for now Lady Sylvanas Windrunner and
  Archimonde) and say something in chat after the duel; all others use a dialogue of their tier. Dialogue is English
  only for now; the lines live in `Core/Data/NpcDialogueData.lua` (dev: `/ggd npcdialog [npc id]` previews one).
- **Boss NPC duels:** elite, rare and world boss NPCs field elite creatures, +1 / +2 / +4 arena levels (shown in DLvl).
  A world boss fields six, led by itself with abilities of its class; a "??" level fights at the highest level known
  for it (a world boss at least 63). Its first win pays double and gives its **boss trophy**: listed in the inventory,
  marked in the Collection's Duels list, and shown on the **trophy shelf** (the trophy icon under the Collection list;
  found but unbeaten bosses greyed).
- **Wounds:** after an NPC duel with a winner, each companion that fought keeps the health it ended with and starts its
  next NPC duel with it. It recovers 25% per hour of play while all four needs are in their ok zone (resting
  companions recover by the needs they went to rest with). At 0 it has **fainted**: greyed with a badge, it cannot fight
  NPCs until healed at an innkeeper. Health shows as a ring in the round pet view, a Health bar under the need bars, a
  bar in the Abilities view and in the collection and NPC duel team lists, and a line in the companion tooltip; at
  full health nothing shows. Guild duels and the arena always start at full health and do not wound.
- **Innkeepers heal:** talk to an innkeeper (any one that can set your hearthstone) and a green rest tab shows on the
  right edge of its dialog; its tooltip counts your wounded and fainted companions. A click opens the dialogue window,
  where the innkeeper talks about your companions; "Please, tend to my companions." heals and revives all of them for
  free and fills their water, food, petting and energy to 100 %, and each healed companion gets up in the portrait one
  after another (a click skips it). Only the party is healed; the box is not touched. Not during a duel.
- **Companion box:** the innkeeper's dialog has a second tab (box icon) that opens the companion box: your party as a
  belt of six sockets on top, the box as a ring of 3D portraits below (pages, an icon sorts by newest / level / rarity
  / type). Drag a box companion onto a socket to add it or swap it with the one there, drag a party member onto
  another one to swap their places or onto the ring to store it. Dropping on the gate in the ring's centre, or right-click > **Release**, lets a
  companion go for good (it asks first). Moves are free. Boxed companions are frozen: no needs, no wounds, no training
  (a training stops when its companion goes into the box). Not during a duel or in combat; it closes with the dialog.
  The box icon in the Collection opens the upper part anywhere: drag to change the order of your party (place 1 leads
  the duels). The spyglass there shows the box below it, to look at only: swapping and releasing need an innkeeper.
  On the road, a (Greater) Healing Draught, Smelling Salts or a Phoenix Feather from the Abilities view's Items tab helps
  one companion; a Campfire Kit rests the whole party.
- **Creature library:** NPC teams come from a creature library shipped with the addon, built from real player data.
  When the addon's maintainer asks, your client sends the creatures you have met (npc id, level, look, creature type,
  sex, names; nothing about you or your characters) after a short pause and says so in chat. Turn it off in the options
  (Companion duels: "Share creature knowledge").
- **Dungeon bubble:** inside a Classic dungeon a round, softly glowing bubble shows in the lower middle of the screen.
  Hover it for the dungeon and its number of bosses; a click opens the **boss ring**: the bosses fly in as round
  portraits, clockwise in fighting order. Beaten bosses are green with a check, the next one glows (hover for level,
  rank and state), the rest are locked. A click on the next boss opens its **dialogue** (like the NPC
  duel dialogue; English lines); its Fight reply starts the **boss duel**: the boss fights last in a team of its
  dungeon's creatures, stronger than ordinary NPCs. Each boss opens only after the one before it is beaten (per
  character, it never resets); a first win pays the boss coins and its trophy, a loss can be retried at once. The first win also **catches the boss**: a window
  shows it with a glowing rope, a click throws it and the boss joins your companions (closed without a click, the
  ring shows the boss with a rope until you catch it). The last two bosses of a dungeon each have their own legendary **boss move** (Herod's "Whirlwind", Cookie's "Stew"),
  learnable by companions of the boss's creature type: some leave something that waits (a mark, a trap, a pot, vines on a
  side), some are combo moves whose card turns gold at their moment. Every other boss uses a common, rare or epic ability;
  the boss fights with its move. The catch
  gives the **book** of that move: after the catch animation the book grows out of the rope in a holy aura, a click takes it
  with a big "You received" (it is in your bags from the catch on, also when you close the window early; a full stack
  keeps the catch but not the book). On a legendary shop day the second legendary slot sells a boss book. Their tooltips
  say where they came from. Escape, a click outside, combat or leaving the dungeon close it. Drag it anywhere (the
  spot is kept for the account); Ctrl-click hides it until your next visit. It hides in combat and outside dungeons. Onyxia's Lair and Hyjal Summit have the bubble too; the other raids do not yet.
- **Dungeon browser:** AzeCaught > collection, the small dungeon button after "Duels" opens a full-screen map of
  every Classic dungeon, by level. Each dungeon is one icon with its beaten count (a rope while a catch waits, a crown
  when every boss is caught); hover it for the level range and your results. Drag to move the map. A click on a
  dungeon shows its boss ring around the icon (hover a boss for its level, boss move and the days you beat and caught
  it); a click on another dungeon switches, a click on the open one or on empty map closes it. Nothing there starts a
  fight or a catch: that stays inside the dungeon. Onyxia's Lair and Hyjal Summit are open; the other raids stand locked on the map ("not supported yet"). Opened
  inside a dungeon, it starts on that dungeon's ring. Escape, the close button or combat close it.
- **Spellbook shop:** the innkeeper's Shop > Spellbooks offers 10 books a day, the same for the whole guild: every rarity every
  day (5 common, 2 rare, 2 epic, 1 legendary); on about one day in seven a dungeon boss's book takes the second epic
  slot, marked with a gold star on the shop flap until you open it). Prices 100 / 300 / 800 / 2000 AzeCoin; each offer once per character per day. New books at 00:00 UTC (the
  clock shows when); a row with a warning sign is a book none of your companions can learn yet.
- **Challenges (world events):** every week (Monday 00:00 UTC) brings 4 tasks out in the world and one timed run, the
  same for every member. Tasks count kills of enemies that fought you (some only beasts, undead, spiders or scorpids,
  dragonkin, giants and elementals, elites, rares, enemies 3+ levels above you, level 1 enemies, any enemy while your health is below 25%), NPCs you talk to,
  dance with (a plain `/dance` on a targeted NPC) or beat in a companion duel (each NPC once a week), yards walked on
  foot (in total, or 100 yards in each of several zones), yards swum and fishing catches; they count **only while you are not in a group**. A goal task pays its reward once when you reach the target (up to 60 AzeCoin) and keeps counting:
  after the week the top 3 of everyone who reached the target get 90 / 60 / 40 on top. Some goal tasks also pay a
  duel spellbook (its icon on the task row; the same book for everyone that week). From 2026-12-16 (00:00 UTC) a fifth,
  special task joins every week: **Kiss 15 NPCs** (target an NPC and type a plain `/kiss`; each NPC counts once a
  week, a kiss with a name after it does not) pays **25 Heart Medallions** instead of AzeCoin. Best-of tasks (highest
  multikill, longest walk, longest kill streak: kills in a row without dying or joining a group) pay the week's top 3 (90 / 60 / 40). The **active challenge** is a 5-minute run you start once a week from the
  Challenges panel (its button counts "3, 2, 1", then reads Running, Done after the run, or Solo only while grouped
  with the reason in its tooltip; for example the most kills, NPCs talked to, yards on foot, or **Bunny hop**: jumps,
  each after 3 yards on foot since the last counted one); joining a group ends it, a /reload does not; the week's top 3 scores win
  225 / 150 / 90. The best-of task **Perfect circle** has its own Start on its row: after "3, 2, 1, Go!" the spot
  you stand on is the centre; walk out at least 25 yards (the display turns green), then walk a loop around it on foot
  while the display shows your radius, how far off you are and the loop so far. Stop (on the banner or the row's
  button, which counts down and then reads Stop) or 60 seconds end the attempt;
  one full loop is needed, the roundest circle of the week wins (a tie goes to the bigger circle), and you can try as
  often as you like. A mount, a group, a loading screen or a zone change aborts it. Click a task (or the run card) to see every member's progress. Completions show a banner with a
  sound; if you turn it on, yours also post one line to guild chat (out of combat; off by default). All three are on
  the options page (Options > AddOns > AzeCaught > Challenges).
- **Guild boards:** six boards, one per game: Companion Dash (longest run), Companion Survivor (longest survival), Companion Surfer
  (longest run), Coin flip (longest win streak), Slots (highest multiplier) and TLevel (highest companion TLevel). Each
  has a **Today** board (UTC day) and a **This week** board (Monday 00:00 UTC); switch them above the board. Free plays
  count like staked ones. When a period ends, places 1-3 are paid once: daily 60 / 40 / 25 AzeCoin, weekly 300 / 200 /
  120. Your own client pays you, 10 minutes after the period ends (or at your next login), by the guild records it
  holds, so two members can see a slightly different order if one has not synced everything yet.
- **Money pool:** one balance in AzeCoin for all games: 20 to start, plus your casino results, catch rewards and guild
  board rewards, minus food, water and the shop. After the update every old gold balance counts 1 gold = 1 AzeCoin
  (the part below 1 AzeCoin is dropped once). **Click the pool amount** for the wallet history: the last 60 bookings
  (catches, care, shop, training, arena, guild board rewards, daily limit cuts) and each game's last 20 plays, newest
  first. You cannot stake more than the balance. It is shown in the bar at the bottom of the window.
- **Per character:** the money pool, items, companions, arena fights, the gift, the guild board payouts and both Dash
  games belong to the character that earned them; switching characters never moves AzeCoin or items. The rope icon,
  reminder and verbose settings are shared by the account. After updating from 0.18 or older, the first character you
  log in takes over the data saved so far; your other characters start fresh with 20 AzeCoin (an open arena fight or a
  pending stake stays with the character that made it).
- **Daily win limit:** Companion Survivor and Companion Surfer each have their own limit: their wins can raise your pool by at
  most 500 AzeCoin a day (coin flip and slots have none: high risk, high reward) (net: a loss in that game makes room again; the day starts at
  00:00 UTC). Hover the pool amount for the details (won today, what was not paid, what is left, when it starts again and why). A "!" next to the stake warns before you play: orange when a Companion Survivor or Companion Surfer win would be cut or the limit is reached, red when the stake is more than your pool, grey for big wins that would be cut and for free play; hover it for the reason. You can keep
  playing at the limit, but a win pays nothing more that day; the guild boards still count. A stake of
  0 is free play: nothing is won or lost, but the play counts on the guild board. The coin flip and slots wait while a Companion Survivor run
  with a stake is open.
- **Window:** the icons at the top left switch the game (hover for the name); the AzeCoin balance sits in the bar at
  the bottom. Drag the handle in the bottom-left
  corner (or the header) to move the window; drag the grip in the bottom-right corner to scale it, double-click it to
  reset the size. Position and size are saved. The gold **?** left of the grip opens the change log (every version,
  newest first).
- `/gg tour [off]`: the first steps tour
- `/gg version | comm | hello | debug [n] | trace [n] [problems] | clean [confirm] | locale [code|auto]`
- AzeCaught diagnostics: `/gg caught state | log [n] [filter] | wallet | chance | collection | dump [unit] | verbose on|off |
  notify on|off | export | probe | model` (`model`: the companion model's animations and camera, shown for 15 s). Every catch logs everything the client tells about the NPC (`/gg caught log 1 catch.dump`). The journal keeps the last 400 AzeCaught steps (throws, rolls with every factor, care, hearts, money).

## How it syncs
Every guild member running AzeCaught shares one record of results (copper amounts, the last 4 weeks and the 20 latest
plays per game). A play is decided and **stored before** the animation runs, and is then announced with a coalesced
HELLO (at most one every 30 s). Everything goes over the guild channel: peers ask for the record there and one answer
serves every member who is behind (since 1.0.0; version 0.x cannot sync with 1.0 and later). Only the
author of a record can send it, and every record is validated (shape, bounds, internal consistency). Results are
self-reported, so the guild has to trust its members.

The comms layer is **LibGuildSync-1.0** (embedded under `Libs/LibGuildSync`, shared with ProfessionShare): chunking, one
send budget for every addon that embeds it, the guild-only gate, record pulls with retries. Protocol:
[docs/protocol.md](docs/protocol.md).

Duels with other guilds use a second, separate channel (prefix `GGDuel`), only after the player said yes: a hidden chat
channel says who takes duels, the duel itself goes by addon whisper. No records travel there.

## Development
- Tests: `luajit tests/run.lua` (needs `Libs/LibGuildSync`, created by deploy; `--repo-only` makes just that link).
- Deploy (from the repo root): `python tools/pipeline/deploy.py guildgames [--watch]`. It copies the dev build into
  `AddOns\GuildGames-Dev` (generated `GuildGames-Dev.toc`, Bindings.xml with the dev names from `tools/pipeline.json`),
  links `Libs\LibGuildSync` to `..\libguildsync\LibGuildSync` for the tests and writes the git-ignored repo copy of the
  dev TOC. The game runs the copy: re-run (or keep `--watch` running) before `/reload`. The dev build uses `/ggd`,
  `GuildGamesDevDB` and prefix `GGamesDev`. `--live [--force]` also installs the dist zip as `AddOns\GuildGames`.
- Package: `python tools/pipeline/build.py guildgames` builds the reproducible `dist/GuildGames-<version>.zip` (the files
  in `ship` of `tools/pipeline.json`, the library as real files). See [tools/pipeline](../tools/pipeline/README.md).
- Companion Survivor: `Core/Minigames/Survivor.lua` is generated. Change `survivor/src` (TypeScript), then run
  `npm run build` and `npm test` in `survivor/` (`npm run all` also rebuilds the skills page and runs the whole suite).
- Dev only, in-game checks: `/ggd tests` (all features), `/ggd test<word> [check]` (prepares a check and says what to look at), `/ggd next`,
  `/ggd ok`, `/ggd fail <note>`. The whole list is `docs/test-commands.md`, made by `python tools/test_commands.py` from
  `tools/test_commands.txt`; every open check in a `verify.md` needs a line there.
- Dev only, AzeCaught: `/ggd caught setup [items|boost]` (one start state: a test companion if none, 3000 AzeCoin, 3 of
  every shop item, the window on the Inventory tab; `/ggd shop [books]` opens the Shop without an innkeeper; `items` only the items, `boost` also starts Delicious Meat),
  `/ggd caught add` (target or a test NPC as caught), `time <minutes>` (fast-forward play time),
  `give <AzeCoin>`, `force` (next roll catches), `need <name> <0-100>`, `week` (settle the ended guild board periods now),
  `restore <code>` (a companion from a restore code built out of a backup with `AzeCaught.RestoreCode`, once per
  character; it was a player command in 0.11.2 only).
- Dev only, arena (also the icons in a row just below the Fights page; all memory only, never stored or sent):
  `/ggd arena dummy [off]` (a fake member that accepts after 20 s), `request [AzeCoin]` (it challenges you), `accept` /
  `decline` (it answers your waiting challenge now), `skip` (its accepted fights are decided now), `crowd` (fake bettors
  on both sides of the selected open fight), `latebet` (a fake bet after the selected fight's fight time),
  `members` (a fake member that can be challenged and answers like the dummy, plus one for every greyed reason), `expire` / `reveal` (fake fights past their time
  to live / past the one hour reveal), `clear` (all of it gone).
- Dev only, Challenges: `/ggd ch special [now]` (the special tasks; `now` starts them this session), `/ggd ch add <taskID>|<runID>`
  (a weekly task into this week, or a run as this week's run, its used run cleared), `/ggd ch emote on|off` (prints every emote the kiss and dance tracking sees), `/ggd ch state` (week, tasks, run, paid marks, record in sync, what the client reads),
  `week [YYYY-Www|+n]` (a week's set, shown only), `reset week|run` (dev database only), `run short <s>` (runs last
  10-300 s this session), `circle` (the perfect circle replaces this week's last task, dev database only),
  `peer <taskID>|run` (a simulated member completes: banner test), `pay` (payout now),
  `v [<step> ok|fail [note]]` (the in-game validation record of feature 083, saved in the dev SavedVariables).
- Dev only, dungeons: `/ggd dungeon` (where am I, the nearest meeting stone), `state [key]` (bosses beaten in order,
  the next one, catches waiting), `ring [key]` (the boss ring anywhere), `talk [key] [n]` (a boss dialogue anywhere;
  Fight starts its duel), `beat [key] [n]` (bosses 1..n beaten without a duel), `catch [key] [n]` (the catch window),
  `reveal [key] [n]` (a preview of boss n's catch window and book reveal: nothing is caught or given),
  `reset [key] [catch]` (forget wins and catches, or only the catches), `moves [key]` (each boss's move),
  `book [key] [n]` (the book of the boss's move into the bags), `models [key]` (which boss models draw),
  `record [on|off|list|clear]` (notes every creature you see in a dungeon). The nine dungeons new in WoW Forever
  (`hallofthanes` ... `shapersterrace`, `Core/Data/ForeverDungeonData.lua`) ship, but are not checked in the game yet;
  `[key]` defaults to the dungeon you are in, else ragefire. `/ggd duel win` wins the running duel at once.
- Self tests with one player (dev build, `UI/SelfTest.lua`): `/ggd testoutside`, `/ggd testinvite`, `/ggd testtour`,
  `/ggd testall`, `/ggd testclean`. Results go to the chat and, after `/reload`, to the saved journal ("selftest").
- Dev only: `/ggd anim` (animation probe), `/ggd anim speed 0.25`, `/ggd game sim <n>` (fake leaderboard players that are
  never stored or sent), `/ggd wounds [set <n> <pct> | random | heal]` (sets the roster's health to try the views), `/ggd innheal [wound]` (the innkeeper's healing dialogue without an innkeeper; `wound` wounds the roster first), `/ggd innprobe [label]` (what the client tells about an NPC dialog: options, tooltip, resting,
  home inn, dialog frame; to chat and the journal). Offline: `luajit tools/coinflip.lua [H|T] [flips]`.
