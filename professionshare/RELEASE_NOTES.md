# ProfessionShare 2.16.4

**Please open each of your professions once after this update, on every character.**

A fix: looking at another player's professions (from a chat link, for example) stored their recipes as yours and showed
them to the guild. ProfessionShare now only reads your own profession windows. Professions that were added by mistake
disappear on their own.

A recipe list that was overwritten this way looks just like a real one, so your own recipe lists are emptied once per
character. Until you open a profession again, the guild does not see you as a crafter for it and you may miss order
alerts for its recipes. A chat line at login names the professions still missing. Your orders, skill levels and settings
stay as they are.

New: `/ps books` shows your professions as the guild sees them. `/ps books clear` empties your recipe lists so you can
read them again, and `/ps books send` sends them again.

Everyone should update: players on older versions can still send wrong recipes to the guild. It works together with 2.16.x.

# ProfessionShare 2.16.3

A fix: in combat in a dungeon or raid the game refuses addon messages, and ProfessionShare logged each refusal as an
error. Guild sync messages now wait until the fight is over and go out then; recipe drop alerts that waited longer
than 15 minutes are left out instead of arriving late. Updating is recommended; it works together with 2.16.x.

# ProfessionShare 2.16.2

A fix: looting a recipe in a dungeon or raid could show a Lua error, and some players turned their addons off because
of it. The recipe drop is now counted without the error; when the game hides who you are targeting, the drop is kept
without the creature's name. Updating is recommended; it works together with 2.16.0 and 2.16.1.

# ProfessionShare 2.16.1

A fix: hovering an item you just looted (blue items, recipes, quest items such as a Dark Rune) could show a Lua error,
mostly in combat or in dungeons. The tooltip now shows where the item drops without the error; when the game hides the
creature's name for a moment, the line shows the place only. Updating is recommended; it works together with 2.16.0.

# ProfessionShare 2.16.0

Quest items now remember where they were found. When you or a guild member loot an item that a quest line asks for,
the addon notes the spot, whatever the item's quality. In a quest line window the item gets a small map icon: click it
and the world map opens with a pin where the item was looted most recently. Right-click the item and pick More info to
see every place it was looted, each with its own map icon.

The places are shared with the same Privacy option as the places of rare drops (on by default). The update is
optional: older versions simply show the quest items among the drops.

# ProfessionShare 2.15.0

Quest places are on the map now. In a quest line window, every place where a quest starts or is turned in has a small
map icon: click it and the world map opens there with the game's map pin on the spot. The quest itself has a map icon
too, pointing at where you need to go next: the quest giver before you have the quest, the place to turn it in while
it is in your quest log.

Each quest also has a tick box. If the game shows a quest as not done although you finished it (or the other way
round), click the box to set it by hand. A box set by hand turns orange, counts everywhere in the Quests tab and is
undone with another click. It ends by itself as soon as the game's own answer changes. It is saved for each of your
characters on your own computer and is not shared.

The Quests tab now updates its "done" counts as soon as your quest log changes.

The update is optional: it changes nothing for guild members on older versions.

# ProfessionShare 2.14.0

Quest lines now check themselves against the game. When you open a quest of a quest line at an NPC (the offer, the
hand-in or the reward page), ProfessionShare notes what the game shows: who gives or takes the quest and where, the
items and gold it asks for and its rewards. If that differs from the quest data, the quest gets a red question mark
in the quest line window. Click it to see the data next to what the game showed. Where the data is missing something,
the window fills it in from what you saw, marked "(seen in game)". This stays on your own computer and is not shared.

Handing in a quest updates the quest line window right away again.

The update is optional: it changes nothing for guild members on older versions.

# ProfessionShare 2.13.0

Right-click any item or recipe in ProfessionShare (recipe list, recipe details, Misc tables, orders, quest lines) and
choose "More info". A window shows everything known about the item: where it drops, who sells it, how to learn its
recipe, which quests reward it and which guild members can craft it. Below that you see who in the guild has the item
and where, who looted it and when, and the guild orders for it, with who crafted them. Click an online member there to
whisper them.

Every rare (blue) or better item you loot is now counted together with the dungeon or area it dropped in, and shared
with your guild. Misc Items has a new "Drops" list with all of them, and item tooltips show where the guild looted an
item. You can switch the sharing off in the options ("Share where I loot rare items") and the tooltip line under
Recipe drops.

Drop and vendor data from the classic game database will be added in a later version; for now the window shows what
you and your guild have seen. Members on older versions keep syncing everything else, so you can update whenever it
suits you.

# ProfessionShare 2.12.0

New Quests flap (beta): pick a pre-BiS quest line, starting with the Dungeon Set 1 to 2 quests ("Tier 0.5"), and
scroll through its quests in order. Each quest shows whether you have done it, where it starts and ends, and the items
it needs, with how many you already have. For items a profession makes you see which guild members can craft them.
Left-click an item to open its recipe; right-click it to create a guild order or, with Auctionator, put the item or its
reagents on your buy list.

If you like, you can let your guild see how many of these quest items you hold: tick "Share how many quest line items
I hold" in the options. It is off unless you turn it on.

Members on older versions keep syncing everything else, so you can update whenever it suits you. This feature is in
beta: please report anything that looks wrong through the Feedback tab.

