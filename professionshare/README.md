# ProfessionShare

A World of Warcraft **Forever** addon for guilds: it records each character's professions, skill ranks, known recipes
and reagents, shares them with online guild members (cached locally, so offline members stay visible), and adds a
shared crafting-order board.

* **Recipes tab** – filter by profession, search recipe or reagent names, see reagents (with how many you have), see
  who can craft it (click to whisper), request it (crate icon at the bottom of the detail panel; the tooltip names the
  quantity). The list is a table: names in item-quality colour, columns Item level,
  Req. level, Profession, Skill and Category (each switchable in `/ps options` -> "Recipe list"), sorted by item level
  (highest first) until you click another column title. Enchantments (no item) show their effect in the tooltip and
  the detail panel and are found by it in the search.
* **Resizable window** – drag the grip at the bottom right; all lists grow with it and the size is remembered.
* **Orders tab** – guild-wide board: requests, "I'll craft it" claims, done/cancel; everyone sees who claimed what. One
  filter dropdown; right-click an order for its actions. **Craft** (top bar) opens the selected order's profession with
  the recipe selected, a second click crafts the ordered quantity.
* **Order window** – the speech-bubble icon on an order opens it: **Overview** (status, who and when, note, reagents for
  the whole quantity with what you hold, tools, who knows the recipe), **Chat** (the whole guild reads and writes; new
  messages on your own or claimed orders notify you and show as a number on the icon) and **History** (every status
  change and every mail sent for the order, with date and time). The Overview can mark the item or the reagents as
  mailed / handed over by hand (for a mail sent outside the queue or a trade).
* **Mailed status** – a mail sent through the mail queue is written into its order by itself: the crafted item, once
  nothing of it is left to send, makes the order **Mailed** (mail icon on the row, own filter); the requester still
  marks it done after picking it up. The recipient of a mail gets order news.
* **Pickup tracking** – queued mails carry a short tag in the subject (`[#k3f9ab]`). When the requester takes the
  crafted item out of such a mail, the order closes as done by itself; a crafter taking out reagents adds a history
  row. The sender is told the mail was picked up.
* **Row actions** – icons on each order: claim, withdraw, done, cancel and, with Auctionator installed, add the reagents to a collected buy list that Auctionator searches the next time you open
  the auction house (**Subtract what I have** buys only what bags and bank are missing).
* **Mailbox order panel** – at a mailbox a panel next to the inbox lists the mails your orders need, planned by
  themselves: reagents for your requests a crafter claimed, the crafted item for your claims, and offers for orders
  you can craft. A filter dropdown: My requests, I claimed, I can craft, All orders, Sent; the list scrolls. **Create
  mail** opens the compose view over the list (Mats and Crafted scroll, Items to send always shown; shift-click a bag
  item to add it): **Create Mail** / **Create Empty
  Mail**, then **Send**; **Finished** / **Remove** per mail. Sent mails stay greyed until the order closes; the panel collapses. The **Mail** tab lists the
  same mails. A crafter confirms **Mats complete** in the order window. Mails are not started from the Orders tab.
* **Reagent tree** – in the compose window, **+** on a reagent shows what it is made from (Bolt -> Cloth, Steel Bar ->
  Iron Bar + Coal), one level per click as deep as the guild's known recipes go, indented under it. With **Auctionator**, each line
  shows its stack's auction value and the bottom shows the mail's value. The broken-down reagents cover what you are missing.
* **Reagent costs in the Recipes tab** – the selected recipe's reagents work the same way: **+** / **-** breaks a reagent
  down into what it is made from, each line shows have/need (bags and bank) for the quantity in the Request box. With
  **Auctionator**, each line shows what the missing part costs, the hover compares "Buy" with "From its reagents", and
  under the list icon rows show what your choice costs, the reagents' value, the item's value and the difference
  (hover one for what it means). The table has **AH price** and **Vendor price** columns for the crafted item.
