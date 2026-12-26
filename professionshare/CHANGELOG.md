# Changelog

## Unreleased
- **Loot and quest tracking is now an option, off by default** (Options > Loot and quest tracking). While off, loot
  places, quest line item counts and quest screens are not read, saved, sent or requested from the guild, and item
  tooltips get no "Drops in" line. Data collected before is kept. Recipe drop alerts are not affected (feature 194).
- Fixed: trainers' recipe lists are read completely, also when a filter in the trainer window is switched off (B025).
- Fixed: opening a quest window in a dungeon no longer shows a Lua error when the game hides who gives the quest; the
  rest of the quest screen is still recorded (B026).

## 2.16.4 (2026-12-22, protocol 3.5, schema 14, LibGuildSync MINOR 12)
- Fixed: looking at another player's professions (chat link, guild member) no longer stores their recipes as yours. Professions
  added that way are removed from the saved data and ignored when guild members on older versions send them; if your own
  recipe list was replaced, open that profession once (B024).
- Your own recipe lists are emptied once per character after this update, because a list replaced by another player's
  cannot be told from a real one. Open each of your professions once; a chat line names the ones still missing (B024).
- New: `/ps books` lists your own profession books as the guild sees them; `/ps books clear` empties your recipe lists for
  you and the guild so you can read them again, `/ps books send` sends them again.

## 2.16.3 (2026-12-20, protocol 3.5, schema 14, LibGuildSync MINOR 12)
- Fixed: in combat in a dungeon or raid, guild sync messages now wait and go out after the fight instead of being
  refused and logged as errors; recipe drop alerts older than 15 minutes are dropped instead of sent late (B022,
  LibGuildSync MINOR 12).

## 2.16.2 (2026-12-19, protocol 3.5, schema 14)
- Fixed: looting a recipe in a dungeon or raid no longer shows a Lua error when the game hides your target's identity;
  the drop is still counted, without the creature's name (B023).

## 2.16.1 (2026-12-18, protocol 3.5, schema 14)
- Fixed: hovering a looted item (blue items, recipes) no longer shows a Lua error when the game hides the name of the
  creature it dropped from; the "Drops in" line then shows the place without that name (B021).

## 2.16.0 (2026-12-18, protocol 3.5, schema 14)
- **Quest item loot places**: items the quest lines ask for count as observed drops whatever their quality (same
  `lootp` record, place normalized to uiMap and whole percent; no protocol or schema change). The quest line's item row
  gets a map icon for the newest loot place with a map position (mine or the guild's); More info drop lines seen on
  Forever get a map icon each (feature 178).

## 2.15.0 (2026-12-18, protocol 3.5, schema 14)
- **Quest places on the map**: in a quest line's window, map icons on "Starts at" / "Turn in at" and on the quest row
  (the next place to go) open the world map with the game's map pin (the zone is found by its name in this client; a
  place the game showed elsewhere is pinned there). A tick box on every quest row marks a quest done or not done by
  hand (per character, this client only, never sent); it ends by itself once the game's done answer changes. Schema 14
  adds `qdone` (additive) (feature 177).
- The Quests tab redraws its done counts on quest log changes.

## 2.14.0 (2026-12-18, protocol 3.5, schema 13)
- **Quest data check**: opening a quest of a quest line at an NPC (offer, hand-in, reward page) records what the game
  shows (giver/ender and where, items and money asked for, rewards; this client only, nothing is sent). The Quests
  window marks a quest whose data differs with a red question mark; a click opens "Differences to the game" (data next
  to what was seen, then what the data lacks). Data gaps are filled from what was seen, marked "(seen in game)".
  Schema 13 adds `qseen` (additive) (feature 176). Dev build: `/psd fake qdiff` makes up differences to check the UI.
- Fix: a handed-in quest redraws the Quests window again (the attunement scan's handler had replaced it).

## 2.13.0 (2026-12-18, protocol 3.5, schema 12)
- **Observed drops**: every item of rare (blue) quality or better that you loot yourself is counted with its place
  (dungeon or raid, or map area; the creature when the client tells it). Loot from lockboxes or clams opened in the
  bags is not counted. Shared with the guild (new privacy switch "Share where I loot rare items", on by default).
  Protocol 3.5 additive (HELLO `lrev`, WANTL / LOOTP); schema 12 adds `lootp` (feature 175, tracking part).
- **Misc Items "Drops"**: a new mode after Keys lists every rare item the guild looted: where it drops (top place,
  "+N more"), how often it was seen, who looted it; the selected row lists every place with its count.
- **Tooltip line** "Drops in: <place>" on items the guild looted (setting under Recipe drops, on by default).
  `/ps lootp` prints what the client tells about the loot place and source, and my record.
- **More info**: a plain right-click on an item or recipe row (recipes, detail title and reagents, Misc tables, orders,
  the order window icon, quest line items and rewards) opens one shared menu; "More info" opens a panel "Where it
  comes from": drops, vendors, how to learn the recipe (trainers, recipe items), quest rewards and guild crafters
  (online first). Each line has a badge: D Classic data, F seen on Forever, D+F both; disagreements are listed at the
  end. Below the sources the panel shows what the guild's data holds: item level, required level and sell price; who
  has it and where (bags, bank, mail, guild bank) and how old that is; who looted it, how often and when; the orders
  for it (who ordered, who crafted, status, when; how many were crafted); and when any of it last changed. The tooltip line also names Classic drops, "World drop" or "Sold by:" once the dataset is filled.
- **Item sources dataset** `Core/Data/ItemSourceDataset.lua` (empty until the first scrape) with the tools
  `tools/item-sources.lua` (item list, Classic import, fold of looted places) and `scrape.py items`.

## 2.12.0 (2026-12-17, protocol 3.4, schema 11, LibGuildSync MINOR 10)
- **Quests flap (beta)**: a new side flap lists pre-BiS quest lines (first: Dungeon Set 1 -> 2, "Tier 0.5") for the
  chosen class and faction. A line opens a popup that walks its quests in order with collapsible headers: quest state
  (done / in log / open), where it starts and ends, required and reward items, your bag/bank count, which guild
  members can craft an item and who holds it. Left-click opens the recipe; right-click offers Create order and (with
  Auctionator) Add to buy list: crafted item / reagents, for the missing count. Data is generated by
  `tools/questlines/` from the Wowhead guide (ids only; names from the client) (feature 173).
- **Quest item sharing**: new privacy switch "Share how many quest line items I hold", off by default. Protocol 3.4
  additive (HELLO `qrev`, WANTQ / QITEMS); schema 11 adds `qitems`. 3.3 peers keep syncing everything else.

## 2.11.0 (2026-12-16, protocol 3.3, schema 10, LibGuildSync MINOR 10)
- **Side flaps**: the window's tabs and the Options button are icon flaps on its right edge (like the spellbook
  tabs), with a tooltip each; the Orders flap carries the unseen count as a badge. The tab content gains the freed
  top row. The minimap button shows a hammer (feature 133; UI only).