# ProfessionShare 2.11.0

The ProfessionShare window has a cleaner look. Its tabs and the Options button are now icon flaps on the right edge
of the window, like the spellbook tabs, each with a tooltip; the Orders flap shows how many orders you have not seen
yet. The minimap button shows a hammer.

A new book flap below the Options gear opens the change log: every version of ProfessionShare, newest first, in a few
short lines.

On the Recipes tab the search box comes first and is wider. The profession menu lets you tick several professions at
once; with none ticked you see them all. Your own profession buttons and the sync light moved below the recipe table,
which leaves the filter row its full width. In the recipe details, Request is now a crate icon next to the buy
icons, and its tooltip says why when it is greyed out.

Nothing changes in what is shared, so you can update whenever it suits you.

# ProfessionShare 2.10.0

Shift-click now works everywhere in ProfessionShare like it does in the game's own windows: Shift-click a recipe, an
item or a player name to link it in your open chat box. With no chat box open but the Auction House search shown, the
name goes into the search box instead. Ctrl-click something you can wear, or a recipe that makes it, to preview it in
the Dressing Room. Normal clicks do the same as before.

With Auctionator installed, the recipe details on the Recipes tab have two new icons next to Request: one puts the
crafted item on your Auctionator buy list, the other the reagents to craft it, for the quantity you entered. They go
on the same buy list as the orders you add, which Auctionator searches the next time you visit the auction house.

Nothing changes in what is shared, so you can update whenever it suits you.

# ProfessionShare 2.9.0

The Recipes tab has a new Players menu next to Category. Tick one or more guild members to see only the recipes they
know; the crafters shown for each recipe are then just those members. It works together with the profession choice,
Category, the search box, "Mine only" and "Not learned". Untick everyone, or pick "Show all", to see the whole guild
again.

To make room, the number of recipes found now sits in the Name column header, and the profession menu shows just the
profession name. Nothing changes in what is shared, so you can update whenever it suits you.

# ProfessionShare 2.8.1

The lockbox list starts fresh. Lockbox jobs from earlier versions could show outdated states after the updates, so
every job created before this version is cleared, and players who have not updated yet can no longer bring them back.
New lockbox mails are tracked as usual.

Lockboxes still sitting in a mailbox or a bag are not touched: if you hold boxes from an old job, send them back by
hand. Rogues and the players who send them lockboxes should update; everyone else can update when convenient.

# ProfessionShare 2.8.0

Lockboxes are now switched off by default. At the mailbox you only see your order mails, as before, without the
Lockboxes view. Lockbox mails sent to you stay in your inbox, and no counts or send-back offers show up.

Anyone who wants to keep sending lockboxes to a rogue, or unlocking them as a rogue, turns them back on in Options >
Lockbox mail. Every lockbox setting is grouped there and starts off: show the lockboxes at the mailbox, take lockbox
mails out automatically, show the count on the tabs, and what happens to boxes that were not unlocked in time. If you
used lockboxes before, switch on again the settings you want; ones you had set yourself keep your choice.

Nothing else changes. Updating is optional, and players on 2.7 keep working with you.

# ProfessionShare 2.7.1

Opening the Misc Items tab could freeze the game for a long time, above all the Found recipes list in a guild that
has found many recipes, and worst with Questie or other addons that load a lot of items. The list no longer rebuilds
itself for every item the game loads: it now redraws at most once per second, and only when an item it was still
missing arrives.

Nothing else changes; updating is recommended for everyone, but players on 2.7.0 keep working with you.

# ProfessionShare 2.7.0

Lockboxes got simpler for rogues. A rogue no longer opens your boxes and sends the loot back: they unlock them and mail
the boxes back to you, and you open them yourself, so everything inside stays yours from the start.

Rogues find their side under Lockboxes > Unlocking. Every mail of boxes sent to you is listed with its boxes (grey
ones are still locked), and each mail has its own button: Unlock picks the lock of the next box (one click per box),
then Create mail puts the unlocked boxes into a mail back to their owner, then Send. At the mailbox the mail back is
usually filled for you as soon as the last box is unlocked. Boxes you unlock by hand count too.

When you send lockboxes, the rogue is now picked from a list instead of clicking through names one by one.

Updating is recommended for rogues and everyone who sends them lockboxes. Players still on 2.6.0 keep working with
you; they just see the rogue's progress as "Opening".

# ProfessionShare 2.6.0

Lockboxes can now go to a guild rogue straight from the mailbox. The panel next to the mailbox has two new tabs on its
right edge: your order mails, and Lockboxes. Under Lockboxes > Sending you see the lockboxes in your bags, click the
ones to send, pick a rogue (the addon shows which rogues can open them), and send the mail.

Rogues find their side under Lockboxes > Opening: the boxes are taken out of the mail for you, one button picks the
lock and opens each box, and everything a box held, including gold, is written down for both of you. When all boxes
are open, a return mail with the loot is ready to send. Boxes you cannot open go back with one click. A small red
number on the tabs tells a rogue how many jobs are waiting; it can be switched off in the options, where you also
decide what happens to boxes that stay unopened for too long. Type /ps boxes to see your lockbox jobs anywhere.

Both of you need this version for lockbox jobs. Everything else keeps syncing with players on 2.5.x.

# ProfessionShare 2.5.4