* **Craft cost and flip** – with **Auctionator**, the Recipes table also shows for one craft: **Craft cost** (the mats at
  their AH price, else the vendor price), **Best cost** (each mat bought or crafted from its own mats, whichever is
  cheaper), and **Flip** / **Best flip** (the item's AH price minus that cost, green + or red -). What you hold is not
  counted. Switch it all off in `/ps options` > Recipe list > "Craft prices in the Recipes table".
* **Buy from the recipe** – with **Auctionator**, the detail panel of a selected recipe has two icons next to
  the **Request** icon: put the **crafted item**, or its **reagents**, times the quantity on the same buy list the order actions
  fill (one Auctionator list, searched at your next auction house visit).
* Hover a recipe icon in any list to see the recipe; click it to whisper the crafter/requester with the link typed in.
* **Shift / Ctrl clicks** – Shift-click any recipe, item or player name in ProfessionShare to link it into the open
  chat box (no chat box: the name goes into the Auction House search box; a player name: `/who`). Ctrl-click a
  wearable item, or a recipe that makes one, to preview it in the Dressing Room.
* **Notifications** – new orders for your professions (and claims/completions of your own orders) show as a number on the
  minimap button, plus a sound and a chat line; screen message and taskbar flash optional. `/ps options` to configure;
  "Tell me about" picks which orders count: recipes you know, recipes your profession rank is high enough for, your
  professions, or all.
* **Find recipes by what they make** – a free-text search at the left of the filter row that also matches item
  effects and stats ("intellect", "agility"), a "Professions" checkbox menu (tick any number; none ticked = all) and
  category checkboxes (head, chest, food, ...). The Name header shows how many recipes match.
* **Find recipes by who knows them** – the "Players" menu next to "Category": tick guild members to see only the recipes
  they know, with only them as crafters; nothing ticked shows everybody.
* **Recipes nobody knows yet** – "Not learned" (in the "Show" menu next to "Mine only", off by default) adds the recipes known to exist on
  Forever that nobody in the guild (or, with "Mine only", you in your professions) has learned, greyed out; the detail
  panel says where to learn them: trainer or vendor with place and skill, recipe item, or "learned elsewhere".
* **Where to learn a recipe** – the detail panel lists "Learn it from" for every selected recipe, learned or not:
  trainers and vendors with place and skill, recipe items, and where the recipe item drops (a creature, a chest or other
  object, fishing). More than fit: "+n more sources", all of them when you hover the list.
  Trainers, recipe vendors, recipe items in your bags, recipe items you loot and recipes you learn are read
  automatically; only what nobody knew yet is shared with the guild. `/ps recipes` shows the client recipe list the addon reads once in the background.
* **Misc Items tab** – a dropdown switches between several lists, each a table with its own columns (choose them in the
  "Columns" menu, click a column title to sort):
  * **Recipe items** – tradeable recipe items (patterns, plans, formulas such as "Recipe: Savory Deviate Delight") that
  guild members hold in bags, bank, reagent bank, mail, guild bank or auctions, listed automatically so nobody sells
  them elsewhere unknowingly. Anyone can call **dibs** (several players can; all are listed, oldest first; press again
  to take yours back); the owner decides and hands the item over manually. "Remove from my list" hides an offer
  locally until its owner's list changes.
  * **Found recipes** – where guild members found recipes (trainer, vendor, recipe item, drop, learned elsewhere), newest
    first, with the place and who found it; select a row for every known way to learn that recipe.
  * **Keys** – which guild members hold which dungeon key (Scarlet Key, Key to the City, Skeleton Key, Shadowforge Key,
    Seal of Ascension, Dalaran sewer key, ...), read from bags, key ring and bank. Every main key is listed, also when
    nobody holds it yet (greyed out, 0 holders). Click the icon to whisper a holder.
  * **Drops** – every item of rare (blue) quality or better a guild member looted (and every item a quest line asks
    for, whatever its quality), with where it drops (dungeon or raid,
    or map area; the creature when the client tells it), how often it was seen and who looted it. Only your own loot
    line counts; loot from lockboxes or clams opened in the bags does not. Select a row for every place with its count.
    Only collected while Options > Loot and quest tracking is on (off by default).
    Shared with the switch "Share where I loot rare items" (Options > Privacy, on by default); item tooltips get one
    "Drops in:" line (Options > Recipe drops). `/ps lootp` shows what the client tells about the loot place and your record.
  * **Attunements** – who is attuned to Molten Core, Onyxia, Blackwing Lair, Naxxramas and Upper Blackrock Spire, and who
    is known not to be yet.
  * **Reputation** – every guild member's standing with the factions that matter (Hydraxian Waterlords, Argent Dawn,
    Thorium Brotherhood, Timbermaw, Cenarion Circle, Zandalar, Brood of Nozdormu, home cities, goblin towns,
    battlegrounds): one row per member and faction, sortable by standing, filtered by a faction dropdown and the
    search box. Click a name to whisper that member. Hover a row to see what each standing unlocks (static hints, `Core/Data/FactionHints.lua`).
  * **Professions** – every guild member's professions with their skill (rank / max), known recipes and, optionally,
    character level: one row per member and profession. Every column header sorts (e.g. Profession, then Skill, to see who
    has how much of what); a "Players" and a "Professions" checkbox menu filter the rows (nothing checked = all), and the
    search box matches member and profession. Click the icon to whisper that member.
  * **Trainers** – every profession trainer guild members have visited: one row per trainer and profession with where
    it stands, how many recipes it teaches and the skill range, who found it first and when. Sortable by every column,
    filtered by a "Professions" checkbox menu and the search box (trainer, profession, place). Select a row for the
    recipes it teaches; hover for the list with the skill each one needs. A trainer is recorded when a member opens
    its training window.
  * **Cooldowns** – a grid of the timegated crafts (Transmute, Mooncloth, Salt Shaker), one action-button-sized tile per
    craft (or, with the switch, one per crafter). Each tile shows the cooldown sweep and time left of the best crafter,
    a "ready / all" badge, and glows while someone online can craft it now. Hover for every crafter with their time
    left, the exact ready time and when it was last updated; click to whisper the best crafter with the craft's link,
    right-click to pick one. Each client reads its own cooldowns from the game and shares them; `/ps cd` shows what
    the game reports.
