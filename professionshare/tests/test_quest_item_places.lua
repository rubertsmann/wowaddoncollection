-- Quest item loot places: items the quest lines ask for count as observed drops whatever their quality, the newest
-- loot place with a map position becomes the quest line item row's map pin, and the More info drop lines carry pins.
local BIG = 1700000000
local ME, OTHER = "Me-Realm", "Other-Realm"
local SAMPLE, FANG, GREY = 20384, 7067, 4865
local MAP_SILITHUS = 1451

local function fresh(harness)
    local addon = harness.addon({ now = BIG })
    addon.Store.db.me = ME
    addon.QuestLineDataset = {
        version = 1,
        lines = { { key = "sample_line", title = { enUS = "Sample line" }, parts = { { steps = {
            { quests = { { id = 20 } } } } } } } },
        quests = { [20] = { zone = 1377, giver = { npc = 2, zone = 1377, x = 40, y = 50 }, need = { { SAMPLE, 10 }, { FANG, 2 } } } },
        sources = { [SAMPLE] = "d", [FANG] = "v" },
    }
    return addon
end

local PLACES = { mapName = function(mapID) return mapID == MAP_SILITHUS and "Silithus" or nil end }

local function lookups()
    return { questName = function() return nil end, questState = function() return "log" end,
        areaName = function() return "Silithus" end, creatureName = function() return nil end,
        itemName = function() return nil end, held = function() return 0 end, lootPlaces = PLACES }
end

local function itemRows(addon)
    local view = addon.QuestLineView.Build("sample_line", { class = "MAGE", side = "A", me = ME }, lookups(), {})
    local items = {}
    for _, row in ipairs(view.rows) do if row.kind == "item" then items[row.itemID] = row end end
    return items
end

return {
    ["quest item places: quest line items count whatever their quality, other low items do not"] = function(harness)
        local addon = fresh(harness)
        local ItemSources = addon.ItemSources
        harness.truthy(ItemSources.Counted(SAMPLE, 1), "a white quest item counts")
        harness.truthy(ItemSources.Counted(SAMPLE, nil), "a quest item of unknown quality counts")
        harness.truthy(ItemSources.Counted(GREY, 3), "a rare item counts as before")
        harness.equal(ItemSources.Counted(GREY, 1), false, "a white item outside the quest lines does not")
        harness.equal(ItemSources.Counted(GREY, nil), false)
        local key = ItemSources.Record(ME, SAMPLE, 1, { mapID = MAP_SILITHUS, x = 41.6, y = 22.2, npcID = 11698 }, BIG)
        harness.equal(key, "m1451:42:22:c11698", "the place is normalized to a whole percent")
        harness.equal(ItemSources.Record(ME, SAMPLE, nil, { mapID = MAP_SILITHUS, x = 41.6, y = 22.2 }, BIG + 1), "m1451:42:22")
        harness.equal(ItemSources.Record(ME, GREY, 1, { mapID = MAP_SILITHUS, x = 1, y = 1 }, BIG), nil)
        local opened = {}
        ItemSources.NoteSlots(opened, { { itemID = SAMPLE, quality = 1 }, { itemID = GREY, quality = 1 },
            { itemID = FANG, quality = 0, container = true } }, { mapID = MAP_SILITHUS, x = 5, y = 5 }, 10)
        harness.equal(#opened, 2, "the quest items of a loot window are noted, the white non-quest item not")
        harness.truthy(ItemSources.TakeSlot(opened, SAMPLE, 11))
    end,

    ["quest item places: the latest pin is the newest loot with a map position"] = function(harness)
        local addon = fresh(harness)
        local ItemSources = addon.ItemSources
        harness.equal(ItemSources.LatestPin(SAMPLE, PLACES), nil, "never looted: no pin")
        ItemSources.Record(ME, SAMPLE, 1, { mapID = MAP_SILITHUS, x = 40, y = 20 }, BIG)
        ItemSources.Record(ME, SAMPLE, 1, { mapID = MAP_SILITHUS, x = 40, y = 20 }, BIG + 10)
        ItemSources.Record(ME, SAMPLE, 1, { mapID = MAP_SILITHUS, x = 60, y = 70 }, BIG + 5)
        addon.Store.db.lootp[OTHER] = { name = OTHER, rev = 1, items = { [SAMPLE] = {
            ["m1451:30:30"] = { n = 1, t = BIG + 20 }, ["i509"] = { n = 4, t = BIG + 99 } } } }
        local pin = ItemSources.LatestPin(SAMPLE, PLACES)
        harness.equal(pin.map, MAP_SILITHUS); harness.equal(pin.x, 30); harness.equal(pin.y, 30)
        harness.equal(pin.text, "Silithus 30, 30", "a guild member's newer loot wins; the instance has no position")
        harness.equal(pin.last, BIG + 20)
        addon.Store.db.lootp[OTHER] = nil
        pin = ItemSources.LatestPin(SAMPLE, PLACES)
        harness.equal(pin.text, "Silithus 40, 20", "the place looted last, not the one looted most")
        addon.ItemSourceDataset = { version = 1, items = { [FANG] = { f = { "m1451:10:10" } } }, recipes = {} }
        harness.equal(ItemSources.LatestPin(FANG, PLACES), nil, "a place only the shipped data knows is never the latest")
        harness.equal(ItemSources.LatestPin("x", PLACES), nil)
    end,

    ["quest item places: the quest line item row and the More info drop lines carry pins"] = function(harness)
        local addon = fresh(harness)
        local items = itemRows(addon)
        harness.equal(items[SAMPLE].lootPin, nil)
        addon.ItemSources.Record(ME, SAMPLE, 1, { mapID = MAP_SILITHUS, x = 40, y = 20, npcID = 11698 }, BIG)
        addon.ItemSources.Record(ME, SAMPLE, 1, { instanceID = 509 }, BIG + 50)
        items = itemRows(addon)
        harness.equal(items[SAMPLE].lootPin.text, "Silithus 40, 20 (npc #11698)")
        harness.equal(items[FANG].lootPin, nil)
        local merged = addon.ItemSources.Merge(SAMPLE, PLACES)
        local withPin, withoutPin = 0, 0
        for _, group in ipairs(merged.groups) do
            for _, line in ipairs(group.lines) do
                if line.pin then
                    withPin = withPin + 1
                    harness.equal(line.pin.x, 40); harness.equal(line.pin.map, MAP_SILITHUS)
                else
                    withoutPin = withoutPin + 1
                end
            end
        end
        harness.equal(withPin, 1, "the map place has a pin"); harness.equal(withoutPin, 1, "the instance place has none")
        local rows = addon.ItemInfoView.Rows(merged)
        harness.truthy(rows[2].line ~= nil, "the panel rows keep the line (and its pin)")
    end,

    ["quest item places: the More info map cell sits between text and count at every width"] = function(harness)
        local View = fresh(harness).ItemInfoView
        for _, width in ipairs({ 416, 376, 200, 120, 60 }) do
            local cells = View.Cells(width)
            harness.truthy(cells.text.left + cells.text.width <= cells.map.left, "text before the map at " .. width)
            harness.truthy(cells.map.left + cells.map.width <= cells.extra.left, "map before the count at " .. width)
            harness.truthy(cells.map.left >= cells.badge.left + cells.badge.width, "map after the badge at " .. width)
        end
    end,
}
