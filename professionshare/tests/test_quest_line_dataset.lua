-- The generated quest line dataset loads with the addon and holds together: every quest a line names has a record,
-- steps are not empty, sides and classes are known tokens, places carry ids and numbers only.
local SIDES = { A = true, H = true }
local CLASSES = { WARRIOR = true, PALADIN = true, HUNTER = true, ROGUE = true, PRIEST = true, SHAMAN = true, MAGE = true,
    WARLOCK = true, DRUID = true }
local KINDS = { c = true, v = true, d = true, o = true, q = true }

local function checkPlace(harness, place, where)
    if place == nil then return end
    local ids = (place.npc and 1 or 0) + (place.object and 1 or 0) + (place.item and 1 or 0)
    harness.equal(ids, 1, where .. ": one of npc/object/item")
    for key, value in pairs(place) do
        harness.equal(type(value), "number", where .. "." .. key)
    end
    harness.equal(place.x == nil, place.y == nil, where .. ": x and y together")
end

return {
    ["quest line dataset: loads, every line quest has a record, tokens and places are valid"] = function(harness)
        local addon = harness.addon()
        local dataset = addon.QuestLineDataset
        harness.truthy(dataset and dataset.version >= 1, "the addon loads it")
        harness.truthy(#dataset.lines >= 1, "at least one line")
        local keys = {}
        for _, line in ipairs(dataset.lines) do
            harness.truthy(type(line.key) == "string" and line.key:match("^[a-z0-9_]+$"), "line key")
            harness.truthy(type(line.title) == "table" and type(line.title.enUS) == "string" and line.title.enUS ~= "",
                "line title in English")
            for languageCode, text in pairs(line.title or {}) do
                harness.truthy(type(languageCode) == "string" and type(text) == "string" and addon.Utility.IsValidUtf8(text),
                    "title " .. tostring(languageCode))
            end
            harness.truthy(not keys[line.key], "unique key " .. line.key); keys[line.key] = true
            harness.truthy(#line.parts >= 1, line.key .. " has parts")
            for p, part in ipairs(line.parts) do
                for s, step in ipairs(part.steps) do
                    harness.truthy(#step.quests >= 1, ("%s %d.%d has quests"):format(line.key, p, s))
                    for _, entry in ipairs(step.quests) do
                        harness.truthy(dataset.quests[entry.id], "record for quest " .. entry.id)
                        harness.truthy(entry.side == nil or SIDES[entry.side], "side of " .. entry.id)
                        harness.truthy(entry.class == nil or CLASSES[entry.class], "class of " .. entry.id)
                    end
                end
            end
            for token, items in pairs(line.sets) do
                harness.truthy(CLASSES[token] and #items > 0, "set of " .. token)
            end
        end
        for questID, record in pairs(dataset.quests) do
            harness.truthy(record.side == nil or SIDES[record.side], "record side " .. questID)
            harness.truthy(record.giver or record.ender or record.zone, "quest " .. questID .. " can be placed")
            checkPlace(harness, record.giver, "giver of " .. questID)
            checkPlace(harness, record.ender, "ender of " .. questID)
            for _, need in ipairs(record.need or {}) do
                harness.truthy(type(need[1]) == "number" and need[2] >= 1, "need of " .. questID)
            end
        end
        for itemID, kind in pairs(dataset.sources) do
            harness.truthy(KINDS[kind], "source kind of " .. itemID)
        end
    end,
}