Guild data is kept more reliably between different addon versions. Until now, if a guild member's data held a single
value your version did not know (for example from a newer version of the addon), or more entries than your version
expected, all of that member's data was thrown away. Now only the unknown part is left out and you keep the rest.
Orders work the same way: an order closed in a way your version does not know counts as done.

Nothing changes in what you send, and this version syncs with everyone on 2.5.x. Updating is recommended, so that
future versions can add new things without you losing data.

# ProfessionShare 2.5.3

The guild sync is more reliable during combat and in dungeons: when the game blocks an update notice, it is sent again
shortly after instead of being lost, so guild members see your new recipes and changes sooner. Updating is recommended.

# ProfessionShare 2.5.2

Fixes a Lua error ("a secret string value") that could pop up in combat or in a dungeon when the game printed a system
message in chat. The addon no longer looks at system chat messages at all. Updating is recommended.

# ProfessionShare 2.5.1

Updating the addon no longer forgets your guild's data. Until now, every new version threw away the recipes, recipe
items, keys, reputation and cooldowns other members had shared with you, and each member only came back once they
were online again. From this version on, that data stays when you update. Your own recipes and orders were always kept.

Data that earlier updates already removed comes back as those members log in. Everyone should update.

# ProfessionShare 2.5.0

With Auctionator installed, the Recipes table can now show what crafting costs and what it earns. Four new columns
show, for one craft: Craft cost (the materials at their auction house price, or the vendor price when there is none),
Best cost (each material either bought or crafted from its own materials, whichever is cheaper, as deep as your
guild's recipes go), and Flip and Best flip (the crafted item's auction house price minus each cost, green for a
profit, red for a loss). Click a column title to sort, for example by Best flip to find the most profitable crafts.

What you already have in your bags and bank is not counted: the columns show market prices only. The auction house
cut is not subtracted, and recipes that make several items at once show too little profit.

You can switch all of this off in the settings (/ps options, Recipe list, "Craft prices in the Recipes table"); the
columns then disappear and nothing is calculated. Each column can also be hidden on its own.

Updating is optional; this version works with all others.

# ProfessionShare 2.4.0

Sharing is now your choice. The first time you open the ProfessionShare window, it asks whether you want to share your
data with your guild mates or only read theirs. Until you answer, nothing of yours is sent.

"Share my data" works as before: your professions, recipes, keys, reputation, cooldowns and found recipe places reach
your guild. Before you share, the addon reminds you that data your guild mates have received stays with them and
cannot be deleted later; turning sharing off only stops new data.

"Only read" shows everything your guild shares, but sends nothing of yours. In this mode you cannot place, claim or
chat on orders, send order mails or call dibs.

The settings (/ps options) have a new "Privacy" section. Switch sharing on or off there, and while sharing, choose
what to keep to yourself: reputation, dungeon keys and raid attunements, craft cooldowns, where you found recipes,
recipe drops, and the diagnostics sent to the addon developer.

If you used ProfessionShare before, you will be asked once too: until you answer, your guild mates stop getting
updates from you. Updating is recommended for everyone; older versions keep working with this one.

# ProfessionShare 2.3.0

Misc Items has two new lists.

"Professions" shows every guild member's professions with their skill, the skill cap and how many recipes they know.
Click any column header to sort, for example by profession and then by skill to see who is furthest along. Use the
"Players" and "Professions" menus to pick any number of members or professions; with nothing picked, everything is
shown. The level of each character can be switched on in the "Columns" menu.

"Trainers" lists every profession trainer someone in your guild has visited: which profession they teach, where they
stand, how many recipes they teach and for which skill, and who found them first. Pick professions in the menu to
narrow the list, select a trainer to see the recipes they teach, or hover a row for the list with the skill each
recipe needs. A trainer is added as soon as a guild member opens their training window.

Nothing changes in what is shared with your guild, so you can update whenever you like.

# ProfessionShare 2.2.0

Select any recipe in the Recipes tab to see where it can be learned: the trainers and vendors that teach or sell it,
with their location and required skill, the recipe item, and now also where the recipe item drops. This used to show
only for recipes nobody in your guild knows. If there are more sources than fit, hover the list to see all of them.

ProfessionShare now also notices recipe items you loot: from a creature, from a chest or other object, or while
fishing. The first time anyone in your guild loots a recipe item from a new place, the place is shared with the guild,
and the drop shows up in the recipe and in Misc Items, "Found recipes".

You do not need to update at the same time as your guild: members on 2.1 keep seeing everything else that was found,
just not the drops.

# ProfessionShare 2.1.0

New in the Recipes tab: the "Show" menu next to the search box holds "Mine only" and a new "Not learned" option. With
"Not learned" on, the list also shows recipes that exist on Forever but that nobody in your guild has learned yet,
greyed out. Select one to see where it can be learned: a trainer or vendor with its location and required skill, or the
recipe item. With "Mine only" on as well, you see the recipes of your own professions that you have not learned yet.

ProfessionShare now notices by itself which recipes trainers teach, which recipes vendors sell, which recipe items are
in your bags and which recipes you learn. Only what nobody in your guild has found yet is shared, so the list grows as
everyone plays. In Misc Items, "Found recipes" lists everything found so far, by whom and where.

