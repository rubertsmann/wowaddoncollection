local addonName, addon = ...

-- STATIC DATA: the version history shown in the change log window, newest first. Hand-condensed from CHANGELOG.md
-- (the long, developer-facing log) and RELEASE_NOTES.md: 1-5 short English lines per version, written for players.
-- Every "## x.y.z" heading of CHANGELOG.md has an entry here and the newest entry is the TOC version
-- (tests/test_change_log.lua). PURE Lua: no WoW calls.
---@class ChangeLogModule
local ChangeLog = {}
addon.ChangeLog = ChangeLog

---@class ChangeLogEntry
---@field version string
---@field date? string YYYY-MM-DD
---@field lines string[]

---@type ChangeLogEntry[]
ChangeLog.ENTRIES = {
    { version = "1.26.0", date = "2026-12-27", lines = {
        "The raid Hyjal Summit is open: 13 bosses to duel and catch, with their own lines.",
        "Every boss there brings a team of five creatures of the raid.",
        "New legendary moves: Unstable Dream (Nythus) and Dreamfall (The Wild King).",
        "The raid's team creatures still have placeholder models.",
        "Both players of a duel need this version. Restart the game to update.",
    } },
    { version = "1.25.0", date = "2026-12-27", lines = {
        "Bosses of the nine new dungeons bring a team: five creatures, then the boss.",
        "Onyxia's Lair is open: duel and catch Onyxia. The other raids stay locked.",
        "New legendary move: Deep Breath.",
        "Many creatures of the new dungeons still have a placeholder model.",
        "Both players of a duel need this version. Restart the game to update.",
    } },
    { version = "1.24.0", date = "2026-12-26", lines = {
        "Nine new dungeons of WoW Forever, from Hall of Thanes to The Shaper's Terrace.",
        "67 new bosses to duel and catch, and 18 new legendary moves.",
        "The new dungeons are fresh: boss order, levels and some models can still change.",
        "Both players of a duel need this version. Restart the game to update.",
    } },
    { version = "1.23.0", date = "2026-12-26", lines = {
        "New name: AzeCaught. Your companions and AzeCoin stay. Restart the game to update.",
        "Duels: both sides choose in secret, and the faster companion acts first.",
        "Duels with players of other guilds (optional), and new legendary boss moves.",
        "The first companion of your party is your main one: every game plays with it.",
        "The shop is at the innkeeper now, and a tour shows new players around: /gg tour.",
    } },
    { version = "1.22.0", date = "2026-12-24", lines = {
        "Survivor: every attack now has two split paths, and so does Revenge.",
        "Survivor: every path that deals damage deals 10% more.",
        "Survivor: pushes, pulls and throws are about 30% stronger.",
        "Survivor: Fire bolt's Ring starts with all its bolts and refills twice as fast.",
        "Survivor: monsters arriving after 12:00 are harder to push and hold.",
    } },
    { version = "1.21.0", date = "2026-12-21", lines = {
        "Survivor: knockbacks slide monsters back; slow monsters are pushed less.",
        "Survivor: Shadow bolt paths: Imps that blow up, or a Void that pulls monsters in.",
        "Survivor: Thorns paths: Venom that poisons, or Bramble that roots.",
        "Survivor: Barrier paths: Bulwark that refills fast, or Retribution that strikes back.",
    } },
    { version = "1.20.0", date = "2026-12-21", lines = {
        "Survivor: a map button in every pick menu shows which of your abilities boost which.",
        "Survivor: links light up and carry moving dots; an ability flashes when it strikes.",
        "Survivor: paths show the upgrades they use; an upgrade a path drops is drawn in red.",
        "Restart the game after updating: this version adds a file.",
    } },
    { version = "1.19.0", date = "2026-12-20", lines = {
        "Survivor: every pick menu shows picture cards with a name, an icon and level pips.",
        "Survivor: hover a card to read it in the text box above the cards.",
        "Survivor: the timer and the bomb hide while a menu is open; many cards take two rows.",
    } },
    { version = "1.18.0", date = "2026-12-20", lines = {
        "Survivor: a path menu lets you pick one of two paths for an ability you own.",
        "Survivor: Fireball paths: Napalm leaves burning ground, Flamesnake sends a wavy flame.",
        "Survivor: vitality and undying's split upgrades now come from the path menu.",
    } },
    { version = "1.17.0", date = "2026-12-20", lines = {
        "Survivor: elements spin in as glowing orbs; hover one to see its name.",
        "Survivor: rules rebuilt behind the scenes; runs play exactly as before.",
    } },
    { version = "1.16.0", date = "2026-12-20", lines = {
        "Survivor: elements. Every few levels pick fire, frost, storm, shadow, earth or arcane.",
        "Survivor: split life upgrades: heartwood or colossus, phoenix or eternal.",
        "Survivor: the run opens with your first pick; the first monsters are much weaker.",
        "Dungeon bosses: the catch now gives the boss's book with a reveal.",
        "Coin flip and slots: no daily win limit, fewer buttons; messages wait out dungeon fights.",
    } },
    { version = "1.15.0", date = "2026-12-18", lines = {
        "New: the ? button in the window's bottom row shows this change log.",
    } },
    { version = "1.14.0", date = "2026-12-18", lines = {
        "Survivor: every run is endless and pays by the time survived, up to x1.5 at 10:00.",
        "Survivor: three ability groups, ten new defensive abilities, five compact level-up cards.",
        "New duel items, two trinkets, the Campfire Kit and the Mystery Tome.",
        "Companion duels work in 5-player dungeons and pause while a player is in combat.",
        "Minimal view option Always open; the options page scrolls.",
    } },
    { version = "1.13.0", date = "2026-12-15", lines = {
        "New Heart Medallion in the shop: gives a companion 1 heart.",
        "New weekly task Kiss 15 NPCs (/kiss on a targeted NPC), paying 25 Heart Medallions.",
        "Click a companion's heart to see why its hearts went up or down.",
        "The Abilities view's Healing tab is now Items: click an icon to use one.",
    } },
    { version = "1.12.0", date = "2026-12-14", lines = {
        "Care items are used on their own when a companion's need is about to turn critical.",
        "New Energy Drink (1 AzeCoin) fills a companion's energy.",
        "Keep up to 100 of each care item.",
    } },
    { version = "1.11.0", date = "2026-12-13", lines = {
        "Carry up to 6 companions; the rest wait in the companion box at an innkeeper.",
        "Duels use your whole party in party order; the innkeeper also fills every need.",
        "The spellbook shop offers 10 books a day, every rarity every day.",
        "Duel balance: the basic Attack and Block are weaker.",
        "Hover any companion for its full info.",
    } },
    { version = "1.10.0", date = "2026-12-12", lines = {
        "New dungeon browser: a map of every Classic dungeon with your boss results.",
        "Fixed: a caught boss shrinks into the rope in the middle of the window.",
    } },
    { version = "1.9.0", date = "2026-12-11", lines = {
        "Catch a dungeon boss the first time you beat it in a duel.",
        "Every dungeon boss has its own legendary move; its book drops on the first win.",
        "Dungeon bosses are +3 levels instead of +5.",
        "A won duel ends with confetti; a bought spellbook sparkles.",
    } },
    { version = "1.8.0", date = "2026-12-11", lines = {
        "New dungeon boss duels: a bubble in Classic dungeons opens the boss ring.",
        "Beat the bosses in order; the first win pays double and gives a trophy.",
        "The spellbook shop offers 8 books a day.",
        "The creature library knows many more creatures.",
    } },
    { version = "1.7.0", date = "2026-12-11", lines = {
        "New trinket slot and the first trinket, the Sleeping Bed (700 AzeCoin).",
        "While it is worn, a companion with critical energy goes to sleep on its own.",
    } },
    { version = "1.6.0", date = "2026-12-11", lines = {
        "Up to six companions can be active at once, each with its own needs and training.",
        "NPC duels start at the NPC's nameplate, with a short dialogue first.",
        "Elite, rare and world boss NPCs field stronger teams; boss wins give trophies.",
        "Wounds: companions keep their health after NPC duels; innkeepers heal for free.",
        "The AZEcaught window stays open over the world map and the game menu.",
    } },
    { version = "1.5.0", date = "2026-12-10", lines = {
        "New companion duels: invite a guild member and fight turn by turn.",
        "100 abilities to learn from spellbooks, a Spellbooks shop and an Abilities tab.",
        "NPC duels: talk to any NPC and duel its team; the first win pays XP and AzeCoin.",
        "Weekly task and active run podiums pay 50% more.",
    } },
    { version = "1.4.0", date = "2026-12-08", lines = {
        "New weekly task Perfect circle: walk the roundest loop around a marked spot.",
        "The catch chance depends on how fast the enemy dies after the throw.",
        "Steady Hand keeps the best chance for 1.5 seconds.",
        "The catch message names the creature.",
    } },
    { version = "1.3.0", date = "2026-12-06", lines = {
        "New Challenges: four weekly tasks in the open world for the whole guild.",
        "Once a week a five-minute active challenge with its own podium.",
        "Finished challenges show a banner; a guild chat line is optional.",
        "The AzeCoin balance and the wallet moved to a bar at the bottom of the window.",
    } },
    { version = "1.2.1", date = "2026-12-05", lines = {
        "Fixed: arena members on your version were greyed out as another version.",
        "Guild updates the game blocks in combat or dungeons are sent again shortly after.",
    } },
    { version = "1.2.0", date = "2026-12-05", lines = {
        "Survivor, Survivor Dash and Companion Dash get harder much more slowly in long runs.",
        "The main window stays open through loading screens, /reload and logout.",
    } },
    { version = "1.1.1", date = "2026-12-04", lines = {
        "Fixed: a secret string value Lua error in combat or in dungeons.",
    } },
    { version = "1.1.0", date = "2026-12-04", lines = {
        "Gold is now AzeCoin (1 gold = 1 AzeCoin); shop prices are a quarter of before.",
        "Every game has a daily and a weekly guild board; places 1 to 3 win AzeCoin.",
        "Each game with a stake has a daily win limit of 500 AzeCoin.",
        "Click your money pool to see your wallet history.",
    } },
    { version = "1.0.0", date = "2026-12-03", lines = {
        "GuildGames talks over the guild channel only, with no hidden whispers.",
        "Everyone must update: 1.0 and older versions no longer exchange results.",
        "Team setup and the caught list show each companion's TLevel.",
    } },
    { version = "0.19.0", date = "2026-11-29", lines = {
        "Every character has its own money pool, items, companions and runs.",
        "Fixed: a /reload after switching characters could wipe open arena challenges.",
    } },
    { version = "0.18.1", date = "2026-11-29", lines = {
        "Fixed: the AZEcaught options page could open with empty buttons.",
    } },
    { version = "0.18.0", date = "2026-11-29", lines = {
        "New item: the Final Trap catches any enemy at once; /gg gift gives one for free.",
        "Fixed: friendly NPCs could be targeted by the rope and the traps.",
    } },
    { version = "0.17.0", date = "2026-11-29", lines = {
        "New game Survivor Dash: three lanes, jumps, rolls, ramps and trains.",
        "Everyone runs the same course each day; optional bets on 500, 1000 or 2000 m.",
    } },
    { version = "0.16.1", date = "2026-11-28", lines = {
        "Every 3D creature is drawn by the same code; arena fighters keep their stance.",
    } },
    { version = "0.16.0", date = "2026-11-28", lines = {
        "Fixed: companions no longer switch between looks; a catch keeps its own look.",
        "Hover a companion in the collection to see its gender.",
    } },
    { version = "0.15.1", date = "2026-11-28", lines = {
        "Fixed: being attacked with Companion Dash open filled the log with errors.",
    } },
    { version = "0.15.0", date = "2026-11-28", lines = {
        "Sleep stops a running training; the Sleep tooltip warns you first.",
        "Survivor and Companion Dash look cleaner without the pulsing outlines.",
        "Hover the money pool for today's wins and the daily limit.",
    } },
    { version = "0.14.0", date = "2026-11-28", lines = {
        "Fixed: arena fights between updated players work again.",
        "Coin flip, slots and Survivor win at most 500 gold a day; a stake of 0 is free play.",
        "Survivor pays less per run, and the monsters grow much stronger from 4:00.",
    } },
    { version = "0.13.0", date = "2026-11-27", lines = {
        "Survivor and Companion Dash: big creatures are no longer cut off.",
        "Survivor: pick the bet time from one dropdown; Start is an icon.",
        "The arena ranking value is now TLevel; hover a member's companion for its info.",
    } },
    { version = "0.12.0", date = "2026-11-27", lines = {
        "Arena fights are requested on the Fights page; each side sets its own wager.",
        "Side bets go into one pot per fight.",
        "Give each companion a nickname, once, with up to 24 characters.",
    } },
    { version = "0.11.3", date = "2026-11-26", lines = {
        "The restore command from 0.11.2 is gone again.",
    } },
    { version = "0.11.2", date = "2026-11-26", lines = {
        "Fixed: updating to 0.11 could empty your AZEcaught companions.",
    } },
    { version = "0.11.1", date = "2026-11-26", lines = {
        "Fixed: the reserved for the Blizzard UI error in fights.",
        "The rope and the traps need the enemy to be fighting you.",
    } },
    { version = "0.11.0", date = "2026-11-25", lines = {
        "Every catch is its own companion in your roster; switch between them for free.",
        "Arena fights are 3 against 3, with XP for every companion that fought.",
        "Release lets a companion go for good.",
    } },
    { version = "0.10.0", date = "2026-11-25", lines = {
        "Thirteen new shop items: charms, care items, arena buffs and game items.",
        "Runs that used an item carry a bag icon on the boards.",
    } },
    { version = "0.9.1", date = "2026-11-25", lines = {
        "Arena, Shop and Inventory open once you have a companion.",
        "A model that is not shown yet appears as an icon.",
    } },
    { version = "0.9.0", date = "2026-11-25", lines = {
        "New game Companion Dash: jump and duck past the monsters you have met.",
        "In Survivor your companion stands in the middle and attacks.",
    } },
    { version = "0.8.0", date = "2026-11-25", lines = {
        "AZEcaught Shop and Inventory: Delicious Meat and three Magic Traps.",
        "The rope icon and the item bag can sit at the target frame instead.",
        "The AZEcaught tabs are icons; AZEcaught is the first button.",
    } },
    { version = "0.7.0", date = "2026-11-25", lines = {
        "Your companion's fighter, XP and training icons sit right below the pet.",
        "Care is a click on the need bar itself.",
        "The small pet view opens the training icons from a button under the pet.",
    } },
    { version = "0.6.0", date = "2026-11-25", lines = {
        "Arena fights are paid after you watch the replay (or after 24 hours).",
        "Counter offers with a different wager.",
        "The rope says why it cannot be thrown.",
    } },
    { version = "0.5.0", date = "2026-11-24", lines = {
        "New minimal view: only your companion with four round care buttons.",
        "Options for the start view, opacity, size, lock and hiding in combat.",
        "Your companion does something on its own every few minutes.",
    } },
    { version = "0.4.2", date = "2026-11-23", lines = {
        "GuildGames is listed in the minimap addon menu.",
    } },
    { version = "0.4.1", date = "2026-11-23", lines = {
        "Fixed: \"No player named ... is currently playing\" while syncing.",
    } },
    { version = "0.4.0", date = "2026-11-23", lines = {
        "The minimap button works with button collectors and data bars.",
    } },
    { version = "0.3.1", date = "2026-11-22", lines = {
        "Fixed: the minimap button sits on the ring outside the minimap.",
        "Fixed: members whose game shows realm names get your data again.",
    } },
    { version = "0.3.0", date = "2026-11-21", lines = {
        "New AZEcaught arena: challenge guild companions to auto battles with a wager.",
        "The guild bets on the winner; train your fighter and watch the replays.",
        "The Seen tab keeps a history per NPC.",
    } },
    { version = "0.2.0", date = "2026-11-20", lines = {
        "New game AZEcaught: catch hostile NPCs and raise one as a companion.",
        "One money pool for every game; a stake can no longer exceed the balance.",
    } },
    { version = "0.1.0", date = "2026-11-18", lines = {
        "First version: the coin flip and the slot machine, moved here from TalentShare.",
        "New game Survivor: a tower fights waves of monsters.",
        "A light overlay window with a guild leaderboard sidebar.",
    } },
}

---@class ChangeLogRow
---@field kind "version"|"line"
---@field text string
---@field date? string on version rows

-- The entries as one flat list for the scroll list: a version row, then its line rows, newest version first.
---@param entries? ChangeLogEntry[]
---@return ChangeLogRow[]
function ChangeLog.Rows(entries)
    local rows = {}
    for _, entry in ipairs(entries or {}) do
        rows[#rows + 1] = { kind = "version", text = entry.version, date = entry.date }
        for _, line in ipairs(entry.lines or {}) do rows[#rows + 1] = { kind = "line", text = line } end
    end
    return rows
end