- **Change log in game**: a book flap below the Options gear opens the whole version history, newest first, a
  few short lines per version (`Core/Data/ChangeLog.lua`, English; feature 134; UI + static data only).
- **Footer**: the sync light moved from the title to the window's bottom left (every tab); on the Recipes tab your
  profession buttons (now 20 px) and the "<- CLICK HERE" hint sit right of it, below the table, so the filter row
  has its full width (feature 135; UI only).
- **Filter row**: the recipe search comes first (wider, its hint inside the box), and the profession dropdown is a
  checkbox menu: tick several professions at once, none ticked shows all (feature 136; UI only).
- **Request icon**: the Request button of the recipe detail panel is a crate icon next to the buy icons; the note box
  gets the freed width, and a greyed icon says why in its tooltip (feature 137; UI only).

## 2.10.0 (2026-12-15, protocol 3.3, schema 10, LibGuildSync MINOR 10)
- **Modifier clicks** on every recipe, item and player name ProfessionShare shows (Recipes and Orders rows, detail
  panel, Misc Items, order window, order mail compose, lockbox panel, cooldown grid): Shift-click links into the open
  chat box, else puts the plain name into the Auction House search box (a player name: `/who`); Ctrl-click previews
  wearables in the Dressing Room. Plain clicks are unchanged; tooltips name the clicks (feature 131; UI only).
- **Buy list from the recipe overview**: with Auctionator, the Recipes tab detail panel has two icons next to
  **Request**: put the crafted item, or its reagents, times the quantity on the same Auctionator buy list the order
  actions fill. Greyed out with the reason when the recipe makes no item or has no reagent data; the same recipe adds
  up (max 99) (feature 132; local setting `db.ui.buyListRecipes`, protocol and schema unchanged).

## 2.9.0 (2026-12-12, protocol 3.3, schema 10, LibGuildSync MINOR 10)
- Recipes tab: a **Players** menu next to Category shows only the recipes the ticked guild members know (crafters
  narrowed to them; works with Mine only, Not learned, Category and search). The recipe count moved into the Name
  header ("Name (12)") and the profession dropdown shows just the profession, so the bar fits beside your profession
  buttons (feature 125).

## 2.8.1 (2026-12-11, protocol 3.3, schema 10, LibGuildSync MINOR 10)
- Lockbox jobs reset: a job created before 2026-12-11 00:00 UTC (`BoxJobs.RESET_BEFORE`) is dropped on load and
  refused from any peer, so older builds cannot push stale jobs back. Jobs from 2.6.0 to 2.8.0 had gone stale after the
  updates. Boxes still in the mail are not touched; only their tracking goes. Protocol and schema unchanged.

## 2.8.0 (2026-12-10, protocol 3.3, schema 10, LibGuildSync MINOR 10)
- Lockboxes are **off by default**, also for players who used them before. The options are grouped in a new Options
  section **Lockbox mail**, every one off by default: **Show the lockboxes at the mailbox** (the Sending/Unlocking view;
  off also means the return mail of unlocked lockboxes is not filled in by itself), **Take lockbox mails out by
  themselves**, **Notify me: count on the tabs**, and the timeout for boxes not unlocked in time (**never**). The order
  mails keep their own option in Options > Mailbox (on); the side tabs show only with both views on (feature 099;
  protocol and schema unchanged).

## 2.7.1 (2026-12-09, protocol 3.3, schema 10, LibGuildSync MINOR 10)
- Fixed: opening Misc Items ("Sonstiges"), above all Found recipes with a lot of guild data, could freeze the game,
  worst with Questie loaded: the tab rebuilt itself for every item the game loaded. It now redraws at most once per
  second, and only for items it is still missing (B018).

## 2.7.0 (2026-12-08, protocol 3.3, schema 10, LibGuildSync MINOR 10)
- **Lockboxes: unlock and send back** (feature 089; protocol 3.3 and schema 10 unchanged): the rogue no longer opens the
  boxes and takes out the loot. Lockboxes > Unlocking (was Opening) lists every mail of boxes with its boxes (grey =
  still locked) and one button per mail: **Unlock (n)** picks the lock of the mail's next box, then **Create mail**
  fills the mail back with the boxes (at the mailbox usually by itself, unlocked boxes first), then **Send**. Boxes
  picked by hand count too. The sender opens the boxes. The loot and gold reading is
  gone. A sender on 2.6.0 sees the rogue's progress as "Opening k/n".
- Lockboxes > Sending: the rogue is picked from a dropdown of all guild rogues instead of a button that cycles through
  them.

## 2.6.0 (2026-12-07, protocol 3.3, schema 10, LibGuildSync MINOR 10)
- **Lockboxes to rogues** (feature 084; protocol 3.3 additive, schema 10): the mailbox panel has side tabs, Order mails
  and Lockboxes. Lockboxes > Sending shows the lockboxes in your bags as icons (click to include, up to 12), a guild
  rogue who can open them (rogues now share their Lockpicking skill), Create mail and Send. Lockboxes > Opening is the
  rogue's side: the mailbox takes the boxes out by itself, one button picks and opens each box, what every box held
  (items and copper) is logged on the job for both of you, and after the last box a return mail with the loot is
  prepared; boxes that cannot be opened go back with Return. Job rows show a red (outgoing) or green (incoming) arrow
  and the boxes or the loot as item slots; a red count on the Opening and Lockboxes tabs shows the jobs waiting for a
  rogue. Options > Mailbox: the count, auto-take, and what happens to boxes not opened in time. `/ps boxes` lists the
  jobs and opens their history. Older versions ignore all of it. Dev build: `/psd fake box`, `boxtest`, `boxprobe`.

## 2.5.4 (2026-12-06, protocol 3.2, schema 9, LibGuildSync MINOR 10)
- **Tolerant record checks** (feature 079; protocol 3.2 and schema 9 unchanged, nothing sent changes): a guild
  member's record (recipes, offers, keys, reputation, discoveries, cooldowns, feedback) or order is no longer dropped
  whole because it holds one value this build does not know or more entries than its limit. The unknown entry is
  skipped (an unknown order state counts as done), the rest is cut to the limit the same way on every client, and
  `/ps trace` notes it. Broken data is still rejected. This lets later versions add values without older clients (from
  this one on) losing data.
- Developer tooling only: builds and the dev install now use the shared Python pipeline (`tools/pipeline/build.py`,
  `tools/pipeline/deploy.py`, settings in `tools/pipeline.json`); `tools/package.ps1` and `tools/deploy.ps1` are gone. The
  dev install is a copy (re-run deploy, or `--watch`, before `/reload`). The "TOC is out of date" message names the new command.

