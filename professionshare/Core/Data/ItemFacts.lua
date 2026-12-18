local addonName, addon = ...

-- What the guild's data says about one item besides its sources (the item info panel shows both): who holds it and
-- where (recipe item and quest item records), who looted it and when (loot records), the orders for it (who ordered
-- it, who crafted it, when) and the newest time any of that changed. Pure: the store, the order board and lookups only.
---@class ItemFactsModule
local ItemFacts = {}
addon.ItemFacts = ItemFacts

ItemFacts.MAXIMUM_ORDERS = 12

---@class ItemHolderLocation
---@field loc string a location key of Offers.LOCATION_ORDER ("bag", "bank", "gbank2", ...)
---@field count integer

---@class ItemHolderRow
---@field name string canonical name
---@field locs ItemHolderLocation[] in display order
---@field total integer
---@field updated integer|nil server time of the record the counts come from
---@field online boolean
---@field mine boolean

---@class ItemLooterRow
---@field name string
---@field count integer loots over all places
---@field places integer
---@field last integer server time of the last loot
---@field online boolean
---@field mine boolean

---@class ItemOrderRow
---@field requester string
---@field crafters string[] the claimed crafters, sorted
---@field qty integer
---@field status OrderStatus
---@field at integer server time: when it was closed, else when it was created

---@class ItemDetails
---@field itemLevel? integer
---@field requiredLevel? integer
---@field sellPrice? integer copper

---@class ItemFacts
---@field itemID integer
---@field details ItemDetails
---@field holders ItemHolderRow[] most held first
---@field looters ItemLooterRow[] last loot first
---@field orders ItemOrderRow[] newest first, at most MAXIMUM_ORDERS
---@field moreOrders integer orders left out
---@field crafted integer done orders (how often the guild crafted it through an order)
---@field updated integer|nil the newest server time of all the above

---@class ItemFactsInput
---@field orders? table the order board (Orders.New)
---@field me? string my canonical name
---@field isOnline? fun(playerName: string): boolean
---@field details? fun(itemID: integer): integer|nil, integer|nil, integer|nil, integer|nil quality, item level, required level, sell price

local MAXIMUM_ID = 2 ^ 31 - 1

---@param location string
---@return integer
local function locationIndex(location)
    return addon.Offers.LocationIndex(location)
end

---@param updated integer|nil
---@param candidate any
---@return integer|nil
local function newest(updated, candidate)
    if type(candidate) ~= "number" or candidate <= 0 then return updated end
    if not updated or candidate > updated then return candidate end
    return updated
end

