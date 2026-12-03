-- Traffic simulation: a guild of online members wired to one fake GUILD/WHISPER bus with a fake clock. Every message
-- is encoded with the real codec and counted in chunks (Codec.CHUNK_BYTES), sent and read. The numbers are printed so
-- a change to the protocol can be compared with the baseline below.
local MEMBERS_ONLINE = 20
local RECIPE_POOL = 300
local RECIPES_PER_MEMBER = 60
local SHARED_ORDERS = 15

-- Measured on the whisper protocol (2.11) with this same scenario, before the guild-only change: chunks sent by every
-- client together and chunks read by every client together until the guild was in sync again.
local BASELINE_SENT, BASELINE_READ = 601, 620

---@param state table
---@return number
local function nextRandom(state)
    state.seed = (state.seed * 1103515245 + 12345) % 2147483648
    return state.seed / 2147483648
end

---@param recipeID integer
---@return table
local function catalogEntry(recipeID)
    return { name = "Recipe of the long name " .. recipeID, icon = 130000 + recipeID, produces = 20000 + recipeID,
        minSkill = recipeID % 300, reagents = {
            { itemID = 2000 + recipeID, count = 2, name = "Reagent number " .. recipeID },
            { itemID = 3000 + recipeID, count = 1, name = "Second reagent " .. recipeID },
            { itemID = 4000 + recipeID % 17, count = 4, name = "Common reagent " .. recipeID % 17 } } }
end