The first time you log in, the addon reads the game's recipe list once in the background; this takes about half a
minute and pauses in combat.

You do not need to update at the same time as your guild: members on 2.0 keep syncing with you as before (they get a
short notice that a newer version exists), they just do not see the found recipes until they update.

# ProfessionShare 2.0.0

Everyone in your guild needs to update to 2.0 at the same time. Members on an older version no longer see your
recipes, orders and items, and you no longer see theirs, until they update. Both of you get a short notice in the chat
when this happens.

Why: ProfessionShare now sends everything over the guild channel and no longer whispers in the background. Those hidden
whispers were behind most sync problems, such as members whose data never arrived or "No player named ... is
currently playing" in the chat. The addon also sends far fewer messages, especially when someone logs in.

New: a small round light next to the window title shows how the sync is doing. Green means everything is up to date,
yellow means data is still on its way, red means something is stuck, grey means you are not in a guild. Hover it to
see what is still left; click it to open the network log. You can hide it in the options under "Sync".

New in the Recipes tab: a reagent that can itself be crafted has a + next to it. Click it to see what it is made from,
as deep as your guild's recipes go, so you can decide whether to buy it or make it. With Auctionator installed, every
reagent shows what the part you are missing costs, and small icons under the list show what your choice costs, what
the reagents are worth, what the crafted item is worth and the difference. Hover an icon to see what it means. The
recipe list also has two new columns: the crafted item's auction price and its vendor price.

Recipe names and reagents of recipes that only offline members know may show as numbers until one of them logs in.

# ProfessionShare 1.10.1

When a guild member logged out right after logging in, for example a bank character that only picks up its mail,
your chat could show "No player named ... is currently playing", sometimes several times. That came from the
addon's hidden sync messages, not from anything you did. The line is no longer shown for them. A whisper you type
yourself still shows the message as before.

You do not need the same version as your guild.

# ProfessionShare 1.10.0

The mail window at the mailbox is tidier. "Create mail" no longer opens a second window: the mail opens right inside
the mailbox panel, and "Back" returns to the list. The list of mails keeps a fixed size and scrolls, so every mail can
be reached there. The checkboxes at the top are now one "Show" menu.

Inside the mail, the reagents and the crafted item scroll in their own area, and "Items to send" always stays visible
below. Counts read like "4/16": green when you have all of it, yellow when you have some, grey when you have none.

Missing a reagent but have what it is made from? Click the "+" in front of it to see its own reagents one step down,
for example Mageweave Cloth under a Bolt of Mageweave, or Iron Bar and Coal under a Steel Bar. Click "+" again on
those to go further, "-" folds them away. The new lines only ask for what you are missing, and the ones in your bags
go straight into the mail. This works for every recipe someone in your guild has shared. One item per craft is
assumed, so recipes that make several at once may ask for too much.

If you use Auctionator, every line now shows what that stack is worth at the auction house, and the bottom of the
mail shows the value of everything in it. Without Auctionator nothing changes.

Only your own mailbox window changes; you do not need the same version as your guild.

# ProfessionShare 1.9.0

The mailbox does the planning now. When you open a mailbox, a panel next to it lists every mail your orders need:
the reagents for your requests a crafter has claimed, and the crafted item for orders you claimed. You no longer add
mails by hand from the Orders tab; those mail buttons are gone. Checkboxes at the top choose what is listed (your
requests, your claims, orders you can craft, all orders, mails already sent), and the panel can be collapsed. In the
options you can let it start collapsed.

Click "Create mail" on a row and a small window opens with three parts: the order's reagents, its crafted item, and
"Items to send". What the mail is for is already in "Items to send", as much as your bags hold. Click a line to move
it in or out, or shift-click any item in your bags to add it. Then click "Create Mail" and "Send". With nothing chosen
the button reads "Create Empty Mail": it only fills in the name and the subject, and you add items yourself. If you
type gold or cash on delivery into the mail, send it with the mailbox's own Send button.

Sent mails stay in the list, greyed, until the order is finished, so you can see what is still open. A mail you only
sent part of keeps the rest. "Finished" (check mark) closes a mail you do not need to send any more, the cross hides
it. Crafters have a new "Mats complete" button in the order window: it tells the requester that all reagents have
arrived, and their reagent mail closes.

Also in this version: notifications now always lead somewhere you can act. Recipe drops you can learn wait under a
"Recipe drops" button at the top of the window, orders with unread chat always show on the Orders tab, and the order
window has buttons to claim, withdraw, finish, cancel or whisper.

Nothing changes for guild members on older versions: orders keep syncing as before.

# ProfessionShare 1.8.0