-- Holders: the recipe item records and the quest item records of every member (the same location in both counts once).
---@param itemID integer
---@param input ItemFactsInput
---@return ItemHolderRow[]
local function holderRows(itemID, input)
    local db = addon.Store.db
    local byName = {}
    for _, tableName in ipairs({ "offers", "qitems" }) do
        for owner, record in pairs(db[tableName] or {}) do
            local countByLocation = type(record) == "table" and type(record.items) == "table" and record.items[itemID]
            if type(owner) == "string" and type(countByLocation) == "table" then
                local row = byName[owner]
                if not row then
                    row = { name = owner, counts = {}, updated = nil }
                    byName[owner] = row
                end
                for location, count in pairs(countByLocation) do
                    if type(location) == "string" and type(count) == "number" and count > 0 then
                        row.counts[location] = math.max(row.counts[location] or 0, count)
                    end
                end
                row.updated = newest(row.updated, record.rev)
            end
        end
    end
    local rows = {}
    for owner, collected in pairs(byName) do
        local locations, total = {}, 0
        for location, count in pairs(collected.counts) do
            locations[#locations + 1] = { loc = location, count = count }
            total = total + count
        end
        table.sort(locations, function(left, right)
            local leftIndex, rightIndex = locationIndex(left.loc), locationIndex(right.loc)
            if leftIndex ~= rightIndex then return leftIndex < rightIndex end
            return left.loc < right.loc
        end)
        if total > 0 then
            rows[#rows + 1] = { name = owner, locs = locations, total = total, updated = collected.updated,
                online = input.isOnline ~= nil and input.isOnline(owner) == true, mine = owner == input.me }
        end
    end
    table.sort(rows, function(left, right)
        if left.total ~= right.total then return left.total > right.total end
        return left.name < right.name
    end)
    return rows
end

-- Looters: every member's loot record of the item, all places together.
---@param itemID integer
---@param input ItemFactsInput
---@return ItemLooterRow[]
local function looterRows(itemID, input)
    local rows = {}
    for owner, record in pairs(addon.Store.db.lootp or {}) do
        local places = type(record) == "table" and type(record.items) == "table" and record.items[itemID]
        if type(owner) == "string" and type(places) == "table" then
            local count, placeCount, last = 0, 0, 0
            for _, entry in pairs(places) do
                if type(entry) == "table" and type(entry.n) == "number" and entry.n > 0 then
                    count = count + entry.n
                    placeCount = placeCount + 1
                    if type(entry.t) == "number" and entry.t > last then last = entry.t end
                end
            end
            if count > 0 then
                rows[#rows + 1] = { name = owner, count = count, places = placeCount, last = last,
                    online = input.isOnline ~= nil and input.isOnline(owner) == true, mine = owner == input.me }
            end
        end
    end
    table.sort(rows, function(left, right)
        if left.last ~= right.last then return left.last > right.last end
        return left.name < right.name
    end)
    return rows
end

-- Orders of every recipe that makes the item, newest change first.
---@param itemID integer
---@param input ItemFactsInput
---@return ItemOrderRow[] rows
---@return integer more
---@return integer crafted
local function orderRows(itemID, input)
    local board = input.orders
    if type(board) ~= "table" or type(board.db) ~= "table" then return {}, 0, 0 end
    local recipes = addon.ItemSources.RecipesMaking(itemID)
    local rows, crafted = {}, 0
    for _, order in pairs(board.db) do
        if type(order) == "table" and recipes[order.recipeID] then
            local status = board:Status(order)
            if status == "done" then crafted = crafted + 1 end
            local at = (order.closed and order.closedAt) or order.createdAt or 0
            rows[#rows + 1] = { requester = order.requester, crafters = board:Claimers(order), qty = order.qty or 1,
                status = status, at = at }
        end
    end
    table.sort(rows, function(left, right)
        if left.at ~= right.at then return left.at > right.at end
        return tostring(left.requester) < tostring(right.requester)
    end)
    local more = math.max(0, #rows - ItemFacts.MAXIMUM_ORDERS)
    for index = #rows, ItemFacts.MAXIMUM_ORDERS + 1, -1 do rows[index] = nil end
    return rows, more, crafted
end

---@param itemID integer
---@param input ItemFactsInput
---@return ItemDetails
local function detailsOf(itemID, input)
    if not input.details then return {} end
    local _, itemLevel, requiredLevel, sellPrice = input.details(itemID)
    return { itemLevel = itemLevel, requiredLevel = requiredLevel, sellPrice = sellPrice }
end

-- Everything the guild's data says about an item; nil for a bad id.
---@param itemID any
---@param input? ItemFactsInput
---@return ItemFacts|nil
function ItemFacts.Collect(itemID, input)
    if not addon.Utility.SafeInteger(itemID, 1, MAXIMUM_ID) then return nil end
    input = input or {}
    local holders = holderRows(itemID, input)
    local looters = looterRows(itemID, input)
    local orders, moreOrders, crafted = orderRows(itemID, input)
    local updated
    for _, row in ipairs(holders) do updated = newest(updated, row.updated) end
    for _, row in ipairs(looters) do updated = newest(updated, row.last) end
    for _, row in ipairs(orders) do updated = newest(updated, row.at) end
    return { itemID = itemID, details = detailsOf(itemID, input), holders = holders, looters = looters, orders = orders,
        moreOrders = moreOrders, crafted = crafted, updated = updated }
end
