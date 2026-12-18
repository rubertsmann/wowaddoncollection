local addonName, addon = ...

-- The item info panel and the shared item menu, the pure part (UI/ItemInfoWindow.lua and UI/ItemMenu.lua draw them):
--   * the menu entries of an item row: "More info" everywhere, the recipe actions (order, buy list) where they apply;
--   * the rows of the panel from ItemSources.Merge and ItemFacts.Collect: the item's level and price, one header per
--     source group with one row per source line (or "No source known yet"), who holds it, who looted it, its orders,
--     the places where the Classic data and Forever disagree, and when any of it last changed;
--   * the cells of a row: badge, text, extra column, side by side and never overlapping.

---@class ItemInfoViewModule
local ItemInfoView = {}
addon.ItemInfoView = ItemInfoView

local Text = addon.Text

ItemInfoView.MAXIMUM_ORDER_QUANTITY = 99

---@class ItemMenuTarget
---@field itemID integer|nil
---@field recipeID integer|nil the recipe the order and buy list entries use
---@field quantity integer|nil
---@field name string|nil the menu title

-- The item and recipe behind a row's click target: a recipe row's crafted item, an item row's first known recipe.
---@param clickTarget ClickTarget|nil
---@return ItemMenuTarget|nil
function ItemInfoView.MenuTarget(clickTarget)
    if type(clickTarget) ~= "table" then return nil end
    local itemID, recipeID = clickTarget.itemID, clickTarget.recipeID
    if type(recipeID) == "number" and type(itemID) ~= "number" then
        local catalogEntry = addon.Store.GetRecipe(recipeID)
        itemID = catalogEntry and catalogEntry.produces
        if type(itemID) ~= "number" and addon.RecipeIndex then
            local indexEntry = addon.RecipeIndex.Get(recipeID)
            itemID = indexEntry and indexEntry.o
        end
    end
    if type(itemID) == "number" and type(recipeID) ~= "number" and addon.RecipeIndex then
        recipeID = addon.RecipeIndex.FindByCraftedItem(itemID)[1]
    end
    if type(itemID) ~= "number" and type(recipeID) ~= "number" then return nil end
    return { itemID = type(itemID) == "number" and itemID or nil, recipeID = type(recipeID) == "number" and recipeID or nil }
end

---@class ItemMenuEntry
---@field key "info"|"order"|"buyItem"|"buyMats"
---@field enabled boolean

---@class ItemMenu
---@field recipeID integer|nil
---@field quantity integer
---@field entries ItemMenuEntry[]