Orders now also notice when a mail is picked up. Mails sent through the addon's mailbox list carry a short code at
the end of the subject (for example [#k3f9ab]). When the requester takes the crafted item out of such a mail, the
order is marked done by itself, so nobody has to remember to click Done. When a crafter takes out the reagents, the
order's History tab notes it. The person who sent the mail gets a notification that it was picked up.

It works however you empty the mail: taking items one by one, "Open All", or another mail addon. Returned or expired
mails are not counted.

Both sides need this version for the pickup to be noticed; guild members on older versions keep seeing and syncing
orders as before.

# ProfessionShare 1.7.0

Orders now know when they were mailed. When you send a crafted item or the reagents through the addon's mailbox list,
the order notes it by itself: its History tab shows every mail with the items and amounts, and once the crafted item is
on its way the order shows the new status "Mailed" with a small letter icon. The requester still marks the order done
after picking up the mail. The person who receives the mail gets an order notification, like for other news on their
orders.

Pressing "Done" on a queued mail in the mailbox list counts too and is shown as "marked by hand". Mailed something
outside the addon, or handed it over in a trade? Open the order and use "Mark item as mailed / handed over" (crafter)
or "Mark reagents as mailed / handed over" (requester). The Orders tab filter has a new "Mailed" entry.

Guild members on older versions keep seeing and syncing orders as before; they just don't see the mail entries or the
"Mailed" status until they update.

# ProfessionShare 1.6.0

Every order now has its own window. Click the speech-bubble icon on an order: the Overview shows everything about it
at a glance (who asked for it and when, who is crafting it, the note, the reagents for the whole order with how many
you have, the tools the recipe needs, and who in the guild knows the recipe). The History tab lists every step of the
order with date and time: placed, claimed, withdrawn, done or cancelled.

New: talk about an order right where it is. The Chat tab of the order window lets everyone in the guild who uses the
addon read and write about that order. When someone writes on an order you placed or are crafting, you are told like
for other order news (the number on the minimap button and on the order's icon, the sound and a chat line); opening
the chat marks it read.

Settings: "Tell me about" is now a dropdown with every choice, and there is a new one, "Orders I have the profession
level for": you also hear about orders for recipes you do not know yet when your profession is high enough to learn
them.

Guild members on an older version keep seeing and syncing orders as before; they just do not see the chat. Update to
chat with them.

# ProfessionShare 1.5.0

The Orders tab is easier to use. One filter menu at the top replaces the "Show" and "Show finished" buttons, and you
can right-click any order to claim it, withdraw, mark it done, cancel it or whisper. Each order also has small icons
for the same actions. The Craft button now sits at the top and works on the order you selected.

New: send orders by mail. On an order, click the bag icon to mail the reagents to the crafter who took it, or the
letter icon to mail the finished item to the person who ordered it. The mails wait in the new Mail tab. When you open a
mailbox, a list appears next to it: click Fill and the mail is prepared for you (recipient, subject and the exact
amounts from your bags). You only press Send. Items you do not have yet stay in the list for later.

If you use Auctionator: the coin icon on an order puts its reagents on a shopping list. Collect as many orders as you
like; the next time you open the auction house, Auctionator searches for all of them at once. You can choose to buy
only what is missing from your bags and bank. Auctionator is optional; without it nothing changes.

No need for everyone to update at the same time: members on 1.4.x and 1.5.0 work together.

# ProfessionShare 1.4.3

**English:** The profession buttons at the top right now open the right window with one click. The Skinning button
opened nothing before, so your Skinning recipes were never shared; click it once after the update. All buttons used to
fire twice per click, which sometimes closed the window right away; that is fixed too. The addon now also tells the
developer which spell opens each profession window, so the buttons for the remaining professions can be made just as
reliable. No need for everyone to update at the same time: members on 1.4.x work together as before.

**Deutsch:** Die Berufsknöpfe oben rechts öffnen jetzt mit einem Klick das richtige Fenster. Der Kürschnerei-Knopf hat
vorher nichts geöffnet, deshalb wurden deine Kürschnerei-Rezepte nie geteilt; klicke ihn nach dem Update einmal an.
Alle Knöpfe haben bisher pro Klick zweimal ausgelöst und das Fenster dadurch manchmal sofort wieder geschlossen; auch
das ist behoben. Das Addon meldet dem Entwickler jetzt außerdem, welcher Zauber welches Berufsfenster öffnet, damit die
Knöpfe der übrigen Berufe genauso zuverlässig werden. Nicht alle müssen gleichzeitig updaten: Mitglieder mit 1.4.x
arbeiten wie gewohnt zusammen.

# ProfessionShare 1.4.2

**English:** Misc Items -> Keys now lists every main dungeon key, also the ones nobody in the guild holds yet (greyed
out, 0 holders), so you can see at a glance which keys are missing. The Dalaran sewer key is now listed for Dalaran.
No need for everyone to update at the same time: members on 1.4.x work together as before.

**Deutsch:** Sonstiges -> Schlüssel zeigt jetzt alle wichtigen Dungeonschlüssel, auch die, die noch niemand in der
Gilde hat (ausgegraut, 0 Besitzer). So siehst du sofort, welche Schlüssel noch fehlen. Der Kanalisationsschlüssel von
Dalaran wird jetzt für Dalaran angezeigt. Nicht alle müssen gleichzeitig updaten: Mitglieder mit 1.4.x arbeiten wie
gewohnt zusammen.

# ProfessionShare 1.4.1

**English:** New button in the settings (Interface -> AddOns -> ProfessionShare -> Recipe drops): **Announce the
recipes in my bags now** (or type `/ps drops scan`). Every tradeable recipe in your bags is announced to the guild as if
it had just dropped: members who can learn one are told, and hovering the recipe shows you who answered. Handy for
recipes you looted before updating. Members on 1.4.0 work with you as before.

**Deutsch:** Neuer Knopf in den Einstellungen (Interface -> AddOns -> ProfessionShare -> Rezeptfunde): **Rezepte in
meinen Taschen jetzt melden** (oder `/ps drops scan`). Jedes handelbare Rezept in deinen Taschen wird der Gilde gemeldet,
als wäre es gerade gefallen: Mitglieder, die eins lernen können, werden benachrichtigt, und wenn du über das Rezept
fährst, siehst du, wer geantwortet hat. Praktisch für Rezepte, die du vor dem Update gefunden hast. Mitglieder mit 1.4.0
arbeiten wie gewohnt mit dir zusammen.

# ProfessionShare 1.4.0

**English:** The Misc Items tab has two new lists. **Cooldowns** shows the crafts with a cooldown (Transmute, Mooncloth,
Salt Shaker) as a grid of icons: each one shows how long until somebody in the guild can craft it again and glows when
someone online is ready. Hover an icon to see every crafter and their time left; click it to whisper the best crafter
with the craft's link already in the chat box, or right-click to choose a crafter. **Reputation** lists the guild's
standing with the factions that matter (Argent Dawn, Timbermaw, Hydraxian Waterlords, cities and more), with a faction
filter, search, and a hint what each standing unlocks. New **recipe drop alerts**: when a tradeable recipe drops into
your bags, guild members who can learn it get a chat line or the minimap icon, and the recipe's tooltip shows you who
answered. All settings are now grouped on one page (Interface -> AddOns -> ProfessionShare, or `/ps options`), with a
switch for the minimap button. Members on older versions keep working with you, but only members on this version share
cooldowns, reputation and recipe drops.

**Deutsch:** Der Reiter Sonstiges hat zwei neue Listen. **Abklingzeiten** zeigt die Rezepte mit Abklingzeit
(Transmutieren, Mondstoff, Salzstreuer) als Symbolraster: Jedes Symbol zeigt, wie lange es dauert, bis jemand in der
Gilde es wieder herstellen kann, und leuchtet, wenn jemand online bereit ist. Fahre über ein Symbol, um alle Hersteller
mit ihrer Restzeit zu sehen; ein Klick flüstert den besten Hersteller mit dem Link des Rezepts im Chatfeld an, ein
Rechtsklick lässt dich einen Hersteller wählen. **Ruf** zeigt den Ruf der Gilde bei den wichtigen Fraktionen
(Argentumdämmerung, Holzschlundfeste, Hydraxianer, Hauptstädte und mehr), mit Fraktionsfilter, Suche und einem Hinweis,
was jede Rufstufe freischaltet. Neu sind **Rezept-Fundmeldungen**: Fällt ein handelbares Rezept in deine Taschen,
bekommen Gildenmitglieder, die es lernen können, eine Chatzeile oder das Minimap-Symbol, und der Tooltip des Rezepts
zeigt dir, wer geantwortet hat. Alle Einstellungen stehen jetzt gebündelt auf einer Seite (Interface -> AddOns ->
ProfessionShare oder `/ps options`), mit einem Schalter für den Minimap-Knopf. Mitglieder mit älteren Versionen arbeiten
weiter mit dir zusammen, aber nur Mitglieder mit dieser Version teilen Abklingzeiten, Ruf und Rezeptfunde.

# ProfessionShare 1.3.0

**English:** New **Feedback** tab: send feedback, a feature request or a bug report straight to the addon developer.
Pick the type and a short template helps you write it; bug reports can attach some technical details (addon version,
sync state, recent log lines) so the problem is easier to find. Under the text box you see your messages and how many
have already reached the developer. The tab only appears in the developer's guild. The Debug tab is now hidden; type
`/ps debug` to show it. Members on older versions keep working with you, but need this version to send feedback.

**Deutsch:** Neuer Reiter **Feedback**: Schicke Feedback, einen Funktionswunsch oder eine Fehlermeldung direkt an den
Addon-Entwickler. Wähle die Art, eine kurze Vorlage hilft beim Schreiben; Fehlermeldungen können technische Details
anhängen (Addon-Version, Sync-Zustand, letzte Protokollzeilen), damit sich das Problem leichter finden lässt. Unter dem
Textfeld siehst du deine Nachrichten und wie viele schon beim Entwickler angekommen sind. Der Reiter erscheint nur in
der Gilde des Entwicklers. Der Debug-Reiter ist jetzt ausgeblendet; mit `/ps debug` wird er angezeigt. Mitglieder mit
älteren Versionen arbeiten weiter mit dir zusammen, brauchen zum Senden von Feedback aber diese Version.

# ProfessionShare 1.2.2

**English:** ProfessionShare is now also listed in the addon menu at the minimap (the button that lists your addons), where your
game has one. So you can still open it when Leatrix Plus or another minimap button collector hides or gathers the
minimap buttons. Members on older versions keep working with you.

**Deutsch:** ProfessionShare steht jetzt auch im Addon-Menü an der Minimap (der Knopf, der deine Addons auflistet), sofern dein
Spiel eins hat. So kannst du es weiterhin öffnen, wenn Leatrix Plus oder ein anderer Minimap-Knopf-Sammler die
Minimap-Knöpfe ausblendet oder einsammelt. Mitglieder mit älteren Versionen arbeiten weiter mit dir zusammen.

# ProfessionShare 1.2.1

**English:** Fixes the chat message "No player named ... is currently playing" that could appear while the addon was
syncing, for example after a guild member logged out while you were crafting. The addon now sends fewer and fresher
updates while you level a profession and no longer sends anything to members who have gone offline. Please update;
members on older versions keep working with you.

**Deutsch:** Behebt die Chatmeldung "Momentan ist kein Spieler mit dem Namen ... online", die beim Abgleich erscheinen
konnte, zum Beispiel wenn sich ein Gildenmitglied ausloggte, während du handwerkst. Das Addon schickt beim Skillen
eines Berufs jetzt weniger und aktuellere Nachrichten und nichts mehr an Mitglieder, die offline gegangen sind. Bitte
aktualisieren; Mitglieder mit älteren Versionen arbeiten weiter mit dir zusammen.

# ProfessionShare 1.2.0

**English:** The "Available" tab is now called **Misc Items** and has a dropdown with three lists. **Recipe items**
works as before. **Keys** shows which guild members carry which dungeon key (Scarlet Key, Key to the City, Skeleton
Key, Shadowforge Key, Seal of Ascension and more), so you know whom to bring to open a door. **Attunements** shows who
can enter Molten Core, Onyxia, Blackwing Lair, Naxxramas and Upper Blackrock Spire. Every list is a sortable table:
click a column title to sort and pick the columns you want in the "Columns" menu. Keys and attunements are found
automatically. Members on older versions keep working with you, but only members on 1.2.0 appear in the Keys and
Attunements lists.

**Deutsch:** Der Reiter "Verfügbar" heißt jetzt **Sonstiges** und hat eine Auswahl mit drei Listen.
**Rezept-Gegenstände** funktioniert wie bisher. **Schlüssel** zeigt, welche Gildenmitglieder welchen Dungeonschlüssel
dabeihaben (etwa für das Scharlachrote Kloster, Stratholme, Scholomance, die Schwarzfelstiefen und Düsterbruch),
damit ihr wisst, wen ihr zum Öffnen einer Tür mitnehmt. **Zugänge** zeigt, wer den Geschmolzenen
Kern, Onyxias Hort, den Pechschwingenhort, Naxxramas und die Obere Schwarzfelsspitze betreten darf. Jede Liste ist eine
sortierbare Tabelle: Klick auf einen Spaltentitel sortiert, im Menü "Spalten" wählst du die Spalten aus. Schlüssel und
Zugänge werden automatisch erkannt. Mitglieder mit älteren Versionen arbeiten weiter mit dir zusammen, in den Listen
Schlüssel und Zugänge erscheinen aber nur Mitglieder mit 1.2.0.

# ProfessionShare 1.1.0

**English:** The minimap button is now a standard addon button, so minimap button collectors such as Leatrix Plus
("Combine addon buttons") and data bars such as Titan Panel now list ProfessionShare. Drag it with the left mouse
button. It starts at a new default spot once, so move it back where you like it. Members on older versions keep
working with you.

**Deutsch:** Der Minimap-Knopf ist jetzt ein Standard-Addon-Knopf, daher führen Minimap-Knopf-Sammler wie Leatrix Plus
("Addon-Knöpfe zusammenfassen") und Datenleisten wie Titan Panel ProfessionShare jetzt auf. Verschieben mit der linken
Maustaste. Er startet einmalig an einer neuen Standardposition; zieh ihn einfach wieder an deinen Wunschplatz.
Mitglieder mit älteren Versionen arbeiten weiter mit dir zusammen.

# ProfessionShare 1.0.2

**English:** Maintenance release: a diagnostic for the addon's maintainer that shows which version each guild member
runs, so sync problems can be found faster. Nothing changes for you; updating keeps everyone on the same version.

**Deutsch:** Wartungsversion: eine Diagnose für den Entwickler des Addons, die zeigt, welche Version jedes
Gildenmitglied nutzt, damit Probleme beim Abgleich schneller gefunden werden. Für dich ändert sich nichts; mit dem
Update bleiben alle auf demselben Stand.

# ProfessionShare 1.0.1

**English:** Fixes: guild members whose game still shows realm names can now see your recipes and recipe items again.
The minimap button now sits on the ring outside the minimap, like other addons' buttons. In a narrow window the recipe
table no longer runs under the recipe details: it scrolls sideways instead (slider below the table, or Shift + mouse
wheel). Members on 1.0.0 keep syncing with you; everyone should update so the realm fix works both ways.

**Deutsch:** Fehlerbehebungen: Gildenmitglieder, deren Spiel noch Realmnamen anzeigt, sehen deine Rezepte und
Rezeptgegenstände wieder. Der Minimap-Knopf sitzt jetzt auf dem Ring außerhalb der Minimap, wie die Knöpfe anderer
Addons. In einem schmalen Fenster läuft die Rezepttabelle nicht mehr unter die Rezeptdetails, sondern lässt sich
seitlich scrollen (Schieberegler unter der Tabelle oder Umschalt + Mausrad). Mitglieder mit 1.0.0 tauschen weiter Daten
mit dir aus; alle sollten aktualisieren, damit die Realm-Korrektur in beide Richtungen wirkt.

# ProfessionShare 1.0.0

**English:** TalentShare is now called **ProfessionShare**. Please remove the old TalentShare addon. The command is now
`/ps`. ProfessionShare starts with empty data: open each of your professions once so it reads your recipes again; your
guild members' professions come back on their own once they have updated too. Old and new versions do not see each other.

**Deutsch:** TalentShare heißt jetzt **ProfessionShare**. Bitte entferne das alte TalentShare-Addon. Der Befehl lautet
jetzt `/ps`. ProfessionShare startet ohne Daten: Öffne jeden deiner Berufe einmal, damit deine Rezepte neu eingelesen
werden; die Berufe deiner Gildenmitglieder kommen von selbst zurück, sobald sie ebenfalls aktualisiert haben. Alte und
neue Versionen sehen sich gegenseitig nicht.

# TalentShare 0.7.3

**English:** Fix: most enchantments showed their tools and reagents instead of their effect. They now show the real
effect (for example "permanently enchant a cloak to increase Agility by 3"); it appears a moment after the list opens.

**Deutsch:** Fehlerbehebung: Die meisten Verzauberungen zeigten ihre Werkzeuge und Reagenzien statt ihrer Wirkung. Jetzt
erscheint die echte Wirkung (zum Beispiel „Einen Umhang dauerhaft so verzaubern, dass er die Beweglichkeit um 3 erhöht.“),
einen Moment nachdem die Liste geöffnet wurde.

# TalentShare 0.7.2

**English:** Enchantments now show what they do. Hover the icon of an enchant in the Recipes tab, or select it, to see its
effect (for example "+1 Agility"); the search also finds enchants by their effect.

**Deutsch:** Verzauberungen zeigen jetzt, was sie bewirken. Fahre im Reiter „Rezepte“ über das Symbol einer
Verzauberung oder wähle sie aus, um ihre Wirkung zu sehen (zum Beispiel „+1 Beweglichkeit“); auch die Suche findet
Verzauberungen über ihre Wirkung.

# TalentShare 0.7.1

**English:** Fix: the TalentShare window can now be opened, closed and used during combat (before, `/ts`, the minimap
button and Escape did nothing in a fight). The profession icons and the Craft button are hidden while you are in combat
and come back right after it.

**Deutsch:** Fehlerbehebung: Das TalentShare-Fenster lässt sich jetzt auch im Kampf öffnen, schließen und benutzen
(vorher passierte bei `/ts`, dem Minimap-Knopf und Escape im Kampf nichts). Die Berufssymbole und der Knopf „Herstellen“
sind im Kampf ausgeblendet und erscheinen direkt danach wieder.

# TalentShare 0.7.0

## English

**New: the recipe list is a table, and the window can be resized.**

- **Recipe table.** The Recipes tab now shows columns with titles: Item level, Required level, Profession, Skill and
  Category. Recipe names appear in the colour of the item they make (green, blue, purple, ...).
- **Sorting.** The list starts with the highest item level on top. Click any column title to sort by it; click it
  again to reverse the order.
- **Choose your columns.** `/ts options` (or the Options button) has a new "Recipe list" section: switch each column on
  or off and pick the sort order.
- **Resizable window.** Drag the grip at the bottom right corner to make the window bigger. All lists grow with it,
  and the size is remembered.
- **Games moved out.** The coin flip and the slot machine are now their own addon, **GuildGames** (`/gg`). Install it
  if you want to keep playing; TalentShare no longer has a Games tab. Old game results are not carried over.

**After updating:** restart the game. Members still on 0.6.0 keep sharing recipes, orders and items with you as before.
Don't go back to 0.6.0 afterwards: it can no longer save changes to the updated data.

## Deutsch

**Neu: die Rezeptliste ist eine Tabelle, und das Fenster lässt sich in der Größe ändern.**

- **Rezepttabelle.** Der Reiter „Rezepte“ zeigt jetzt Spalten mit Überschriften: Gegenstandsstufe, Benötigte Stufe,
  Beruf, Fertigkeit und Kategorie. Rezeptnamen erscheinen in der Farbe des hergestellten Gegenstands (grün, blau,
  lila, ...).
- **Sortieren.** Die Liste beginnt mit der höchsten Gegenstandsstufe. Klicke auf eine Spaltenüberschrift, um danach zu
  sortieren; ein zweiter Klick dreht die Reihenfolge um.
- **Spalten auswählen.** In `/ts options` (oder über den Knopf „Optionen“) gibt es den neuen Abschnitt „Rezeptliste“:
  jede Spalte ein- oder ausschalten und die Sortierung wählen.
- **Fenstergröße.** Zieh am Griff in der rechten unteren Ecke, um das Fenster zu vergrößern. Alle Listen wachsen mit,
  und die Größe bleibt gespeichert.
- **Spiele ausgelagert.** Münzwurf und Spielautomat sind jetzt ein eigenes Addon, **GuildGames** (`/gg`). Installiere
  es, wenn du weiterspielen möchtest; TalentShare hat keinen Reiter „Spiele“ mehr. Alte Spielergebnisse werden nicht
  übernommen.

**Nach dem Update:** Spiel neu starten. Mitglieder mit 0.6.0 tauschen Rezepte, Bestellungen und Gegenstände weiter mit
dir aus wie bisher. Danach nicht mehr auf 0.6.0 zurückgehen: diese Version kann die aktualisierten Daten nicht mehr
speichern.