* **More info** – right-click any item or recipe row (recipe list, detail title and reagents, Misc tables, orders,
  quest lines) for one menu: "More info" opens "Where it comes from" with drops, vendors, how to learn the recipe,
  quest rewards and the guild members who craft it (online first). Badges: **D** Classic data (Wowhead), **F** seen on
  Forever by the guild, **D+F** both; where they disagree, the panel says so at the end. The panel also shows the item
  level and sell price, who in the guild has it and where, who looted it and when, its orders (who ordered, who
  crafted it, status) and when that data last changed; click an online member to whisper them. With a recipe the menu also
  offers "Create order" and, with Auctionator, the buy list.
* **Recipe drop alerts** – when a tradeable recipe drops into your bags, guild members with the addon who can learn it
  get a chat line and/or the minimap news icon. Hover the recipe (in the bags or the chat line) to see who answered:
  up to 3 names with their skill, green = can learn it now, red = skill too low, "..." when more. Each client decides
  from its own item tooltip, so it works for Forever's own recipes and in every client language. Bind-on-pickup recipes
  are not announced. `/ps drops` shows the switches, `/ps drops share|chat|icon on|off` sets them.
* **Privacy (opt-in sharing)** – the first time the window opens, ProfessionShare asks whether to share your data with
  the guild or only read theirs; until then nothing of yours is sent. "Only read" shows everything the guild shares but
  sends none of your records, recipe drops or drop answers, and orders, order chat and dibs are refused. While sharing,
  reputation, keys and attunements, craft cooldowns, found recipe places, recipe drops and developer diagnostics each
  have their own switch (settings, Privacy). Data you already shared stays with the members who received it: it cannot
  be deleted, turning sharing off only stops new data.
* **Settings** – Interface -> AddOns -> ProfessionShare (or `/ps options`): every switch grouped by feature (General,
  Loot and quest tracking, Privacy, Sync, Order notifications, Recipe drops, Recipe list).
* **Feedback tab** – send feedback, a feature request or a bug report to the addon developer (choose the type, a short
  template appears; bug reports attach version, sync state and recent log lines unless unticked). Only the developer's
  client fetches the messages; you get no status in the addon. The tab appears only in the developer's guild.
* No server. Data travels over hidden guild addon messages (prefix `PShare`) and is stored in the `ProfessionShareDB`
  SavedVariable.