-- The menu of an item row. "More info" needs an item; the recipe entries show only with a recipe, unless
-- `alwaysRecipeActions` (the quest lines keep them, greyed out, so their menu does not change shape).
---@param target ItemMenuTarget
---@param withAuctionator boolean
---@param alwaysRecipeActions? boolean
---@return ItemMenu
function ItemInfoView.Menu(target, withAuctionator, alwaysRecipeActions)
    local recipeID = target and target.recipeID or nil
    local quantity = math.min(ItemInfoView.MAXIMUM_ORDER_QUANTITY, math.max(1, math.floor(tonumber(target and target.quantity) or 1)))
    local entries = { { key = "info", enabled = target ~= nil and target.itemID ~= nil } }
    if recipeID or alwaysRecipeActions then
        entries[#entries + 1] = { key = "order", enabled = recipeID ~= nil }
        if withAuctionator then
            entries[#entries + 1] = { key = "buyItem", enabled = recipeID ~= nil }
            entries[#entries + 1] = { key = "buyMats", enabled = recipeID ~= nil }
        end
    end
    return { recipeID = recipeID, quantity = quantity, entries = entries }
end

------------------------------------------------------------------ panel rows

---@param groupKey string
---@return string
function ItemInfoView.GroupLabel(groupKey)
    if groupKey == "drops" then return Text["Drops"] end
    if groupKey == "vendors" then return Text["Vendors"] end
    if groupKey == "recipe" then return Text["Learn the recipe"] end
    if groupKey == "quests" then return Text["Quest rewards"] end
    return Text["Crafted by"]
end

-- The extra column of a source line: loot count and chance, the skill to learn, a crafter's rank.
---@param line ItemSourceLine
---@return string
function ItemInfoView.ExtraText(line)
    local parts = {}
    if line.count then parts[#parts + 1] = "x" .. line.count end
    if line.chance then parts[#parts + 1] = (line.chance >= 10 and "%d%%" or "%.1f%%"):format(line.chance) end
    if line.skill and line.kind ~= "drop" then parts[#parts + 1] = tostring(line.skill) end
    return table.concat(parts, "  ")
end

---@class ItemInfoPersonLine
---@field kind "holder"|"looter"
---@field text string
---@field name string canonical name
---@field online boolean

---@class ItemInfoRow
---@field kind "header"|"line"|"mismatchHeader"|"mismatch"|"empty"|"detail"|"fact"|"updated"
---@field text string
---@field line? ItemSourceLine|ItemInfoPersonLine
---@field badge? ItemSourceBadge
---@field extra? string

---@param timeAgo fun(timestamp: integer): string
---@param timestamp integer|nil
---@return string
local function ago(timeAgo, timestamp)
    if type(timestamp) ~= "number" or timestamp <= 0 then return "" end
    return timeAgo(timestamp)
end

---@param name string|nil
---@return string
local function shortName(name) return addon.Utility.ShortName(name) or tostring(name) end

-- "Item level 58   Requires level 52   Sells for 1g 2s"; nil when nothing is known
---@param details ItemDetails|nil
---@return string|nil
function ItemInfoView.DetailText(details)
    if type(details) ~= "table" then return nil end
    local Format, parts = addon.Locale.Format, {}
    if details.itemLevel then parts[#parts + 1] = Format(Text["Item level {n}"], { n = details.itemLevel }) end
    if details.requiredLevel then parts[#parts + 1] = Format(Text["Requires level {n}"], { n = details.requiredLevel }) end
    if details.sellPrice then parts[#parts + 1] = Format(Text["Sells for {money}"], { money = addon.Model.MoneyText(details.sellPrice) }) end
    if #parts == 0 then return nil end
    return table.concat(parts, "   ")
end

---@param status OrderStatus
---@return string
function ItemInfoView.StatusLabel(status)
    local labels = { open = Text["Open"], claimed = Text["Claimed"], mailed = Text["Mailed"], done = Text["Done"],
        cancelled = Text["Cancelled"] }
    return labels[status] or tostring(status)
end

-- "Anna ordered 2x, crafted by Bert: Done"
---@param order ItemOrderRow
---@return string
function ItemInfoView.OrderText(order)
    local Format = addon.Locale.Format
    local crafters = {}
    for index, crafter in ipairs(order.crafters or {}) do crafters[index] = shortName(crafter) end
    local text
    if #crafters > 0 then
        text = Format(Text["{who} ordered {qty}x, crafted by {crafters}"],
            { who = shortName(order.requester), qty = order.qty, crafters = table.concat(crafters, ", ") })
    else
        text = Format(Text["{who} ordered {qty}x"], { who = shortName(order.requester), qty = order.qty })
    end
    return text .. ": " .. ItemInfoView.StatusLabel(order.status)
end

---@param rows ItemInfoRow[]
---@param facts ItemFacts
---@param timeAgo fun(timestamp: integer): string
local function factRows(rows, facts, timeAgo)
    local Format = addon.Locale.Format
    if #facts.holders > 0 then
        rows[#rows + 1] = { kind = "header", text = Text["Who has it"] }
        for _, holder in ipairs(facts.holders) do
            local labels = {}
            for index, location in ipairs(holder.locs) do labels[index] = addon.Model.LocationLabel(location.loc, location.count) end
            local text = shortName(holder.name) .. ": " .. table.concat(labels, ", ")
            rows[#rows + 1] = { kind = "fact", text = text, extra = ago(timeAgo, holder.updated),
                line = { kind = "holder", text = text, name = holder.name, online = holder.online } }
        end
    end
    if #facts.looters > 0 then
        rows[#rows + 1] = { kind = "header", text = Text["Looted by"] }
        for _, looter in ipairs(facts.looters) do
            local text = shortName(looter.name)
            if looter.places > 1 then text = Format(Text["{name} ({n} places)"], { name = text, n = looter.places }) end
            local extra = "x" .. looter.count
            local when = ago(timeAgo, looter.last)
            if when ~= "" then extra = extra .. "  " .. when end
            rows[#rows + 1] = { kind = "fact", text = text, extra = extra,
                line = { kind = "looter", text = text, name = looter.name, online = looter.online } }
        end
    end
    if #facts.orders > 0 then
        local header = facts.crafted > 0 and Format(Text["Orders ({n} crafted)"], { n = facts.crafted }) or Text["Orders"]
        rows[#rows + 1] = { kind = "header", text = header }
        for _, order in ipairs(facts.orders) do
            rows[#rows + 1] = { kind = "fact", text = ItemInfoView.OrderText(order), extra = ago(timeAgo, order.at) }
        end
        if facts.moreOrders > 0 then
            rows[#rows + 1] = { kind = "fact", text = Format(Text["+{n} more"], { n = facts.moreOrders }) }
        end
    end
end

-- The panel's rows, top to bottom. `facts` and `timeAgo` are optional: without them only the sources are listed.
---@param merged ItemSourceMerge|nil
---@param facts? ItemFacts|nil
---@param timeAgo? fun(timestamp: integer): string
---@return ItemInfoRow[]
function ItemInfoView.Rows(merged, facts, timeAgo)
    timeAgo = timeAgo or function() return "" end
    local rows = {}
    local detailText = facts and ItemInfoView.DetailText(facts.details)
    if detailText then rows[#rows + 1] = { kind = "detail", text = detailText } end
    if not merged or merged.empty then
        rows[#rows + 1] = { kind = "empty", text = Text["No source known yet"] }
    else
        for _, group in ipairs(merged.groups) do
            rows[#rows + 1] = { kind = "header", text = ItemInfoView.GroupLabel(group.key) }
            for _, line in ipairs(group.lines) do
                rows[#rows + 1] = { kind = "line", text = line.text, line = line, badge = line.badge, extra = ItemInfoView.ExtraText(line) }
            end
        end
    end
    if facts then factRows(rows, facts, timeAgo) end
    if merged and #merged.mismatches > 0 then
        rows[#rows + 1] = { kind = "mismatchHeader", text = Text["Classic data and Forever disagree"] }
        for _, mismatch in ipairs(merged.mismatches) do rows[#rows + 1] = { kind = "mismatch", text = mismatch } end
    end
    if facts and facts.updated then
        rows[#rows + 1] = { kind = "updated", text = addon.Locale.Format(Text["Last updated: {time}"], { time = timeAgo(facts.updated) }) }
    end
    return rows
end

---@param badge ItemSourceBadge|nil
---@return string|nil
function ItemInfoView.BadgeTooltip(badge)
    if badge == "D" then return Text["D: from the Classic data (Wowhead), not seen on Forever yet"] end
    if badge == "F" then return Text["F: seen on Forever by you or the guild"] end
    if badge == "D+F" then return Text["D+F: in the Classic data and seen on Forever"] end
    return nil
end

------------------------------------------------------------------ cell layout

ItemInfoView.BADGE_WIDTH = 30
ItemInfoView.EXTRA_WIDTH = 96
ItemInfoView.MAP_WIDTH = 14
ItemInfoView.GAP = 4
ItemInfoView.INDENT = 8

---@class ItemInfoCell
---@field left number
---@field width number

---@class ItemInfoCells
---@field badge ItemInfoCell
---@field text ItemInfoCell
---@field map ItemInfoCell the map icon of a line with a map position
---@field extra ItemInfoCell

-- The cells of a source row in a list `width` wide: the badge left, the extra column right, the map icon left of it,
-- the text between.
---@param width number
---@return ItemInfoCells
function ItemInfoView.Cells(width)
    local badge = { left = ItemInfoView.INDENT, width = ItemInfoView.BADGE_WIDTH }
    local gap = ItemInfoView.GAP
    local extraWidth = math.min(ItemInfoView.EXTRA_WIDTH,
        math.max(0, width - badge.left - badge.width - ItemInfoView.MAP_WIDTH - 4 * gap))
    local extra = { left = width - extraWidth, width = extraWidth }
    local map = { left = extra.left - gap - ItemInfoView.MAP_WIDTH, width = ItemInfoView.MAP_WIDTH }
    local textLeft = badge.left + badge.width + gap
    local text = { left = textLeft, width = math.max(0, map.left - gap - textLeft) }
    return { badge = badge, text = text, map = map, extra = extra }
end