---@param index integer
---@return integer[]
local function recipesOf(index)
    local recipeIDs = {}
    for offset = 0, RECIPES_PER_MEMBER - 1 do recipeIDs[#recipeIDs + 1] = (index * 37 + offset * 5) % RECIPE_POOL + 1 end
    return recipeIDs
end

---@param harness table
---@param bus table
---@param name string
---@param seed integer
---@return table peer
local function newPeer(harness, bus, name, seed)
    local addon = harness.addon({ now = harness.clock })
    addon.Store.db.me = name
    local orders = addon.Orders.New(function() return harness.clock end, addon.db.orders)
    local randomState = { seed = seed }
    local peer = { name = name, addon = addon, orders = orders }
    peer.sync = addon.Sync.New({
        send = function(message, channel, target)
            bus.queue[#bus.queue + 1] = { from = name, message = message, channel = channel, target = target }
        end,
        now = function() return harness.clock end,
        random = function() return nextRandom(randomState) end,
        store = addon.Store, orders = orders, me = name, onChange = function() end,
    })
    bus.peers[name] = peer
    bus.order[#bus.order + 1] = peer
    return peer
end

---@param peer table
---@param index integer
---@param revision integer
local function giveRecord(peer, index, revision, harness)
    local recipeIDs = recipesOf(index)
    local catalog = {}
    for _, recipeID in ipairs(recipeIDs) do catalog[recipeID] = catalogEntry(recipeID) end
    peer.addon.Store.PutCatalog(catalog)
    peer.addon.Store.PutCharacter(harness.character(peer.name, revision, recipeIDs))
end

---@param bus table
local function pump(bus)
    local codec = bus.order[1].addon.Codec
    local guard = 0
    while #bus.queue > 0 and guard < 100000 do
        guard = guard + 1
        local item = table.remove(bus.queue, 1)
        local wire = codec.Encode(item.message)
        local chunks = math.ceil(#wire / codec.CHUNK_BYTES)
        bus.sent = bus.sent + chunks
        bus.byType[item.message.t] = (bus.byType[item.message.t] or 0) + chunks
        bus.byChannel[item.channel] = (bus.byChannel[item.channel] or 0) + chunks
        for _, peer in ipairs(bus.order) do
            local addressed = (item.channel == "GUILD" and peer.name ~= item.from)
                or (item.channel == "WHISPER" and peer.name == item.target)
            if addressed then
                bus.read = bus.read + chunks
                peer.sync:OnMessage(assert(peer.addon.Codec.Decode(wire)), item.from)
            end
        end
    end
end

---@param harness table
---@param bus table
---@param seconds integer
local function advance(harness, bus, seconds)
    for _ = 1, seconds do
        harness.clock = harness.clock + 1
        for _, peer in ipairs(bus.order) do peer.sync:Tick(harness.clock) end
        pump(bus)
    end
end

-- A guild of MEMBERS_ONLINE members in sync; one more member logs in with nothing stored.
---@param harness table
---@return table bus, table newcomer
local function guildWithNewcomer(harness)
    harness.clock = 1700000000
    local bus = { peers = {}, order = {}, queue = {}, sent = 0, read = 0, byType = {}, byChannel = {} }
    local members = {}
    for index = 1, MEMBERS_ONLINE do
        local peer = newPeer(harness, bus, "Member" .. index .. "-Realm", index * 7919)
        giveRecord(peer, index, 1699990000 + index, harness)
        members[#members + 1] = peer
    end
    local orderIDs = {}
    for index = 1, SHARED_ORDERS do
        local requester = members[(index % MEMBERS_ONLINE) + 1]
        harness.clock = 1699995000 + index * 10
        local order = requester.orders:Create(requester.name, (index * 13) % RECIPE_POOL + 1, 1, "please")
        orderIDs[#orderIDs + 1] = order.id
    end
    harness.clock = 1700000000
    for _, holder in ipairs(members) do
        for _, other in ipairs(members) do
            if other ~= holder then
                holder.addon.Store.PutCharacter(other.addon.Store.GetCharacter(other.name))
                local catalog = {}
                for recipeID, entry in pairs(other.addon.Store.db.catalog) do catalog[recipeID] = entry end
                holder.addon.Store.PutCatalog(catalog)
                for _, orderID in ipairs(orderIDs) do
                    local order = other.orders:Get(orderID)
                    if order then holder.orders:Merge(order) end
                end
            end
        end
    end
    local newcomer = newPeer(harness, bus, "Newcomer-Realm", 424242)
    giveRecord(newcomer, MEMBERS_ONLINE + 1, 1700000000, harness)
    bus.orderIDs = orderIDs
    return bus, newcomer
end

---@param harness table
---@param bus table
local function assertInSync(harness, bus)
    for _, holder in ipairs(bus.order) do
        for _, other in ipairs(bus.order) do
            local held = holder.addon.Store.GetCharacter(other.name)
            harness.truthy(held, holder.name .. " lacks " .. other.name)
            harness.equal(held.rev, other.addon.Store.GetCharacter(other.name).rev, holder.name .. " holds an old " .. other.name)
            for recipeID in pairs(held.professions.Cooking.recipes) do
                harness.truthy(holder.addon.Store.GetRecipe(recipeID), holder.name .. " lacks catalog entry " .. recipeID)
            end
        end
        for _, orderID in ipairs(bus.orderIDs) do harness.truthy(holder.orders:Get(orderID), holder.name .. " lacks order " .. orderID) end
    end
end

---@param bus table
---@return string
local function describe(bus)
    local parts = {}
    for messageType, chunks in pairs(bus.byType) do parts[#parts + 1] = messageType .. "=" .. chunks end
    table.sort(parts)
    local channels = {}
    for channel, chunks in pairs(bus.byChannel) do channels[#channels + 1] = channel .. "=" .. chunks end
    table.sort(channels)
    return ("sent %d chunks, read %d (%s; %s)"):format(bus.sent, bus.read, table.concat(channels, " "), table.concat(parts, " "))
end

return {
    ["traffic: one member logs in among 20 online; everyone in sync with no more chunks than the whisper baseline"] = function(harness)
        local bus, newcomer = guildWithNewcomer(harness)
        newcomer.sync:Hello(true)
        pump(bus)
        advance(harness, bus, 600)
        print("     traffic, login among " .. MEMBERS_ONLINE .. ": " .. describe(bus)
            .. (" | baseline sent %d, read %d"):format(BASELINE_SENT, BASELINE_READ))
        assertInSync(harness, bus)
        harness.truthy(bus.sent <= BASELINE_SENT, ("sent %d chunks > baseline %d"):format(bus.sent, BASELINE_SENT))
        harness.equal(bus.byChannel.WHISPER, nil, "nothing was whispered")
    end,
}