## 2.5.3 (2026-12-05, protocol 3.2, schema 9, LibGuildSync MINOR 10)
- A sync announcement the game blocks (lockdown in combat or instances) is sent again 30 s later instead of being lost, so guild members learn about your changes sooner (LibGuildSync MINOR 9 -> 10, B015 of GuildGames).

## 2.5.2 (2026-12-04, protocol 3.2, schema 9, LibGuildSync MINOR 9)
- Fixed (B014 of GuildGames): no more Lua error "a secret string value" from the guild sync library when a system chat line arrives in combat or an instance; the unused handling of "No player named ... is currently playing" is gone (LibGuildSync MINOR 8 -> 9).

Until 0.7.3 the addon was called **TalentShare**; the entries below that version keep the old name.

## 2.5.1 (2026-12-04, protocol 3.2, schema 9, LibGuildSync MINOR 8)
- Fixed (B013): an update no longer drops the guild data other members sent. Since 0.4.2 every version change dropped
  it, and it came back only from members online with a compatible build (not from 1.x members after the 2.0 cut, nor
  from members who have not chosen to share since 2.4.0). Now it is dropped only when `Store.PEER_DATA_EPOCH` is raised
  (stored `peerEpoch`; a save without it counts as current, so this update keeps the data too). Protocol and schema
  unchanged.

## 2.5.0 (2026-12-04, protocol 3.2, schema 9, LibGuildSync MINOR 8)
- **Craft cost and flip columns** (feature 075, UI only; protocol and schema unchanged): with Auctionator the Recipes
  table shows Craft cost (mats of one craft at AH price, else vendor price), Best cost (each mat bought or crafted
  from its own mats, whichever is cheaper), Flip and Best flip (item AH price minus each cost). Held items are not
  counted. New option "Craft prices in the Recipes table" (on by default): off, nothing is worked out and the columns
  are gone.

## 2.4.0 (2026-12-04, protocol 3.2, schema 9, LibGuildSync MINOR 8)
- **Opt-in sharing and Privacy settings** (feature 074; protocol and schema unchanged): on the first window open a
  question asks "share my data" or "only read" (sharing asks once more to confirm that shared data cannot be deleted).
  Until a choice is made, and in "only read", HELLO announces none of my records, pulls of them and catalog requests are
  not answered, recipe drops are neither sent nor answered, and orders, order chat, order mails and dibs are refused.
  New settings section "Privacy": the main switch plus switches for reputation, keys and attunements, craft cooldowns,
  found recipe places, recipe drops (moved here from "Recipe drops") and developer diagnostics. Existing installs count
  as not chosen: they ask on the next window open.
  Every send passes one last privacy check (scheduled answers included); a reader relays the others' orders but not
  its own, and records no order mails or pickups.

## 2.3.0 (2026-12-04, protocol 3.2, schema 9, LibGuildSync MINOR 8)
- **Professions in Misc Items** (feature 072, UI only; protocol and schema unchanged): a "Professions" mode lists every
  member's professions with skill, max, recipe count and (optional column) character level, sortable by every column,
  filtered by "Players" and "Professions" checkbox menus and the search box.
- **Trainers in Misc Items** (feature 073, UI only; protocol and schema unchanged): a "Trainers" mode lists every trainer
  guild members have found (and any the dataset names) per profession, with place, recipes taught, skill range, first
  finder and time; sortable, "Professions" checkbox filter, recipe list on select and in the tooltip.

## 2.2.0 (2026-12-04, protocol 3.2, schema 9, LibGuildSync MINOR 8)
- **Recipe sources and drops** (feature 070, protocol 3.2, schema unchanged): the Recipes detail panel shows "Learn it
  from" for every selected recipe (not only "Not learned" ones), as many lines as fit and "+n more sources", all in the
  tooltip. Recipe items looted from a creature, an object or by fishing are recorded as drops (LOOT_OPENED,
  `GetLootSourceInfo`) in a new optional record field `found.d` (`"<recipe>:<item>:<c|o|f>:<id>"`, at most 200); a
  3.1 peer drops `d` in its clean copy and keeps the rest. `tools/recipe-dataset.lua` merges drops as `d:` sources.

## 2.1.0 (2026-12-03, protocol 3.1, schema 9, LibGuildSync MINOR 8)
- Whisper cleanup (feature 067, no behaviour change): the sync trace no longer prints `via=`; mail and chat-whisper
  names use `Utility.ShortName` (was `WhisperTarget`); the test buses deliver GUILD only; the guard test pins the
  guild-only gate; the source test also checks comments and locale strings; protocol.md and the review notes mark the
  whisper paths as history (until protocol 2.11).
- **Recipe discovery** (feature 069, protocol 3.1, schema unchanged): the client's own recipe list is read once in the
  background (`/ps recipes`, `rescan`); trainers, recipe vendors, recipe items in the bags and newly learned recipes are
  read passively, and only sources nobody has are recorded and shared (`HELLO.drev`, `WANTD`, `FOUND`). Recipes tab:
  "Show" menu with "Mine only" and "Not learned" checkboxes ("Not learned" off by default) adds the recipes proven on Forever that nobody knows, greyed, with where to learn
  them. Misc Items: "Found recipes" history. `Core/Data/RecipeDataset.lua` ships what is known
  (`tools/recipe-dataset.lua` builds it from saved data); facts it covers are dropped. Dev: `/psd discovery` compares
  index, dataset, found facts and member recipes.
- Fixed (B011, found before release): clicking a "Not learned" recipe no longer overflows the stack (the spell load
  is requested once per session; the detail panel reads the recipe index).

## 2.0.0 (2026-12-03, protocol 3.0, schema 9, LibGuildSync MINOR 8)
- **Guild-only sync** (feature 065): every sync message goes on the guild channel; nothing is whispered any more, and
  addon whispers are rejected. This ends the whisper failures (realm spellings, members who just went offline, lost
  whispers that waited 45 s for the guild retry). **Hard cut:** protocol 3.0 does not sync with 1.x (protocol 2);
  both sides show their one-time "older/newer version" notice.
- Fewer messages: a record answer goes out once for everyone behind (not once per member), recipe details (names,
  reagents) are no longer in every character record but asked for once per recipe (`WANTCAT`/`CATALOG`), order pushes
  someone else already sent are dropped, login replies are coalesced, and guilds with more than 100 orders no longer
  re-push the older ones. Simulated login among 20 members: 216 chunks sent instead of 601.
- **Sync status button:** a small round light next to the window title (green in sync, yellow syncing, red stuck, grey
  off). Its tooltip shows what is left; click opens the network trace, shift-click prints `/ps comm`. The minimap
  tooltip has a one-line summary. Can be hidden on the settings page (Sync).
