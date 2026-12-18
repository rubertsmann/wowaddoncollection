local addonName, addon = ...

-- The Quests tab: one row per quest line, and the rows of one line's popup (a quest header per quest, in the line's
-- order, with its places and needed items under it while it is open). Pure: every answer of the game client (names,
-- quest state, my item counts) comes in through `lookups`, so this runs in the offline tests.

---@class QuestLineLookups
---@field questName fun(questID: integer): string|nil
---@field questState fun(questID: integer): "done"|"log"|"open"|nil
---@field areaName fun(areaID: integer): string|nil
---@field creatureName fun(npcID: integer): string|nil
---@field itemName fun(itemID: integer): string|nil
---@field held fun(itemID: integer): integer my count in bags and bank
---@field lootPlaces? LootPlaceLookups names for the loot places of items (maps, instances, creatures)

---@class QuestLineViewer
---@field class string|nil class token ("SHAMAN")
---@field side string|nil "A" or "H"
---@field me string|nil my canonical name (left out of the holders)

---@class QuestLineViewModule
local QuestLineView = {}
addon.QuestLineView = QuestLineView

local Text, Format = addon.Text, addon.Locale.Format

-- a line's title in the UI language, English when it has none in that language, else its key
---@param line table|nil
---@param languageCode? string
---@return string
function QuestLineView.Title(line, languageCode)
    if type(line) ~= "table" then return "" end
    local title = line.title
    if type(title) == "table" then
        local text = title[languageCode or addon.Locale.code] or title.enUS
        if type(text) == "string" and text ~= "" then return text end
    end
    return tostring(line.key)
end

---@param questID integer
---@param lookups QuestLineLookups
---@return string
function QuestLineView.QuestName(questID, lookups)
    return lookups.questName(questID) or Format(Text["Quest {id}"], { id = questID })
end

---@param itemID integer
---@param lookups QuestLineLookups
---@return string
local function itemText(itemID, lookups) return lookups.itemName(itemID) or ("item:" .. itemID) end

-- how an item is got, as a short label; kind as QuestLines.Source gives it
local SOURCE_LABELS = { c = "Crafted", v = "Vendor", d = "Drop", o = "Container", q = "Quest reward" }

---@param kind string|nil
---@return string
function QuestLineView.SourceText(kind)
    local labels = { Crafted = Text["Crafted"], Vendor = Text["Vendor"], Drop = Text["Drop"], Container = Text["Container"],
        ["Quest reward"] = Text["Quest reward"] }
    return labels[SOURCE_LABELS[kind or ""] or ""] or Text["Unknown source"]
end

---@class QuestLinePlaceText
---@field who string|nil the creature's or item's name; nil when the client does not know it (or for an object)
---@field zone string|nil
---@field coords string|nil "52.4, 27.2"
---@field text string everything in one line, never empty