## Download

CurseForge (manual uploads for now): https://legacy.curseforge.com/wow/addons/guild-talentshare
(screenshots: https://legacy.curseforge.com/wow/addons/guild-talentshare/screenshots)
Source: https://github.com/rubertsmann/wowaddoncollection

## Install (manual)

From the repo root, run `python tools/pipeline/build.py professionshare`, unzip `dist/ProfessionShare-<version>.zip` into
`World of Warcraft\_forever_\Interface\AddOns\`. For development: `python tools/pipeline/deploy.py professionshare`
copies the working copy as a separate **ProfessionShare-Dev** addon (own data, prefix and `/psd`), so it runs next to the
live `ProfessionShare`; `--live` also installs the `dist` zip of the TOC version as the live addon, `--watch` keeps
copying your edits (the game runs the copy: re-deploy before `/reload`).
Restart the game after every change to `ProfessionShare.toc` (the dev TOC is generated by deploy).
Releases go to CurseForge with `powershell tools/pipeline/upload-curseforge.ps1 -Addon professionshare` from the repo root,
after `build.py` (settings in `tools/curseforge.json`; token in `$env:CF_API_TOKEN` or a gitignored
`.curseforge-token` in the repo root or user folder; `-DryRun` checks without uploading).

## Use

`/ps` (or the hammer minimap button) opens the window. The tabs (Recipes, Orders, Mail, Misc Items, Quests, Feedback, Debug) and
the Options gear are icon flaps on the window's right edge; hover one for its name. The book flap below the gear opens
the change log: every version, newest first, in a few short lines. Click each profession icon at the bottom left of the Recipes tab (below the table) once so the recipes are read.
`/ps recipes` (the recipe list read from the game and the found recipe sources; `/ps recipes rescan` reads it again),
`/ps offers` (what the item scan sees; `/ps offers scan` forces a scan), `/ps access` (keys and attunements the scan sees; `/ps access scan` stores them), `/ps rep` (faction standings the scan sees; `/ps rep scan` shares them now), `/ps drops` (recipe drop alert switches), `/ps scan`, `/ps books` (your own profession books as the guild sees them; `/ps books clear` empties your recipe lists for you and the guild, then open each profession once; `/ps books send` sends them again), `/ps dump`, `/ps chars`, `/ps comm`, `/ps hello`, `/ps debug [n]`, `/ps version`,
`/ps export` (diagnostic report to copy for the addon author; also the **Debug** tab, which the live build shows after `/ps debug`), `/ps trace [n] [problems]`, `/ps ident`,
`/ps locale <code>|auto` (UI language, then `/reload`), `/ps i18n` (what the client reports),
profession icons at the bottom left of the Recipes tab (one click opens that profession and reads its recipes),
`/ps clean` then `/ps clean confirm` (deletes everything stored locally). In the dev build use `/psd`.
The UI is available in English and German; profession and recipe names always follow your own game client.

**Lockboxes:** (off by default: Options > Lockbox mail, every option there starts off) at the mailbox the Lockboxes panel sends your lockboxes to a guild rogue (Create mail, Send). The rogue
sees every mail of boxes with its boxes (grey = still locked) and one button per mail: Unlock (one click per box),
then Create mail (the boxes back to the sender), then Send. You open the unlocked boxes yourself. `/ps boxes` lists your lockbox jobs.

**Quests (beta):** the Quests flap lists pre-BiS quest lines (first: Dungeon Set 1 to 2) for a class and faction you
pick. A line opens a window that walks its quests in order: state, where each starts and ends, the items it needs,
your count, guild crafters and (if they share it) who holds them. Left-click an item for its recipe, right-click to
create an order or add it (or its reagents) to the Auctionator buy list. Sharing your own counts is off by default
(Options > Privacy) and needs Options > Loot and quest tracking, which is off by default too. `/ps qitems [scan]` shows your record. The data comes from `tools/questlines/` (skill
`update-quest-lines`). With that tracking on, when you open a quest of a line at an NPC, the addon notes what the game shows (who, where, items,
money, rewards; kept on your client only). A red question mark on a quest means the data differs; click it to see the
data next to what the game showed. Missing data is filled from what the game showed, marked "(seen in game)". The map
icon on a place (or on the quest row, for the next place to go) opens the world map with a map pin there. The tick box
at the left of a quest marks it done or not done by hand when the game gets it wrong (orange; click again to undo; it
ends by itself once the game's answer changes). An item row's map icon pins where the item was looted last (by you or
the guild); More info lists every loot place as "Zone x, y" with its own map icon.

**Games:** the coin flip and the slot machine of 0.6.0 moved to their own addon, **GuildGames** (`/gg`), in 0.7.0.

## Develop

* Offline tests (pure logic): install LuaJIT (`winget install DEVCOM.LuaJIT`), then `luajit tests/run.lua`. They need
  `Libs/LibGuildSync` (`python tools/pipeline/deploy.py professionshare --repo-only` links `../libguildsync`).
* `dev/ProfessionShareProbe` (`deploy.py professionshare --with probe`, `/psp`, `/reload`) records which APIs exist on the client into
  `WTF\...\SavedVariables\ProfessionShareProbeDB.lua`.
* Code layout (load order is the TOC, not the folders):

  | Folder | Layer | Files |
  |---|---|---|
  | `Core/Base/` | identity, shared helpers, logging, localization | Init, Utility, Log, Locale (+ `Locales/`) |
  | `Core/Debug/` | network trace, diagnostic report | Trace, Diagnostics |
  | `Core/Data/` | SavedVariables schema and records | Store, Orders, BuyList (reagents of ticked orders), MailQueue (mails for orders), Offers, Access, Reputation, FactionHints (static hint data), CraftCooldowns (timegated crafts + cooldown records), RecipeCheck, RecipeDrops, Feedback, Scanner |
  | `Core/Net/` | addon-channel communication on LibGuildSync | Codec, Guard, Sync, Communication |
  | `Core/Game/` | the WoW API boundary | Api, Events, Drops, Auctionator (optional bridge, the only file touching Auctionator), MailSender (fills the Send Mail form) |
  | `Core/View/` | view-models for the UI (pure) | Model, Names, ItemText, Notify |
  | `UI/` | frames | Window, OrderWindow (one order: overview, chat, history), MailPanel, CooldownGrid, Alerts, DevProbe and MailProbe (dev build only) |
  | `Libs/LibGuildSync/` | shared with GuildGames: transport, record-pull engine, names, log, trace, widgets | junction to `../libguildsync` in a working copy (`deploy.py`), real files in the zip and the dev copy |

  Everything in `Core/` except `Core/Game/` is pure Lua and runs in the offline tests.
* Naming, type annotations and logging rules: `docs/coding-conventions.md`. Every diagnostic goes through
  `Core/Base/Log.lua`; read it with `/ps debug` or in the `/ps export` report.
* Architecture and task breakdown: `eval/plan.md`. Verification status: `docs/status.md`.
* New work is planned, logged, verified and documented per feature under `features/` (see `features/INDEX.md` and
  `.claude/skills/feature-workflow/SKILL.md`).

## Trust model

Any guild member running the addon can create/claim/close orders and can only publish **their own** character record
(and their own offers, dibs, keys and attunements: nobody can set or remove another player's dib).
There is no authentication beyond guild membership, but nothing from outside the guild is processed: since protocol 3
only guild messages are accepted (the server delivers them only to guild members; addon whispers are rejected), and all
received data is validated before it is stored or shown.

## Compatibility

Everyone in the guild should run the same ProfessionShare **major** protocol (shown by `/ps version`, e.g. `protocol 3.0`).
2.0 is a hard cut: members on 1.x (protocol 2) and 2.x (protocol 3) do not see each other's data until everyone updates.

The round light at the window's bottom left shows the sync state: green in sync, yellow syncing, red stuck, grey off
(not in a guild). Hover it to see what is still left (messages waiting, records being fetched, members on another
version); click it for the network trace, shift-click for `/ps comm`. It can be hidden on the settings page (Sync).
A different minor still syncs; a different major does not, and you get a one-time notice that a guild member runs a newer or
older version. Saved data written by a newer addon is never overwritten by an older one. Rules and history: `docs/protocol.md`.
