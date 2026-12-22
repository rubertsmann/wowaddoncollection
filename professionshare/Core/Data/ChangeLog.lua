local addonName, addon = ...

-- STATIC DATA: the version history shown in the change log window, newest first. Hand-condensed from CHANGELOG.md
-- (the long, developer-facing log): 1-5 short English lines per version, written for players. Every "## x.y.z"
-- heading of CHANGELOG.md has an entry here and the newest entry is the TOC version (tests/test_change_log.lua).
-- PURE Lua: no WoW calls.
---@class ChangeLogModule
local ChangeLog = {}
addon.ChangeLog = ChangeLog

---@class ChangeLogEntry
---@field version string
---@field date? string YYYY-MM-DD; the oldest versions have none
---@field lines string[]

---@type ChangeLogEntry[]
ChangeLog.ENTRIES = {
    { version = "2.16.4", date = "2026-12-22", lines = {
        "Fixed: looking at another player's professions no longer adds their recipes to yours.",
        "Your recipe lists were reset once: please open each of your professions.",
        "New: /ps books shows what the guild sees of your professions; clear or send them again.",
    } },
    { version = "2.16.3", date = "2026-12-20", lines = {
        "Fixed: in combat in dungeons and raids, guild sync waits for the fight to end.",
    } },
    { version = "2.16.2", date = "2026-12-19", lines = {
        "Fixed: looting a recipe in a dungeon or raid no longer shows a Lua error.",
    } },
    { version = "2.16.1", date = "2026-12-18", lines = {
        "Fixed: hovering a looted item no longer shows a Lua error in combat or dungeons.",
    } },
    { version = "2.16.0", date = "2026-12-18", lines = {
        "Quests: an item's map icon shows where it was looted last.",
        "More info lists every place a quest item was looted, each with a map icon.",
    } },
    { version = "2.15.0", date = "2026-12-18", lines = {
        "Quests: click the map icon of a quest place to put a pin on the world map.",
        "The quest's own map icon shows where to go next.",
        "Tick a quest done or not done by hand when the game gets it wrong.",
    } },
    { version = "2.14.0", date = "2026-12-18", lines = {
        "Quests: a red question mark shows where the game differs from the quest data.",
        "Click it to see the quest data next to what the game showed.",
        "Missing quest data is filled in from what you saw in the game.",
    } },
    { version = "2.13.0", date = "2026-12-18", lines = {
        "Right-click any item: More info shows where it drops, who sells it and who crafts it.",
        "More info also shows who in the guild has it, who looted it and its orders.",
        "Rare items you loot are counted with their place and shared with the guild.",
        "Misc Items has a new Drops list; item tooltips say where the guild looted them.",
    } },
    { version = "2.12.0", date = "2026-12-17", lines = {
        "New Quests flap (beta): walk pre-BiS quest lines like the Dungeon Set 1 to 2 quests.",
        "Each quest shows where it starts and ends, the items it needs and who can craft them.",
        "Right-click a quest item to create an order or put it on your Auctionator buy list.",
        "Optional: share how many quest items you hold (off unless you turn it on).",
    } },
    { version = "2.11.0", date = "2026-12-16", lines = {
        "Tabs and Options are icon flaps on the window's right edge; the minimap shows a hammer.",
        "New book flap: the whole change log, newest version first.",
        "Your profession buttons and the sync light moved below the recipe table.",
        "Recipes: the search box comes first; tick several professions at once in the menu.",
        "Request is now a crate icon next to the buy icons.",
    } },
    { version = "2.10.0", date = "2026-12-15", lines = {
        "Shift-click a recipe, item or player name to link it in chat or search the Auction House.",
        "Ctrl-click a wearable item to preview it in the Dressing Room.",
        "Recipes detail panel: put the crafted item or its reagents on the Auctionator buy list.",
    } },
    { version = "2.9.0", date = "2026-12-12", lines = {
        "Recipes tab: a Players menu shows only the recipes the ticked guild members know.",
        "The recipe count moved into the Name column header.",
    } },
    { version = "2.8.1", date = "2026-12-11", lines = {
        "Old lockbox jobs from before 2026-12-11 are cleared and no longer come back.",
    } },
    { version = "2.8.0", date = "2026-12-10", lines = {
        "Lockboxes are off by default; their options have their own Options section.",
        "Order mails at the mailbox keep their own switch (on).",
    } },
    { version = "2.7.1", date = "2026-12-09", lines = {
        "Fixed: opening Misc Items with a lot of guild data could freeze the game.",
    } },
    { version = "2.7.0", date = "2026-12-08", lines = {
        "Lockboxes: the rogue unlocks the boxes and mails them back; the sender opens them.",
        "Lockboxes > Sending: pick the rogue from a dropdown of all guild rogues.",
    } },
    { version = "2.6.0", date = "2026-12-07", lines = {
        "Lockboxes to rogues: send lockboxes from your bags to a guild rogue at the mailbox.",
        "The mailbox panel has side tabs: Order mails and Lockboxes.",
        "Rogues share their Lockpicking skill; /ps boxes lists your lockbox jobs.",
    } },
    { version = "2.5.4", date = "2026-12-06", lines = {
        "Guild data with one unknown value is no longer dropped whole; only that value is skipped.",
    } },
    { version = "2.5.3", date = "2026-12-05", lines = {
        "A sync message the game blocks in combat or instances is sent again 30 s later.",
    } },
    { version = "2.5.2", date = "2026-12-04", lines = {
        "Fixed: a Lua error about a \"secret string value\" in combat or instances.",
    } },
    { version = "2.5.1", date = "2026-12-04", lines = {
        "Fixed: an update no longer throws away the guild data other members sent.",
    } },
    { version = "2.5.0", date = "2026-12-04", lines = {
        "With Auctionator: Craft cost, Best cost, Flip and Best flip columns in the Recipes table.",
        "New option to turn the craft price columns off.",
    } },
    { version = "2.4.0", date = "2026-12-04", lines = {
        "Sharing is opt-in: on first open you choose \"share my data\" or \"only read\".",
        "New Privacy settings: switch reputation, keys, cooldowns, finds and drops on or off.",
    } },
    { version = "2.3.0", date = "2026-12-04", lines = {
        "Misc Items: a Professions list with every member's skill, max and recipe count.",
        "Misc Items: a Trainers list of every trainer the guild has found, per profession.",
    } },
    { version = "2.2.0", date = "2026-12-04", lines = {
        "Recipes detail panel: \"Learn it from\" for every recipe, all sources in the tooltip.",
        "Recipe items looted from creatures, objects or fishing are recorded as drop sources.",
    } },
    { version = "2.1.0", date = "2026-12-03", lines = {
        "Recipe discovery: trainers, vendors and recipe items nobody knew yet are shared.",
        "Recipes tab: Show menu with \"Mine only\" and \"Not learned\" (greyed, with where to learn).",
        "Misc Items: a Found recipes history.",
    } },
    { version = "2.0.0", date = "2026-12-03", lines = {
        "Guild-only sync: nothing is whispered any more, far fewer messages (no sync with 1.x).",
        "A sync status light shows green, yellow, red or grey; click it for the network trace.",
        "Recipes tab: break reagents down with + / -, with Auctionator costs per line.",
        "Recipes table: new AH price and Vendor price columns.",
    } },
    { version = "1.10.1", date = "2026-12-01", lines = {
        "Fixed: \"No player named ... is currently playing\" for hidden sync messages.",
    } },
    { version = "1.10.0", date = "2026-11-30", lines = {
        "Mail compose: + on a reagent shows what it is made from, as deep as known recipes go.",
        "With Auctionator, every mail line shows what its stack is worth.",
        "Mailbox panel: one filter dropdown, a scrolling mail list, compose view inside the panel.",
    } },
    { version = "1.9.0", date = "2026-11-30", lines = {
        "Every notification leads somewhere: a Recipe drops button lists drops you can learn.",
        "The order window has an action row: claim, withdraw, done, cancel, whisper.",
        "Mailbox panel lists the mails your orders need; Create mail fills them for you.",
    } },
    { version = "1.8.0", date = "2026-11-27", lines = {
        "Order mails carry a tag; taking the items out is recorded on the order.",
        "The requester picking up the crafted item closes the order as done.",
    } },
    { version = "1.7.0", date = "2026-11-27", lines = {
        "Sent order mails are written into the order's History tab.",
        "New order status Mailed between claimed and done, with an Orders tab filter.",
    } },
    { version = "1.6.0", date = "2026-11-27", lines = {
        "Order window with Overview, Chat (for the whole guild) and History tabs.",
        "New notification choice: orders I have the profession level for.",
    } },
    { version = "1.5.0", date = "2026-11-27", lines = {
        "Orders tab: one filter dropdown, right-click actions and action icons on every row.",
        "Mail queue: queue order mails and fill them at the mailbox with one click.",
        "With Auctionator: add an order's reagents to a buy list searched at the auction house.",
    } },
    { version = "1.4.3", date = "2026-11-26", lines = {
        "Fixed: the profession buttons open the recipe window again (Skinning opened none).",
        "The profession buttons cast once per click instead of twice.",
    } },
    { version = "1.4.2", date = "2026-11-24", lines = {
        "Misc Items > Keys: every main key has a row, greyed when nobody holds it.",
    } },
    { version = "1.4.1", date = "2026-11-24", lines = {
        "New button to announce the recipes in your bags to the guild (/ps drops scan).",
    } },
    { version = "1.4.0", date = "2026-11-24", lines = {
        "Misc Items > Cooldowns: who can craft transmutes, Mooncloth and Salt Shaker, and when.",
        "Misc Items > Reputation: every member's standing per faction, with what it unlocks.",
        "Recipe drop alerts: guild members who can learn a looted recipe are told.",
        "The settings page is grouped into sections and scrolls.",
    } },
    { version = "1.3.0", date = "2026-11-23", lines = {
        "New Feedback tab: send feedback, feature requests or bug reports to the developer.",
        "The Debug tab is hidden until /ps debug.",
    } },
    { version = "1.2.2", date = "2026-11-23", lines = {
        "The minimap button is also in the addon compartment, for when minimap buttons are hidden.",
    } },
    { version = "1.2.1", date = "2026-11-23", lines = {
        "Fixed: \"no player named ... online\" messages while syncing.",
    } },
    { version = "1.2.0", date = "2026-11-23", lines = {
        "The Available tab is now Misc Items, with Recipe items, Keys and Attunements.",
        "See which guild members hold which dungeon key and who is attuned where.",
    } },
    { version = "1.1.0", date = "2026-11-23", lines = {
        "The minimap button works with button collectors and data displays; drag it with left.",
    } },
    { version = "1.0.2", date = "2026-11-22", lines = {
        "A maintainer-only info button lists the builds guild members run.",
    } },
    { version = "1.0.1", date = "2026-11-22", lines = {
        "Fixed: in a narrow window the recipe table ran under the detail panel; it scrolls now.",
        "Fixed: the minimap button sits on the minimap ring again.",
        "Fixed: members whose client reports a realm can sync with those whose client does not.",
    } },
    { version = "1.0.0", date = "2026-11-21", lines = {
        "Renamed from TalentShare to ProfessionShare; slash command /ps.",
        "A clean start: open each profession once to read its recipes again.",
    } },
    { version = "0.7.3", lines = {
        "Fixed: enchants showed their tools and reagents instead of their effect.",
    } },
    { version = "0.7.2", lines = {
        "Enchants show what they do in the tooltip and detail panel; the search finds it.",
    } },
    { version = "0.7.1", lines = {
        "Fixed: the window can be opened, closed and used in combat.",
    } },
    { version = "0.7.0", lines = {
        "The games moved into their own addon, GuildGames.",
        "Recipes table with column titles and sorting; choose the columns in the options.",
        "The window can be resized and remembers its size.",
    } },
    { version = "0.6.0", lines = {
        "A Games tab with a coin flip and a slot machine (for fun, no gold changes hands).",
        "Clearer logs for errors that were silent before.",
    } },
    { version = "0.5.0", lines = {
        "Orders tab: Craft opens the profession with the recipe, the next click crafts it.",
        "Click a row's icon to whisper the crafter with the link typed in.",
        "Notifications for new and claimed orders, with an Options panel.",
        "Recipes tab: profession dropdown, Category menu and a free text search.",
    } },
    { version = "0.4.2", lines = {
        "Fixed: recipes did not sync between members on different realms of one guild.",
        "Fixed: switching versions could break the window until a clean.",
    } },
    { version = "0.4.1", lines = {
        "New Debug tab and /ps export report for sync problems.",
        "Fixed: characters with a surname did not sync their recipes.",
        "A request without an answer is retried on the guild channel.",
    } },
    { version = "0.4.0", lines = {
        "Available tab: tradeable recipe items of the guild, with dibs.",
    } },
    { version = "0.3.2", lines = {
        "Fixed: whispers to players of your own realm said \"no player named ... is online\".",
    } },
    { version = "0.3.1", lines = {
        "The dev build and the live addon never share data.",
    } },
    { version = "0.3.0", lines = {
        "One notice when a guild member runs an incompatible version.",
        "Only guild members can request or send data; everything received is checked.",
    } },
    { version = "0.2.0", lines = {
        "English and German interface; recipe names in your own language.",
        "Profession icons in the Recipes tab read a profession's recipes with one click.",
    } },
    { version = "0.1.0", lines = {
        "First version: share professions and recipes with the guild, browse them, post orders.",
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