-- A place (QuestLines.Place) as text: the NPC's name when the client knows it, the item it starts from, the zone, the
-- coordinates.
---@param place table|nil
---@param lookups QuestLineLookups
---@return QuestLinePlaceText|nil
function QuestLineView.PlaceText(place, lookups)
    if type(place) ~= "table" then return nil end
    local who
    if place.npc then who = lookups.creatureName(place.npc)
    elseif place.item then who = Format(Text["from the item {item}"], { item = itemText(place.item, lookups) }) end
    local zone = place.zone and (lookups.areaName(place.zone) or Format(Text["Zone {id}"], { id = place.zone })) or nil
    local coords = (place.x and place.y) and ("%.1f, %.1f"):format(place.x, place.y) or nil
    local parts = {}
    if who then parts[#parts + 1] = who end
    if zone then parts[#parts + 1] = coords and (zone .. " (" .. coords .. ")") or zone end
    local text = #parts > 0 and table.concat(parts, ", ") or Text["Unknown place"]
    return { who = who, zone = zone, coords = coords, text = text }
end

-- A place the game showed (QuestCheck's SeenPlace) as text, like PlaceText. The zone is the name this client showed;
-- an NPC without a known name shows its id.
---@param place table|nil
---@param lookups QuestLineLookups
---@return QuestLinePlaceText|nil
function QuestLineView.SeenPlaceText(place, lookups)
    if type(place) ~= "table" then return nil end
    local who
    if place.npc then who = lookups.creatureName(place.npc) or Format(Text["NPC {id}"], { id = place.npc })
    elseif place.object then who = Format(Text["Object {id}"], { id = place.object }) end
    local zone = type(place.zone) == "string" and (place.zone:gsub("|", "||")) or nil
    local coords = (place.x and place.y) and ("%.1f, %.1f"):format(place.x, place.y) or nil
    local parts = {}
    if who then parts[#parts + 1] = who end
    if zone then parts[#parts + 1] = coords and (zone .. " (" .. coords .. ")") or zone end
    local text = #parts > 0 and table.concat(parts, ", ") or Text["Unknown place"]
    return { who = who, zone = zone, coords = coords, text = text }
end

---@class QuestLinePin
---@field map integer|nil the world map (uiMap) id, when the game showed it
---@field area integer|nil the area (zone) id of the data, when no map is known
---@field x number map percent
---@field y number map percent
---@field text string the place as text (for the chat line)

-- Where the map pin of a place goes: what the game showed when `useSeen` and it has a map and a position, else the
-- data's zone and position. Nil when neither has a position (or the place is an item).
---@param dataPlace table|nil
---@param seenPlace table|nil
---@param useSeen boolean
---@param text string
---@return QuestLinePin|nil
function QuestLineView.Pin(dataPlace, seenPlace, useSeen, text)
    if useSeen and type(seenPlace) == "table" and seenPlace.map and seenPlace.x and seenPlace.y then
        return { map = seenPlace.map, x = seenPlace.x, y = seenPlace.y, text = text }
    end
    if type(dataPlace) == "table" and not dataPlace.item and dataPlace.zone and dataPlace.x and dataPlace.y then
        return { area = dataPlace.zone, x = dataPlace.x, y = dataPlace.y, text = text }
    end
    return nil
end

-- map types the zone of a quest place is looked for in, best first: zone, micro map, dungeon, orphan, continent
local MAP_TYPE_RANK = { [3] = 1, [5] = 2, [4] = 3, [6] = 4, [2] = 5 }

-- The map id among `maps` ({ mapID, name, mapType }) whose name is `name`: a zone map before other kinds, then the
-- lowest id. Nil when none has that name.
---@param name string|nil
---@param maps { mapID: integer, name: string, mapType: integer|nil }[]
---@return integer|nil
function QuestLineView.PickMap(name, maps)
    if type(name) ~= "string" or name == "" then return nil end
    local best, bestRank
    for _, map in ipairs(maps or {}) do
        if map.name == name then
            local rank = MAP_TYPE_RANK[map.mapType or 0] or 9
            if not best or rank < bestRank or (rank == bestRank and map.mapID < best) then best, bestRank = map.mapID, rank end
        end
    end
    return best
end

-- The state a quest shows for `viewer`: the game's, or the one set by hand (QuestProgress).
---@param questID integer
---@param viewer QuestLineViewer
---@param lookups QuestLineLookups
---@return QuestProgressState
function QuestLineView.QuestState(questID, viewer, lookups)
    local gameState = lookups.questState(questID)
    if not addon.QuestProgress then return { state = gameState, manual = false, game = gameState } end
    return addon.QuestProgress.Effective(questID, gameState, viewer and viewer.me)
end

---@class QuestLineListRow
---@field key string
---@field title string
---@field quests integer quests for the viewer
---@field done integer of them completed
---@field items integer different items they ask for

-- One row per line, in the dataset's order, filtered by the search words (matched against the title).
---@param viewer QuestLineViewer
---@param searchText string|nil
---@param lookups QuestLineLookups
---@return QuestLineListRow[]
function QuestLineView.LineRows(viewer, searchText, lookups)
    local QuestLines = addon.QuestLines
    local searchWords = addon.Model.SearchWords(searchText or "")
    local rows = {}
    for _, line in ipairs(QuestLines.Lines()) do
        local title = QuestLineView.Title(line)
        if addon.Model.MatchesWords(searchWords, { title }) then
            local questCount, doneCount, items = 0, 0, {}
            for _, step in ipairs(QuestLines.Steps(line.key, viewer.class, viewer.side)) do
                for _, questID in ipairs(step.quests) do
                    questCount = questCount + 1
                    if QuestLineView.QuestState(questID, viewer, lookups).state == "done" then doneCount = doneCount + 1 end
                    local record = QuestLines.Quest(questID)
                    for _, need in ipairs(record and record.need or {}) do items[need[1]] = true end
                end
            end
            rows[#rows + 1] = { key = line.key, title = title, quests = questCount, done = doneCount,
                items = addon.Utility.Count(items) }
        end
    end
    return rows
end

---@class QuestLineRow
---@field kind "quest"|"place"|"item"
---@field questID integer
---@field label? string quest: "part.step"
---@field name? string quest: its name or "Quest <id>"; item: its name or "item:<id>"
---@field state? "done"|"log"|"open"|nil quest: as the client tells it, or as set by hand
---@field gameState? "done"|"log"|"open"|nil quest: as the client tells it
---@field manual? boolean quest: the state was set by hand
---@field pin? QuestLinePin quest: the next place to go (giver before the quest is taken, else the ender); place: its own
---@field open? boolean quest: its body is shown
---@field money? integer quest: copper it asks for
---@field reward? integer[] quest: items it gives
---@field choice? integer[] quest: items to choose one of
---@field needs? integer quest: different items it asks for
---@field ready? integer quest: of them, how many I hold enough of
---@field role? "giver"|"ender" place
---@field place? QuestLinePlaceText place
---@field itemID? integer item
---@field need? integer item: how many the quest asks for
---@field have? integer item: how many I hold
---@field enough? boolean item: have >= need
---@field source? string item: the source kind ("c", "v", "d", "o", "q") or nil
---@field sourceText? string item
---@field recipes? integer[] item: recipes that make it (the client's recipe index)
---@field crafters? CrafterRow[] item: guild members who can craft it
---@field holders? QuestItemHolderRow[] item: guild members (not me) who hold it
---@field lootPin? LootPin item: where it was looted last (mine or the guild's), with a map position

---@class QuestLinePopupView
---@field key string
---@field title string
---@field rows QuestLineRow[]
---@field quests integer
---@field done integer

-- The popup's rows of one line for the viewer's class and faction. A quest is open unless it is done; `toggled[questID]`
-- (true = open, false = closed) overrides that. Nil when the line does not exist.
---@param key string
---@param viewer QuestLineViewer
---@param lookups QuestLineLookups
---@param toggled? table<integer, boolean>
---@return QuestLinePopupView|nil
function QuestLineView.Build(key, viewer, lookups, toggled)
    local QuestLines, QuestItems = addon.QuestLines, addon.QuestItems
    local line = QuestLines.Get(key)
    if not line then return nil end
    toggled = toggled or {}
    local view = { key = key, title = QuestLineView.Title(line), rows = {}, quests = 0, done = 0 }
    local rows = view.rows
    for _, step in ipairs(QuestLines.Steps(key, viewer.class, viewer.side)) do
        for _, questID in ipairs(step.quests) do
            local record = QuestLines.Quest(questID) or {}
            local progress = QuestLineView.QuestState(questID, viewer, lookups)
            local state = progress.state
            local open = toggled[questID]
            if open == nil then open = state ~= "done" end
            local header = { kind = "quest", questID = questID, label = step.part .. "." .. step.n,
                name = QuestLineView.QuestName(questID, lookups), state = state, gameState = progress.game, manual = progress.manual, open = open, money = record.money or 0,
                reward = record.reward or {}, choice = record.choice or {}, needs = 0, ready = 0, conflicts = 0 }
            local check = addon.QuestCheck and addon.QuestCheck.Seen(questID) and addon.QuestCheck.Compare(questID, lookups)
            local gaps, moved = {}, {}
            if check then
                header.conflicts = #check.conflicts
                for _, conflict in ipairs(check.conflicts) do
                    if (conflict.field == "giver" or conflict.field == "ender") and conflict.where then moved[conflict.field] = conflict end
                end
                for _, gap in ipairs(check.gaps) do gaps[gap.field] = gap end
                if gaps.reward then header.reward, header.seenReward = gaps.reward.seen, true end
                if gaps.choice then header.choice, header.seenReward = gaps.choice.seen, true end
                if gaps.money then header.money, header.seenMoney = gaps.money.seen, true end
            end
            rows[#rows + 1] = header
            view.quests = view.quests + 1
            if state == "done" then view.done = view.done + 1 end
            local body = {}
            local giver = QuestLines.Place(questID, "giver")
            -- the pin goes where the game showed the place when it was somewhere else than the data says
            local function placeRow(role, dataPlace)
                local gap = gaps[role]
                if not gap then
                    if not dataPlace then return nil end
                    local placeText = QuestLineView.PlaceText(dataPlace, lookups)
                    local conflict = moved[role]
                    return { kind = "place", questID = questID, role = role, place = placeText,
                        pin = QuestLineView.Pin(dataPlace, conflict and conflict.seen, conflict ~= nil, placeText.text) }
                end
                if not gap.data then
                    local placeText = QuestLineView.SeenPlaceText(gap.seen, lookups)
                    return { kind = "place", questID = questID, role = role, seen = true, place = placeText,
                        pin = QuestLineView.Pin(nil, gap.seen, true, placeText.text) }
                end
                local filled = {}   -- the data's place with the position the game showed
                for key, value in pairs(gap.data) do filled[key] = value end
                filled.x, filled.y = gap.seen.x, gap.seen.y
                local placeText = QuestLineView.PlaceText(filled, lookups)
                return { kind = "place", questID = questID, role = role, seen = true, place = placeText,
                    pin = QuestLineView.Pin(filled, gap.seen, true, placeText.text) }
            end
            local giverRow = placeRow("giver", giver)
            body[#body + 1] = giverRow
            local enderRow
            if record.ender or not giver or gaps.ender then
                enderRow = placeRow("ender", (record.ender or giver) and QuestLines.Place(questID, "ender") or nil)
                body[#body + 1] = enderRow
            elseif giverRow then
                enderRow = giverRow   -- the data names no ender: the quest is turned in where it starts
            end
            if state ~= "done" then
                local nextRow = (state == "log") and enderRow or giverRow
                header.pin = nextRow and nextRow.pin or nil
                header.pinRole = nextRow and nextRow.role or nil
            end
            for _, need in ipairs(record.need or {}) do
                local itemID, count = need[1], need[2]
                local have = tonumber(lookups.held(itemID)) or 0
                local source = QuestLines.Source(itemID)
                local holders = {}
                for _, holder in ipairs(QuestItems.Holders(itemID)) do
                    if holder.who ~= viewer.me then holders[#holders + 1] = holder end
                end
                header.needs = header.needs + 1
                if have >= count then header.ready = header.ready + 1 end
                body[#body + 1] = { kind = "item", questID = questID, itemID = itemID, name = itemText(itemID, lookups),
                    need = count, have = have, enough = have >= count, source = source.kind,
                    sourceText = QuestLineView.SourceText(source.kind), recipes = source.recipes, crafters = source.crafters,
                    holders = holders, lootPin = addon.ItemSources.LatestPin(itemID, lookups.lootPlaces) }
            end
            if open then
                for _, row in ipairs(body) do rows[#rows + 1] = row end
            end
        end
    end
    return view
end

------------------------------------------------------------------ popup layout (pure: the overlap test reads it)

-- Row heights and cell sizes of the popup list. Every row kind is laid out by RowCells from the list width, so no cell
-- overlaps another at any width from MINIMUM_WIDTH up.
QuestLineView.LAYOUT = {
    minimumWidth = 420, gap = 4, rowGap = 2, indent = 22,
    quest = { height = 22, toggle = 14, check = 16, state = 14, label = 30, ready = 40, map = 16, mark = 16, rewardIcon = 18,
        rewardSlots = 4, rewardGap = 2 },
    place = { height = 16, icon = 12, map = 14 },
    item = { height = 34, icon = 22, count = 56, source = 16, line = 16, map = 16 },
}

---@class QuestLineCell
---@field key string
---@field left number
---@field top number
---@field width number
---@field height number

---@param key string
---@param left number
---@param top number
---@param width number
---@param height number
---@return QuestLineCell
local function cell(key, left, top, width, height) return { key = key, left = left, top = top, width = width, height = height } end

-- The cells of a row kind at a list width (clamped to the minimum), left to right; reward cells are "reward1".."rewardN".
---@param kind "quest"|"place"|"item"
---@param width number
---@return QuestLineCell[]
function QuestLineView.RowCells(kind, width)
    local layout = QuestLineView.LAYOUT
    width = math.max(width or 0, layout.minimumWidth)
    local gap = layout.gap
    if kind == "quest" then
        local quest = layout.quest
        local middle = (quest.height - quest.toggle) / 2
        local cells = { cell("toggle", 2, middle, quest.toggle, quest.toggle) }
        local checkLeft = 2 + quest.toggle + gap
        local stateLeft = checkLeft + quest.check + gap
        cells[#cells + 1] = cell("state", stateLeft, middle, quest.state, quest.state)
        local labelLeft = stateLeft + quest.state + gap
        cells[#cells + 1] = cell("label", labelLeft, 0, quest.label, quest.height)
        local rewardsWidth = quest.rewardSlots * quest.rewardIcon + (quest.rewardSlots - 1) * quest.rewardGap
        local rewardsLeft = width - rewardsWidth
        local markLeft = rewardsLeft - gap * 2 - quest.mark
        local mapLeft = markLeft - gap - quest.map
        local readyLeft = mapLeft - gap - quest.ready
        local nameLeft = labelLeft + quest.label + gap
        cells[#cells + 1] = cell("name", nameLeft, 0, readyLeft - gap - nameLeft, quest.height)
        cells[#cells + 1] = cell("ready", readyLeft, 0, quest.ready, quest.height)
        local iconTop = (quest.height - quest.rewardIcon) / 2
        for slot = 1, quest.rewardSlots do
            cells[#cells + 1] = cell("reward" .. slot, rewardsLeft + (slot - 1) * (quest.rewardIcon + quest.rewardGap), iconTop,
                quest.rewardIcon, quest.rewardIcon)
        end
        cells[#cells + 1] = cell("mark", markLeft, (quest.height - quest.mark) / 2, quest.mark, quest.mark)
        cells[#cells + 1] = cell("check", checkLeft, (quest.height - quest.check) / 2, quest.check, quest.check)
        cells[#cells + 1] = cell("map", mapLeft, (quest.height - quest.map) / 2, quest.map, quest.map)
        return cells
    elseif kind == "place" then
        local place = layout.place
        local textLeft = layout.indent + place.icon + gap
        local mapLeft = width - place.map
        return { cell("icon", layout.indent, (place.height - place.icon) / 2, place.icon, place.icon),
            cell("text", textLeft, 0, mapLeft - gap - textLeft, place.height),
            cell("map", mapLeft, (place.height - place.map) / 2, place.map, place.map) }
    end
    local item = layout.item
    local textLeft = layout.indent + item.icon + gap
    local sourceLeft = width - item.source
    local countLeft = sourceLeft - gap - item.count
    return {
        cell("icon", layout.indent, (item.height - item.icon) / 2, item.icon, item.icon),
        cell("name", textLeft, 0, countLeft - gap - textLeft, item.line),
        cell("count", countLeft, 0, item.count, item.line),
        cell("source", sourceLeft, 0, item.source, item.source),
        cell("details", textLeft, item.height - item.line, sourceLeft - gap - textLeft, item.line),
        cell("map", width - item.map, item.height - item.map, item.map, item.map),
    }
end

-- the top of every row and the content height, rows stacked with LAYOUT.rowGap between them
---@param rows QuestLineRow[]
---@return number[] tops
---@return number height
function QuestLineView.Stack(rows)
    local layout = QuestLineView.LAYOUT
    local tops, top = {}, 0
    for index, row in ipairs(rows) do
        if index > 1 then top = top + layout.rowGap end
        tops[index] = top
        top = top + layout[row.kind].height
    end
    return tops, top
end

-- "Can craft: A, B" / "Held by: C (12), D (3)" for an item row's second line; nil parts are left out
---@param itemRow QuestLineRow
---@param maximumNames integer
---@return string
function QuestLineView.DetailsText(itemRow, maximumNames)
    local Utility = addon.Utility
    local function names(list, describe)
        local parts = {}
        for index, entry in ipairs(list) do
            if index > maximumNames then
                parts[#parts + 1] = Format(Text["+{n} more"], { n = #list - maximumNames })
                break
            end
            parts[#parts + 1] = describe(entry)
        end
        return table.concat(parts, ", ")
    end
    local pieces = {}
    if #(itemRow.crafters or {}) > 0 then
        pieces[#pieces + 1] = Format(Text["Can craft: {names}"], { names = names(itemRow.crafters, function(row) return Utility.ShortName(row.name) end) })
    end
    if #(itemRow.holders or {}) > 0 then
        pieces[#pieces + 1] = Format(Text["Held by: {names}"], { names = names(itemRow.holders,
            function(row) return ("%s (%d)"):format(Utility.ShortName(row.who), row.total) end) })
    end
    if #pieces == 0 then return Text["Nobody in the guild crafts or holds it."] end
    return table.concat(pieces, "   ")
end

QuestLineView.MAXIMUM_ORDER_QUANTITY = 99

---@class QuestLineMenuEntry
---@field key "order"|"buyItem"|"buyMats"
---@field enabled boolean

---@class QuestLineItemMenu
---@field recipeID integer|nil the recipe the actions use (the first one that makes the item)
---@field quantity integer how many are still missing (need - have), at least 1, at most an order's 99
---@field entries QuestLineMenuEntry[]

-- The right-click menu of an item row: post an order, and with Auctionator put the crafted item or its reagents on
-- the buy list, each for the missing count. Without a recipe the entries stay, greyed out.
---@param itemRow QuestLineRow
---@param withAuctionator boolean
---@return QuestLineItemMenu
function QuestLineView.ItemMenu(itemRow, withAuctionator)
    local recipeID = itemRow.recipes and itemRow.recipes[1] or nil
    local missing = (tonumber(itemRow.need) or 0) - (tonumber(itemRow.have) or 0)
    local quantity = math.min(QuestLineView.MAXIMUM_ORDER_QUANTITY, math.max(1, missing))
    local entries = { { key = "order", enabled = recipeID ~= nil } }
    if withAuctionator then
        entries[#entries + 1] = { key = "buyItem", enabled = recipeID ~= nil }
        entries[#entries + 1] = { key = "buyMats", enabled = recipeID ~= nil }
    end
    return { recipeID = recipeID, quantity = quantity, entries = entries }
end

------------------------------------------------------------------ differences to the game (the quest check panel)

---@class QuestCheckRow
---@field kind "field"|"data"|"seen"|"header"|"empty"
---@field text string
---@field extra string|nil when it was seen
---@field itemID integer|nil the item a row is about (item tooltip)
---@field items integer[]|nil the items of a reward row

---@param list integer[]|nil
---@param lookups QuestLineLookups
---@return string
local function itemListText(list, lookups)
    if type(list) ~= "table" or #list == 0 then return Text["none"] end
    local names = {}
    for _, itemID in ipairs(list) do names[#names + 1] = itemText(itemID, lookups) end
    return table.concat(names, ", ")
end

-- a place of the data or the game as text; with the npc or object id when the difference is the npc
---@param place table|nil
---@param seen boolean the place came from the game
---@param withID boolean
---@param lookups QuestLineLookups
---@return string
local function placeValueText(place, seen, withID, lookups)
    if not place then return Text["none"] end
    local placeText = seen and QuestLineView.SeenPlaceText(place, lookups) or QuestLineView.PlaceText(place, lookups)
    local text = placeText and placeText.text or Text["Unknown place"]
    if withID and (place.npc or place.object) then
        text = text .. " " .. (place.npc and Format(Text["[NPC {id}]"], { id = place.npc }) or Format(Text["[object {id}]"], { id = place.object }))
    end
    return text
end

---@param difference QuestCheckDifference
---@param lookups QuestLineLookups
---@return string label
---@return string dataText
---@return string seenText
local function differenceTexts(difference, lookups)
    local field = difference.field
    if field == "giver" or field == "ender" then
        local label = field == "giver" and Text["Starts at"] or Text["Turn in at"]
        return label, placeValueText(difference.data, false, difference.who == true, lookups),
            placeValueText(difference.seen, true, difference.who == true, lookups)
    elseif field == "need" then
        local function countText(count) return count and (count .. "x") or Text["none"] end
        return Format(Text["Needs {item}"], { item = itemText(difference.itemID, lookups) }), countText(difference.data),
            countText(difference.seen)
    elseif field == "money" then
        local function moneyText(copper) return copper and addon.Model.MoneyText(copper) or Text["none"] end
        return Text["Money it costs"], moneyText(difference.data), moneyText(difference.seen)
    end
    local label = field == "choice" and Text["Reward: one of these to choose"] or Text["Reward"]
    return label, itemListText(difference.data, lookups), itemListText(difference.seen, lookups)
end

-- The rows of the quest check panel: per difference the field, the data's value and what the game showed (with when),
-- then what the data lacks. `entry` defaults to the stored record.
---@param questID integer
---@param lookups QuestLineLookups
---@param timeAgo fun(timestamp: integer): string
---@param entry? table
---@return QuestCheckRow[]
function QuestLineView.CheckRows(questID, lookups, timeAgo, entry)
    local rows = {}
    entry = entry or addon.QuestCheck.Seen(questID)
    if not entry then
        rows[1] = { kind = "empty", text = Text["Not seen in the game yet."] }
        return rows
    end
    local result = addon.QuestCheck.Compare(questID, lookups, entry)
    local function addDifference(difference, withData)
        local label, dataText, seenText = differenceTexts(difference, lookups)
        local items = difference.field == "reward" or difference.field == "choice"
        rows[#rows + 1] = { kind = "field", text = label, itemID = difference.itemID }
        if withData then
            rows[#rows + 1] = { kind = "data", text = Format(Text["Data: {value}"], { value = dataText }), itemID = difference.itemID,
                items = items and difference.data or nil }
        end
        rows[#rows + 1] = { kind = "seen", text = Format(Text["Seen in game: {value}"], { value = seenText }),
            extra = (difference.t or 0) > 0 and timeAgo(difference.t) or nil, itemID = difference.itemID,
            items = items and difference.seen or nil }
    end
    if #result.conflicts == 0 then
        rows[#rows + 1] = { kind = "empty", text = Text["No differences to what the game showed."] }
    end
    for _, conflict in ipairs(result.conflicts) do addDifference(conflict, true) end
    if #result.gaps > 0 then
        rows[#rows + 1] = { kind = "header", text = Text["Missing in the data"] }
        for _, gap in ipairs(result.gaps) do addDifference(gap, false) end
    end
    return rows
end