- Recipe drop answers go on the guild channel addressed to the looter; feedback for the developer travels on the guild
  channel too (only the developer's client keeps it).
- Diagnostics: the whisper rows of the name check are gone.
- **Reagent costs in the Recipes tab** (feature 068): the selected recipe's reagents can be broken down with **+** /
  **-** like in the mail compose window, with have/need for the Request quantity. With Auctionator each line shows
  what the missing part costs, the hover compares buying with crafting from its reagents, and icon rows under the list
  show the cost of the chosen way, the reagents' value, the item's value and the difference.
- Recipes table: new columns **AH price** (Auctionator) and **Vendor price** for the crafted item.
- Dev build: `/psd setup <name ...>` runs several fake data entries at once (guild, orders, drops, syncstates, all).

## 1.10.1 (2026-12-01, protocol 2.11, schema 9, LibGuildSync MINOR 7)
- Fixed: a guild member who logs out right after logging in (a bank character) no longer makes the chat show
  "No player named ... is currently playing" for the addon's hidden sync messages. It is written to the debug log
  instead (LibGuildSync MINOR 7). (B010)

## 1.10.0 (2026-11-30, protocol 2.11, schema 9)
- **Reagent tree** (feature 062): in the mail compose window **+** on a reagent shows the reagents it is made from,
  one level per click as deep as known recipes go (the guild catalog; the crafter's own recipe first). They cover what
  you are missing of it; the ones in your bags go into the mail, never more than the bags hold. One item per craft is
  assumed. No protocol or schema change.
- **Auctionator prices** (feature 064): with Auctionator loaded, every line of the mail compose view shows what its
  stack is worth (Items to send: what goes in; Mats and Crafted: what the order needs), and "Mail: ..." next to the
  button sums the mail. Without Auctionator nothing changes. No protocol or schema change.
- **Mailbox panel layout** (feature 063): the filter boxes are one multiselect dropdown, the mail list has a fixed
  height and scrolls (no "n more on the Mail tab"), and **Create mail** opens the compose view inside the panel over
  the list (Back returns) instead of a second window. Mats and Crafted scroll in a fixed area; Items to send has its
  own area and is always shown.

## 1.9.0 (2026-11-30, protocol 2.11, schema 9)
- **Click paths** (feature 055): every notification now leads to a place you can act on. Recipe drops you can learn
  stay until you clear them: a **Recipe drops (n)** button at the top left of the window lists them and whispers the
  looter. An order with chat you have not read is always on the Orders tab, even when it is finished or filtered out.
  The minimap button opens the window on the Orders tab while something on the board is new. The order window has
  an action row (claim, withdraw, done, cancel, whisper) and its crafter names whisper on click.
  Mail tab and settings texts no longer talk about "ticked" orders. No protocol or schema change.
- **Mailbox order panel** (feature 061): the panel next to the mailbox now lists the mails your orders need without
  queuing them first: reagents for your requests a crafter claimed, the crafted item for your claims, plus offers for
  orders you can craft. Filter boxes: My requests, I claimed, I can craft, All orders, Sent. **Create mail** opens a
  compose window with **Mats**, **Crafted** and **Items to send** (what the mail is for is already chosen; click to move
  a line, shift-click a bag item to add it); **Create Mail** fills the mail with exactly that, **Create Empty Mail**
  only recipient and tagged subject, then **Send** (without Blizzard's Send button, which the game blocks for addons; a
  mail with gold or COD is left to that button). **Finished** and **Remove** per mail. Sent mails stay greyed until
  the order closes. The panel collapses (option: starts collapsed). Crafters confirm **Mats complete** in the order window, which closes the requester's
  reagent mail. The mail icons and menu entries of the Orders tab and the order window are gone: the panel plans
  every mail. No protocol or schema change.

## 1.8.0 (2026-11-27, protocol 2.11, schema 9)
- **Mail pickup tracking** (feature 050): queued mails carry a short order tag in the subject (`[#xxxxxx]`). When the
  recipient takes the items out (take, take all, auto loot, also through other mail addons), their client records the
  pickup on the order: the requester picking up the crafted item closes the order as done, a crafter picking up the
  reagents adds a history row. The sender gets order news for it. Returned or expired mails do not count. Protocol
  2.11 (additive): order field `rcv`, HELLO `rdig`; 2.10 members keep syncing without the pickup entries.

## 1.7.0 (2026-11-27, protocol 2.10, schema 9)
- **Order mail status** (feature 049): a mail sent through the mail queue is written into its order: the History tab
  shows every mail with the items and amounts ("partly" while something is still missing, "(marked by hand)" for
  **Done** in the mailbox panel), and a complete mail of the crafted item gives the order the new status **Mailed**
  (between claimed and done; the requester still closes it). The order window can mark the item or the reagents as
  mailed / handed over by hand. The recipient gets order news for it. Orders tab: "Mailed" status with a mail icon and
  a **Mailed** filter. Protocol 2.10 (additive): order field `ml`, HELLO `mdig`; 2.9 members keep syncing orders
  without the mail entries.

## 1.6.0 (2026-11-27, protocol 2.9, schema 9)
- **Order window** (feature 048): the speech-bubble icon on an order row opens the order with three tabs: **Overview**
  (status, people, dates, note, reagents for the whole quantity with what you hold, tools, who knows the recipe),
  **Chat** (every guild member reads and writes; messages on your own or claimed orders notify you and show as a
  number on the icon) and **History** (every status change with date and time). Protocol 2.9 (additive): order fields
  `msgs`/`ev`, HELLO `xdig`, message `OMSG`, catalog `tools`; 2.8 members keep syncing orders without the chat.
- Settings, Order notifications: **Tell me about** is a dropdown listing every choice, with a new one: **Orders I have
  the profession level for** (also recipes you do not know yet when your rank is high enough; the lowest rank of a guild
  member who knows the recipe counts). No protocol or schema change.

## 1.5.0 (2026-11-27, protocol 2.8, schema 9)
- **Orders tab reworked:** one filter dropdown (which orders, plus "Show finished"); right-click an order for its
  actions (I'll craft it, Withdraw, Mark done, Cancel, Whisper, the mail and buy-list actions); the bottom button row is
  gone and **Craft** sits in the top bar (for the selected order). Each row has action icons: I'll craft it, Withdraw,
  Mark done, Cancel order, mail the reagents to the
  crafter, mail the crafted item to the requester and, with Auctionator, add to the buy list.
- **Mail queue:** the row's mail icons queue a mail (several claimers: a menu asks who gets the mats). At a mailbox a
  panel next to the inbox lists every queued mail with what your bags hold and lack; **Fill** fills that mail
  (recipient, subject, exact amounts; stacks are split into a free bag slot), you press Send. **Done** takes what is
  attached off the mail (the rest stays as the reduced need), **Delete** removes it. New **Mail** tab next to Orders
  with the same actions as row icons (Move up, Fill, Done, Delete).
  Local data only (`mailQueue`, per character).
- **Auctionator buy list** (only with Auctionator): the row's coin icon opens a dialog (reagents, **Subtract what I
  have**, when the search runs). Each added order joins one collected list; Auctionator's list "ProfessionShare buy list"
  is rebuilt from all of them and searched the next time you open the auction house (at the auction house: at once).
  The collection starts fresh after that visit. If Auctionator refuses the list, a window shows the error and the
  import text to copy. Setting **Search the buy list when I open the auction house** (section Auctionator).
- No protocol or schema change.

## 1.4.3 (2026-11-26, protocol 2.8, schema 9)
- Profession buttons (and the Craft button's "Open profession"): the Skinning button opened no window. On WoW Forever a
  profession's recipe window is opened by a hidden spell (not in the spellbook); the old macro cast the profession name
  and then Skinning's second spellbook spell, a wilderness camp spell, which closed the window again. The buttons now
  cast the window spell by id from the static table `Core/Data/ProfessionSpells.lua` (Leatherworking 1240961, Cooking
  1240956, Skinning 1240974, read in game); other professions cast only `/cast <profession name>` (one line).
- The secure buttons react to the mouse press only: registered for press and release they cast twice per click, and the
  second cast toggled the window closed. A release-only button casts nothing on Forever.
- Window spell reports: a client notes which spell opened which profession window and sends the pairs in its HELLO
  (optional field `wsp`, diagnosis only like `ver`; docs/protocol.md section 17). Only the developer's client keeps
  them; `/ps spellids` lists them against the static table. No protocol or schema change.

## 1.4.2 (2026-11-24, protocol 2.8, schema 9)
- Misc Items -> Keys: every main key has a row, also when nobody in the guild holds it (greyed out, 0 holders). The
  Dalaran sewer key (Forever) is listed for Dalaran. The key ids were checked on Forever. No protocol or schema change.

## 1.4.1 (2026-11-24, protocol 2.8, schema 9)
- Settings page, Recipe drops: new button **Announce the recipes in my bags now** (also `/ps drops scan`). Every
  tradeable recipe in the bags (each item once, at most 20, 2 s apart) is announced as if it had just dropped; members
  who can learn one get the alert, and the recipe's tooltip lists who answered. Disabled while sharing is off.
  No protocol or schema change (the normal `DROP` message).

## 1.4.0 (2026-11-24, protocol 2.8, schema 9)
- New **Cooldowns** mode in the Misc Items tab (feature 028): a grid of the timegated crafts (all transmutes as one
  tile, Mooncloth, Salt Shaker) with a cooldown sweep, time left, a "ready / all" badge and a glow while an online
  crafter is ready; a flash when a cooldown runs out. Tooltip: every crafter (online dot, time left, ready time,
  "updated ... ago"); click whispers the best crafter with the craft link, right-click picks a crafter; a switch shows
  one tile per crafter. Each client reads its own cooldowns from the game (spell, profession window, item; a seen cast
  without a reported cooldown uses the known duration as an estimate) and shares them (`HELLO.crev`, `WANTC`/`CDS`);
  the record carries the sender's time so differing clocks do not matter. `/ps cd [scan]` probes it; dev build: Dev
  tools -> fake crafters in every state and a cooldown that ends in 20 s.
- Protocol 2.8 (additive: 2.7 peers ignore `crev` and drop `WANTC`/`CDS`), schema 9 (additive: `cds`).
- New **Reputation** list in the Misc Items tab (feature 025): one row per guild member and faction (raid factions,
  recipe vendors, home cities, goblin towns, battlegrounds) with Faction, Player, Standing, Progress and Updated
  (hidden by default) columns. Every column sorts (Standing by level, then progress), a dropdown filters one faction,
  the search box matches every word in faction, member and standing. Hovering a row shows what each standing of that
  faction unlocks, the member's reached standings highlighted; clicking a member's name (or the icon) opens a whisper; the hints are static data
  (`Core/Data/FactionHints.lua`, updated with the `update-faction-hints` project skill). `/ps rep [scan]` probes it.
- Each client shares its own standings (`HELLO.rrev`, `WANTR`/`REP`): a level change at once, progress at most every
  30 minutes. Only factions the character has met are shared.
- The Recipes search and the Reputation search share one word matcher (`Model.SearchWords`, `Model.MatchesWords`).
- Protocol 2.6 (additive: 2.5 peers ignore `rrev` and drop `WANTR`/`REP`), schema 8 (additive: `rep`).
- New **recipe drop alerts** (feature 027): a tradeable recipe from my own loot that reaches my bags is announced to the
  guild (`DROP`). Every member's client reads the recipe's tooltip itself: who can learn it now gets a chat line and/or
  the minimap news icon and answers with their skill (`DROPA`), who lacks the skill answers "too low". Hovering the
  recipe shows the looter up to 3 answering members (green / red, skill, "..."). Switches: `/ps drops share|chat|icon
  on|off`. Protocol 2.7 (additive: 2.6 peers drop `DROP`/`DROPA` as unknown types).
- **Grouped settings page** (feature 029): Interface -> AddOns -> ProfessionShare (or `/ps options`) shows every switch
  in sections General (minimap button on/off), Order notifications, Recipe drops and Recipe list; the page scrolls.
- Dev build (feature 026): the six fake buttons on the Debug tab became one **Dev tools** menu (Members, Triggers,
  Probes, Cleanup; also `/psd fake <key>`). Fake members share one helper, survive `/reload` and are removed by "Remove
  all fake data". New recipe probe (`/psd recipeprobe`) and loot recorder check what a recipe item's own tooltip and my
  loot lines say, with results in `ProfessionShareDevDB.devChecks`. New pure module `Core/Data/RecipeCheck.lua`.

## 1.3.0 (2026-11-23, protocol 2.5, schema 7, LibGuildSync MINOR 6)
- New **Feedback** tab (feature 024): send feedback, a feature request or a bug report (type dropdown with a template
  text per type) to the addon developer. Bug reports attach a diagnostic snapshot (version, sync state, newest
  error/warning and recent log lines; <= 1200 bytes; opt-out checkbox). Fire and forget. Only the developer's client
  (name hash, no name in the code) pulls the new feedback record (`HELLO.frev`, `WANTF`/`FEEDBACK`) and lists the
  messages with Whisper, the snapshot and a local status (declined / answered / fixed). The sender sees a "My messages"
  menu and icon counters: sent / delivered (the developer's client picked them up) / waiting. The tab is shown only
  when the developer's character is in the player's guild.
- The **Debug** tab is hidden in the live build until `/ps debug` (which still prints the log lines) shows it for the
  session. The development build always shows it and gets a "Fake feedback" button (`/psd fakefeedback`).
- Protocol 2.5 (additive: 2.4 peers ignore `frev` and drop `WANTF`/`FEEDBACK`), schema 7 (additive: `feedback`,
  `feedbackState`, `feedbackDelivered`).

## 1.2.2 (2026-11-23, protocol 2.4, schema 6, LibGuildSync MINOR 6)
- The minimap button is also listed in the addon compartment (the addon button at the minimap) where the client has
  one, so ProfessionShare stays reachable when Leatrix Plus or another collector hides minimap buttons (LibGuildSync
  MINOR 6, LibDBIcon `AddButtonToCompartment`).

## 1.2.1 (2026-11-23, protocol 2.4, schema 6, LibGuildSync MINOR 5)
- Fix: "Momentan ist kein Spieler mit dem Namen ... online" while syncing. Own changes (record, offers, keys) are
  announced at most every 30 s instead of on every skill-up; a newer record answer to the same member replaces one still
  waiting; whispers to members the roster shows offline are dropped (LibGuildSync MINOR 5, feature 023).
- `WANTA` requests jump the send queue like `WANT`/`WANTO`.

## 1.2.0 (2026-11-23, protocol 2.4, schema 6, LibGuildSync MINOR 4)
- The "Available" tab is now **Misc Items** (German "Sonstiges") with a dropdown: Recipe items, Keys, Attunements.
  Each mode is a sortable table with its own columns, chosen in its "Columns" menu (feature 022).
- Keys: which guild members hold which dungeon key (bags, key ring, bank). Attunements: who can enter Molten Core,
  Onyxia, Blackwing Lair, Naxxramas and Upper Blackrock Spire. Synced as a small own record that is only sent after it
  changes (protocol 2.4 `arev`/`WANTA`/`ACCESS`, additive; 2.3 members keep syncing everything else).
- `/ps access [scan]` shows what the key and attunement scan sees on this client.
- Dev build only: Debug tab buttons "Fake keys" and "Fake Naxxramas" (`/ps fakekeys`, `/ps fakenaxx`) add a local fake
  member with keys / a Naxxramas attunement for testing.

## 1.1.0 (2026-11-23, protocol 2.3, schema 5, LibGuildSync MINOR 4)
- The minimap button is now a standard LibDataBroker-1.1 launcher shown by LibDBIcon-1.0 (LibGuildSync MINOR 4,
  `Widgets.CreateMinimapButton`), so button collectors (Leatrix Plus "Combine addon buttons", Minimap Button Bag,
  ElvUI, ...) and data displays (Titan Panel, ChocolateBar) find it. CallbackHandler-1.0, LibDataBroker-1.1 and
  LibDBIcon-1.0 are embedded under `Libs/` and loaded before LibGuildSync. Drag with the LEFT mouse button now.
  The position lives in `db.ui.minimapIcon` (LibDBIcon's table); the old `minimapAngle` is not carried over, so the
  button starts at its default spot (215 degrees, dev 245). The counter badge stays.
- Tooltip hint is now "Click: open window. Drag: move."
- Code comments checked against the code across the addon and the library (feature 021, comment audit run by the tests).

## 1.0.2 (2026-11-22, protocol 2.3, schema 5, LibGuildSync MINOR 3)
- A small info button at the bottom left of the window, shown for one maintainer character only: its tooltip
  lists who sent this client addon messages (from the trace) and the build each one announced in its HELLO.

## 1.0.1 (2026-11-22, protocol 2.3, schema 5, LibGuildSync MINOR 3)
- Fix: in a narrow window the recipe table ran under the recipe detail panel; it now keeps its minimum width, is cut
  off at its own edge and scrolls sideways (slider below the table, or Shift + mouse wheel).
- Fix: the minimap button was drawn inside the minimap; it now sits on the ring outside it, like other addons'
  buttons (LibGuildSync MINOR 3).
- Fix: a client that reports no realm ignored requests from guild members whose client still reports realms ("asked
  for Name-Realm but I am Name (name mismatch)" in the trace), so those members never saw its recipes or recipe items.
  Such names are now the same player (LibGuildSync MINOR 3).
- Every HELLO now names the sender's build (`ver=1.0.1/3`: addon version / LibGuildSync MINOR), shown in the Debug trace,
  `/ps comm` and the export report ("member builds seen this session"), so a log shows which build each side ran.
  Optional field: protocol stays 2.3, older clients ignore it and show as `ver=-`.
- Dev build: Debug tab "Fake request" (`/psd fakerequest`) replays a request that names me with a realm against my
  real data; the answers are captured, not sent, and printed and traced as SIMULATED.

## 1.0.0 (2026-11-21, protocol 2.3, schema 5, prefix PShare)
- **Renamed to ProfessionShare** (2026-11-21). New addon folder `ProfessionShare`, SavedVariables `ProfessionShareDB`,
  slash commands `/ps` and `/professionshare` (dev build: `/psd`, `ProfessionShareDevDB`), addon-message prefix `PShare`
  (`PShareDev`). Clean break: ProfessionShare does not sync with TalentShare 0.7.3, and the old saved data is not read
  (open each profession once to rescan; guild members' data comes back over sync). Remove the old TalentShare folder.
- Dev build: the Debug tab's "Fake enchanter" works when the client reports no realm (it refused with "my own name
  is not known yet"); it is then called "Fake Enchanter" without a realm, like every other name on that client.
- Name check: a client that reports no realm at all (WoW Forever, seen 2026-11-21) is shown as handled when names are
  realm-free, instead of a problem in `GetNormalizedRealmName()`.
- Internal: the build identity, slash dispatcher and the `comm`/`hello`/`debug`/`trace` commands come from LibGuildSync
  MINOR 2 (`Addon` module, shared with GuildGames; GuildGames feature 019). Same names, same output.

## 0.7.3
Player-facing notes (English/Deutsch): `RELEASE_NOTES.md`. Protocol 2.3, schema 5 (both unchanged). Bug fix only.
- **Fix (feature 017):** most enchants showed their tools and reagents ("Werkzeuge: ...") instead of their effect, because
  the effect text is only available once the game has loaded the spell and the tooltip fallback read the wrong lines.
  Now only the spell description is used; it appears as soon as the game has loaded it (the detail panel and search
  update by themselves, a tooltip on the next hover).

## 0.7.2
Player-facing notes (English/Deutsch): `RELEASE_NOTES.md`. Protocol 2.3, schema 5 (both unchanged). Feature 017.
- **Enchants show what they do** (feature 017): recipes that make no item (enchantments) show their effect in the recipe
  tooltip and under the title in the detail panel, and the search finds them by it. Each client reads the text itself
  (recipe id = spell id), in its own language; nothing new is sent or stored.
- Dev build: Debug tab -> "Fake enchanter" (`/tsd fakeenchanter`) adds a test enchanter for checking this without one.

## 0.7.1
Player-facing notes (English/Deutsch): `RELEASE_NOTES.md`. Protocol 2.3, schema 5 (both unchanged). Bug fix only.
- **Fix: the window can be opened, closed and used in combat.** It holds secure buttons (profession scan buttons,
  Craft), and a frame with secure children is protected: the game blocked showing or hiding it during combat. The secure
  buttons now leave the window when combat starts and come back after it (`UI/SecureDock.lua`); they cannot be used in
  combat anyway. Blocked actions are now logged (`/ts debug`, `/ts export`).

## 0.7.0
Player-facing notes (English/Deutsch): `RELEASE_NOTES.md`. Protocol 2.3 (unchanged), schema 5. Features 015, 016.
- **Games moved out:** the coin flip and the slot machine are now the separate addon **GuildGames** (`/gg`). The Games
  tab, the `/tsd anim` and `/tsd game` dev commands and the game strings are gone. Schema 5 deletes the stored game
  results and settings (fresh start: GuildGames does not import them).
- **LibGuildSync-1.0:** the transport (chunking, pacing, reassembly, guild gate, echo/realm learning), the record-pull
  engine (HELLO -> WANT -> record, retries on GUILD), names, log, trace, locale, events and window helpers are now an
  embedded library shared with GuildGames (`Libs/LibGuildSync`). The wire format is unchanged: 0.6.0 members keep
  syncing recipes, orders and items. Their `grev` is ignored and their `WANTG`/`GAMES` are dropped. When both addons
  run, they share one send budget, so together they stay inside the server's addon-message rate.
- Dev setups: re-run `tools/deploy.ps1` (it links `Libs\LibGuildSync` and regenerates the dev TOC) and restart the game.
  `tools/package.ps1` copies the library into the zip (and takes `-ZipVersion` for test builds).
- **Recipes table** (feature 016, UI + local settings only): the recipe list has column titles (Item level, Req. level,
  Profession, Skill, Category), recipe names in the item's quality colour, and sorts by item level (highest first) by
  default. Click a column title to sort by it, click again to flip. `/ts options` -> "Recipe list" switches each column
  on/off and sets the sort. The "{n} crafters" text per row is gone (crafters stay in the detail panel).
- **Resizable window** (feature 016): drag the grip at the bottom right; every tab's list grows with the window and the
  size is remembered.

## 0.6.0
Player-facing notes (English/Deutsch): `RELEASE_NOTES.md`. Protocol 2.3, schema 4.
- **Games tab** (feature 014, protocol 2.3, schema 4): an animated coin flip. Enter a stake in gold, silver and copper (1c to 100 000g), pick heads or tails,
  flip; the coin is tossed and spins before it lands. Every member's wins and losses (gold amounts) appear on a guild
  leaderboard (this week / all time), with the 15 latest flips and last week's winner. For fun only: no gold changes
  hands, the addon never reads or moves gold. 2.2 members keep syncing everything else. Dev build: `/tsd anim` (animation
  probe), `/tsd anim speed <x>`, `/tsd game sim <n>`; offline: `luajit tools/coinflip.lua`.
- **Slot machine** (Games tab -> Slots): 3 reels x 3 rows, 5 paylines (3 rows, 2 diagonals), animated reels with
  staggered stops, lever, chasing lights, payline highlights, payout count-up and a coin shower on big wins. Its own
  leaderboard and recent spins; the game selector at the top of the tab switches between the games.
- Internal: duplicated helpers merged into one copy each (`Util.Count/SortedKeys/Wipe/Refill/SanitizeMap/Me/ChatSafe`,
  `Store.Knows/RecipeCount`); the safer variant won where copies differed (feature 012). No player-visible change.
- Internal: `Core/` grouped into layer folders `Base`, `Debug`, `Data`, `Net`, `Game`, `View` (see README "Develop").
  Load order unchanged. Dev setups: re-run `tools/deploy.ps1` and restart the game.
- Internal (feature 013): every code name written in full words (`docs/coding-conventions.md`), LuaLS type annotations
  on every module function and shared table shape, files `Util.lua` / `Comm.lua` / `Diag.lua` renamed to `Utility.lua` /
  `Communication.lua` / `Diagnostics.lua`. Wire fields, SavedVariables keys and slash commands are unchanged.
- Logging: one helper, `Core/Base/Log.lua` (`Log.Error/Warning/Information/Debug/Exception/Protected`), with one line
  format `time LEVEL [area] message :: key=value`. Errors that were swallowed before (failed saved-data migration,
  failing event handlers, refused sends, failed whispers, profession window reads) are now logged with their details;
  `/ts debug` and the `/ts export` report show the log.
- Fixed: `Utility.ResetRealmAliases` (used by the tests) assigned globals instead of resetting the first-name index.

## 0.5.0
Player-facing notes (English/Deutsch): `RELEASE_NOTES.md`. Protocol 2.2 and schema 3 unchanged.

- Orders tab: **Craft** button: the first click opens the order's profession with the recipe selected, the next click
  crafts the ordered quantity (feature 009).
- Recipes, Orders and Available tabs: hovering a row's icon shows the recipe or item; clicking it opens a whisper with
  the link already typed in (crafter, requester/claimer, owner). Clicking a crafter in the recipe details also inserts the link.
- Notifications (feature 010): a new order for one of your professions, or someone claiming/finishing your order, shows
  a red number on the minimap button and the Orders tab, a letter icon, a chat line and a sound; optional screen message
  and taskbar flash. Everything can be switched in the new options panel (**Options** button, `/ts options`, game
  settings > AddOns).
- Recipes tab (feature 011): the profession button is now a dropdown, a new **Category** menu filters by what a recipe
  makes (head, chest, food, ... with checkboxes), and the search takes free text that also matches the item's effect and
  stats (e.g. "Beweglichkeit").

## 0.4.2
Player-facing notes (English/Deutsch): `RELEASE_NOTES.md`.

- **Fix (cause of "recipes still do not sync" in 0.4.1, from a live export):** one Forever guild spans several realms
  (`CAMWOW EU4 Realm 1/3/5 PvE`, `CAMWOW EU5 Realm 3 PvE`), while the roster and chat senders carry no realm. Every client
  appended its own realm, so a member was `Dorn Vask-...Realm5` on one client and `Dorn Vask-...Realm3` on another:
  requests were ignored as "name mismatch". Where names carry no realm (surnames, or a roster without realm suffixes) the
  realm is no longer part of a player's identity (`Util.RealmFree`); stored keys from other realms are moved on load.
- Members still on 0.4.0 on another realm: a whispered answer carries my record under the name they asked with, and
  requests to them add their first name in their realm (learned from their own requests).
- Name check: new row "realm in player names".
- **Fix (UI broken after switching versions until `/ts clean confirm`):** on the first login with another version than
  the saved data, everything other members sent is dropped once and fetched again (`Store.ResetPeerData`): characters,
  offers, catalog entries of their recipes, hidden items, the trace. Kept: my own character record, my offers, the
  catalog entries of my recipes, all orders, UI settings. `db.version` remembers the version.

## 0.4.1
Player-facing notes (English/Deutsch): `RELEASE_NOTES.md` (also the GitHub release text).

- **Sync diagnostics (feature 008):** new **Debug** tab lists every sync message sent and received with what happened to it and why (filters All / Incoming / Outgoing / System / Problems, live status line, Send HELLO, Clear). **`/ts export`** (or the tab button) opens a copyable diagnostic report (identity sources, transport state, records held, orders with the source of their name, network trace, debug log) for the addon author. New `/ts trace [n] [problems]`, `/ts ident`, `/ts debug [n]`; `/ts comm` shows send failures. A one-time chat warning appears when the character name does not match the guild roster.
- **Fix:** addon whispers to a same-realm player now always use the character name, also when the client's `Ambiguate` returns `Name-Realm` unchanged (the 0.3.2 "no player named ... online" failure could persist for background sync whispers and the realm suffix stayed visible in lists).
- **Fix:** sync no longer starts before `PLAYER_LOGIN` and reads the character name at use time; an alt could otherwise answer and advertise as the previously played character (SavedVariables are account-wide).
- **Fix (confirmed cause of "recipes and recipe items do not sync"):** on WoW Forever characters have a surname ("Dorn Vask"). The addon called you only "Dorn", while the guild roster and all messages say "Dorn Vask", so requests for your data were never answered, your data was refused, and your own messages were taken for another player. Your name is now first name + surname; data saved by 0.4.0 under the first name is moved automatically. Members still on 0.4.0 keep exchanging recipes and items with 0.4.1 (requests also carry their old first-name form).
- **Fix:** player names are compared and stored in one canonical form, whatever spelling of the realm the guild roster, the chat events or the own client use; the server's spelling of the own realm is learned from the roster and from the own guild messages. Stored data is converted automatically.
- **Sync no longer depends on whispers alone:** a request that gets no answer within 45 s is repeated on the guild channel and answered there (protocol **2.2**, additive); one answer serves every member that was behind. Every client also sends a HELLO every 15 minutes, so missed changes are found.
- Orders carry the recipe name, so they show the right name even before the recipe data of a crafter has arrived.
- Analysis of the 0.4.0 report "orders sync, recipes and recipe items do not": `review/sync-0.4.0-diagnosis.md`.
- Retry rule: a pull that got no answer after three tries is started again by the member's next HELLO after 60 s (as in 0.4.0); a 10-minute lock in a draft made the 30-member soak test fail about once in 100 runs.
- Wire protocol **2.2** (additive: `via` on WANT/WANTO, optional `name`/`loc` on orders; 2.1 clients keep syncing and show a one-time "newer version" notice). SavedVariables schema (3) unchanged (new additive key `trace`; names re-keyed in place).

## 0.4.0
- **Available tab (feature 007):** tradeable recipe items (item class Recipe) in bags, bank, reagent bank, mail, guild bank (per tab) and own auctions are listed automatically for the whole guild, with owner, locations, profession and age. Anyone can call **dibs**; all dibs are visible (oldest first) and each player removes only their own by pressing the button again. "Remove from my list" hides an offer locally; it returns when its owner's list changes. Handing items over stays manual. `/ts offers` shows what the scan sees. See `features/007-recipe-items-board/doc.md`.
- Wire protocol **2.1** (additive: optional HELLO field `orev`, new messages `WANTO`/`OFFERS`; 0.3.x clients ignore them and keep syncing everything else). SavedVariables **schema 3** (new `offers`, `hidden`; schema 2 data kept).
- `/ts clean` also removes offers.

## 0.3.2
- **Whisper fix:** same-realm players are now whispered by character name only. The `Name-Realm` form made the game answer "no player named … is online", for the whisper buttons and for the addon's own background whispers (sync requests and replies). Other realms keep `Name-Realm`.
- Lists show same-realm characters without the realm suffix (crafters, order requester and claimers).
- Clicking your own character in the crafter list no longer tries to whisper you.
- Wire protocol (2.0) and SavedVariables schema (2) unchanged.

## 0.3.1
- **Build flag:** one definition in `Core/Init.lua` (`ns.BUILD`, TOC `## X-Build: dev` or a folder name containing "dev"); the comms prefix, SavedVariables, frame names and slash commands of the dev build are all derived from it, so a dev build and the live addon never share data or addon messages. `tools/deploy.ps1` and `tools/package.ps1` now verify the generated dev TOC and the shipped live TOC; a TOC that saves a different global than the build uses is reported.
- Dev client no longer fails with a chain of nil-index errors when its generated TOC is stale: one message names the missing modules and the fix (`tools/deploy.ps1`, then restart the game).
- Tests: build-flag and TOC-invariant tests, stale dev TOC detection.
- Wire protocol (2.0) and SavedVariables schema (2) unchanged.

## 0.3.0
- **Protocol 2.0 (breaking, intentional):** every chunk header now carries `major.minor`, so incompatible versions are detected before anything is buffered and the player gets ONE notice (newer / older version in the guild). Same major with a different minor still syncs. 0.1/0.2 builds cannot sync with 0.3. See `docs/protocol.md`.
- **Inbound gate:** only `GUILD` messages and whispers from guild-roster members are processed; non-guild players can no longer request your recipes or inject data.
- **Strict input validation:** all peer and saved data is rebuilt by allow-list copy (finite numbers, bounded ids and timestamps, UTF-8 strings without control characters, safe icons); catalog entries are accepted only for recipes the sender knows.
- **Display safety:** peer text (notes, names) is escaped so `|c`/`|T`/`|H` codes show as literal text.
- **SavedVariables schema 2:** persisted data is re-validated on load; data written by a NEWER addon is left untouched (session runs unsaved, one notice) instead of being overwritten.
- One version source (TOC; read at runtime); release workflow now triggers on `v*` tags, checks the tag against the TOC version and scopes the CurseForge token to the packager step.
- Packaging: `tools/package.ps1` writes forward-slash zip entries (Windows PowerShell's `Compress-Archive` wrote backslashes) and verifies the zip.
- Docs: `docs/protocol.md`, `docs/vendored-libs.md`. Details: `features/006-hardening-and-version-compatibility/doc.md`.

## 0.2.0 (never released on its own; included in 0.3.0)
- Localization: UI in English/German, profession/recipe names resolved per viewer (mixed-language guilds merge), case/accent-insensitive search, UTF-8-safe order notes (fixes requests with long multi-byte notes doing nothing). See `features/002-localization-layer/doc.md`.
- Profession icons in the Recipes tab: one click per profession (a secure button, like the macro `/cast <profession>`) reads its recipes instead of cycling through the pages of the profession menu; new recipes are picked up automatically. See `features/005-profession-scan-buttons/doc.md`. (An automatic scan was tried and removed: the game blocks addons from opening professions.)
- `/ts clean confirm` wipes all locally stored data (cached guild data, recipes, orders). See `features/004-clean-command/doc.md`.
- Dev builds install side by side as `TalentShare-Dev` (own data, prefix and `/tsd`). See `features/001-dev-live-coexistence/doc.md`.
- Wire format and SavedVariables schema unchanged (additive fields only): interoperates with 0.1.0.

## 0.1.0
- First version: profession/recipe sharing over the guild addon channel, recipe browser, shared order board.
